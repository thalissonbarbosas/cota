import 'package:cota/app/estado.dart';
import 'package:cota/domain/modelos.dart';
import 'package:cota/domain/planos.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'apoio.dart';

const fev = Competencia(2027, 2);
const plano = Plano(id: 'p', nome: 'Apê', icone: 'casa');

const mensalidade = LinhaPlano(
  id: 'm',
  planoId: 'p',
  tipo: TipoLinha.mensal,
  nome: 'Mensalidade',
  membroId: idCasa,
  categoria: 'Casa',
  valor: 180000,
  inicio: jan,
  meses: 48,
);

const cartorio = LinhaPlano(
  id: 'c',
  planoId: 'p',
  tipo: TipoLinha.datas,
  nome: 'Cartório',
  membroId: idCasa,
  categoria: 'Casa',
  datas: [(fev, 120000)],
);

const chaves = LinhaPlano(
  id: 'j',
  planoId: 'p',
  tipo: TipoLinha.juntar,
  nome: 'Chaves',
  membroId: idCasa,
  categoria: 'Investimento',
  valor: 50000,
  inicio: jan,
  metaId: 'meta-chaves',
);

const metaChaves = Meta(
  id: 'meta-chaves',
  nome: 'Chaves',
  alvo: 4500000,
  atual: 100000,
  aporte: 50000,
  membroId: idCasa,
  prazo: Competencia(2030, 12),
);

void main() {
  late AppEstado e;

  Future<void> comPlano() async {
    e = await novoEstado();
    await e.salvarPlano(
      plano,
      [mensalidade, cartorio, chaves],
      metasNovas: [metaChaves],
    );
  }

  List<Item> doPlano(Iterable<Item> itens) => [
    for (final i in itens)
      if (i.linhaPlanoId != null) i,
  ];

  group('estado', () {
    test('salvar o plano lança no mês aberto o que ele pede', () async {
      await comPlano();
      final lancados = doPlano(e.itens);
      expect(
        {for (final i in lancados) i.descricao: i.valor},
        {'Apê · Mensalidade': 180000, 'Apê · Chaves': 50000},
      );
      expect(lancados.every((i) => i.membroId == idCasa), isTrue);
      expect(e.meta('meta-chaves')!.atual, 100000);
    });

    test('criar o mês lança as linhas uma vez só', () async {
      await comPlano();
      await e.irPara(fev);
      await e.criarMes();
      await e.salvarPlano(plano, [mensalidade, cartorio, chaves]);
      expect(
        {for (final i in doPlano(e.itens)) i.descricao: i.valor},
        {
          'Apê · Mensalidade': 180000,
          'Apê · Cartório': 120000,
          'Apê · Chaves': 50000,
        },
      );
    });

    test('aporte só soma na meta ao confirmar, com a data de hoje', () async {
      await comPlano();
      final meta = e.meta('meta-chaves')!;
      final aportes = e.aportesDa(meta);
      expect(aportes.map((i) => i.descricao), ['Apê · Chaves']);
      await e.responderAportes(meta, somar: aportes);
      expect(e.meta('meta-chaves')!.atual, 150000);
      expect(e.aportesDa(meta), isEmpty);
      expect(
        e.itens.firstWhere((i) => i.metaId == meta.id).aporte,
        EstadoAporte.somado,
      );
    });

    test('confirmar duas vezes soma uma vez só', () async {
      await comPlano();
      final meta = e.meta('meta-chaves')!;
      final aportes = e.aportesDa(meta);
      await e.responderAportes(meta, somar: aportes);
      await e.responderAportes(meta, somar: aportes);
      expect(e.meta('meta-chaves')!.atual, 150000);
    });

    test(
      'item recorrente ligado vira cópia uma vez só, sem o plano lançar de novo',
      () async {
        e = await novoEstado();
        await e.salvarPlano(plano, [mensalidade]);
        final lancado = e.itens.single;
        await e.salvarItem(lancado.copyWith(recorrente: true));
        await e.irPara(fev);
        await e.criarMes();
        expect(e.itens.map((i) => i.descricao), ['Apê · Mensalidade']);
      },
    );

    test('não somar tira da fila sem mexer na meta', () async {
      await comPlano();
      final meta = e.meta('meta-chaves')!;
      await e.responderAportes(meta, ignorar: e.aportesDa(meta));
      expect(e.meta('meta-chaves')!.atual, 100000);
      expect(e.aportesDa(meta), isEmpty);
    });

    test('aporte de meses futuros ainda não aparece', () async {
      await comPlano();
      await e.irPara(fev);
      await e.criarMes();
      expect(e.aportesDa(e.meta('meta-chaves')!), hasLength(1));
    });

    test('linha de um item recorrente liga a série e muda o valor', () async {
      e = await novoEstado();
      final aluguel = item('al', 150000, membro: idCasa, recorrente: true);
      await e.itensRepo.salvar(aluguel);
      await e.recarregar();
      final serie = await e.serieDo(aluguel);
      final l = linhaDoItem(aluguel, serie, id: 'la', planoId: 'p');
      final nova = LinhaPlano(
        id: l.id,
        planoId: l.planoId,
        tipo: l.tipo,
        nome: l.nome,
        membroId: l.membroId,
        categoria: l.categoria,
        valor: 160000,
        inicio: l.inicio,
      );
      await e.salvarPlano(plano, [nova], vincular: {'la': aluguel});
      final ligado = e.itens.single;
      expect(
        (ligado.linhaPlanoId, ligado.valor, ligado.descricao),
        ('la', 160000, 'Item al'),
      );
      await e.irPara(fev);
      await e.criarMes();
      final copia = e.itens.single;
      expect(
        (copia.linhaPlanoId, copia.valor, copia.descricao, copia.serieId),
        ('la', 160000, 'Item al', 'al'),
      );
    });

    test('linha de um parcelado segue as parcelas e para no fim', () async {
      e = await novoEstado();
      final antes = item(
        'p1',
        30000,
        pago: true,
        parcela: const Parcela(1, 3),
      ).copyWith(competencia: const Competencia(2026, 12));
      final atual = item(
        'p2',
        30000,
        parcela: const Parcela(2, 3),
      ).copyWith(serie: 'p1');
      await e.itensRepo.salvarTodos([antes, atual]);
      await e.recarregar();
      final l = linhaDoItem(
        atual,
        await e.serieDo(atual),
        id: 'lp',
        planoId: 'p',
      );
      expect((l.inicio, l.meses, l.pagasAntes), (antes.competencia, 3, 0));
      await e.salvarPlano(plano, [l], vincular: {'lp': atual});
      final serie = await e.serieDo(atual);
      expect(serie.every((i) => i.linhaPlanoId == 'lp'), isTrue);
      await e.irPara(fev);
      await e.criarMes();
      expect(e.itens.map((i) => (i.parcela, i.linhaPlanoId)), [
        (const Parcela(3, 3), 'lp'),
      ]);
      await e.irPara(const Competencia(2027, 3));
      await e.criarMes();
      expect(e.itens, isEmpty);
    });

    test('cópia ligada some no mês em que a linha não pede nada', () async {
      e = await novoEstado();
      const umMes = LinhaPlano(
        id: 'u',
        planoId: 'p',
        tipo: TipoLinha.mensal,
        nome: 'Taxa',
        membroId: idCasa,
        categoria: 'Casa',
        valor: 10000,
        inicio: jan,
        meses: 1,
      );
      await e.salvarPlano(plano, [umMes]);
      await e.salvarItem(e.itens.single.copyWith(recorrente: true));
      await e.irPara(fev);
      await e.criarMes();
      expect(e.itens, isEmpty);
    });

    test('vincular sem a linha na lista não liga nada', () async {
      e = await novoEstado();
      final x = item('x', 1000, recorrente: true);
      await e.itensRepo.salvar(x);
      await e.recarregar();
      await e.salvarPlano(plano, [mensalidade], vincular: {'fora': x});
      expect(e.itens.firstWhere((i) => i.id == 'x').linhaPlanoId, isNull);
    });

    test('ligar uma série não tira itens de outra linha', () async {
      await comPlano();
      final antes = item(
        's1',
        5000,
        recorrente: true,
      ).copyWith(competencia: const Competencia(2026, 12), linhaPlanoId: 'c');
      final atual = item('s2', 5000, recorrente: true).copyWith(serie: 's1');
      await e.itensRepo.salvarTodos([antes, atual]);
      await e.recarregar();
      final l = linhaDoItem(atual, [antes, atual], id: 'ln', planoId: 'p');
      await e.salvarPlano(
        plano,
        [mensalidade, cartorio, chaves, l],
        vincular: {'ln': atual},
      );
      final serie = {
        for (final i in await e.serieDo(atual)) i.id: i.linhaPlanoId,
      };
      expect(serie, {'s1': 'c', 's2': 'ln'});
    });

    test('mudar a linha muda os itens abertos, não os pagos', () async {
      await comPlano();
      final pagoAntes = e.itens.firstWhere((i) => i.linhaPlanoId == 'j');
      await e.salvarItem(pagoAntes.copyWith(pago: true));
      await e
          .salvarPlano(const Plano(id: 'p', nome: 'Casa nova', icone: 'casa'), [
            LinhaPlano(
              id: mensalidade.id,
              planoId: 'p',
              tipo: TipoLinha.mensal,
              nome: mensalidade.nome,
              membroId: mensalidade.membroId,
              categoria: mensalidade.categoria,
              valor: 200000,
              inicio: mensalidade.inicio,
              meses: mensalidade.meses,
            ),
            cartorio,
            chaves,
          ]);
      expect(
        {for (final i in doPlano(e.itens)) i.descricao: i.valor},
        {'Casa nova · Mensalidade': 200000, 'Apê · Chaves': 50000},
      );
    });

    test('salvar sem mudar a linha mantém o valor mexido no mês', () async {
      await comPlano();
      final m = e.itens.firstWhere((i) => i.linhaPlanoId == 'm');
      await e.salvarItem(m.copyWith(valor: 190000));
      await e.salvarPlano(plano, [mensalidade, cartorio, chaves]);
      expect(e.itens.firstWhere((i) => i.linhaPlanoId == 'm').valor, 190000);
    });

    test('tirar a linha ou excluir o plano deixa os itens no mês', () async {
      await comPlano();
      await e.salvarPlano(plano, [mensalidade]);
      expect(
        e.itens.firstWhere((i) => i.descricao == 'Apê · Chaves').linhaPlanoId,
        isNull,
      );
      await e.excluirPlano(plano);
      expect(e.planos, isEmpty);
      expect(e.linhasPlano, isEmpty);
      expect(e.itens.where((i) => i.descricao.startsWith('Apê')), hasLength(2));
      expect(doPlano(e.itens), isEmpty);
    });

    test('excluir a meta tira os aportes da fila e para a linha', () async {
      await comPlano();
      await e.excluirMeta(e.meta('meta-chaves')!);
      expect(e.aportesPendentes, isEmpty);
      await e.irPara(fev);
      await e.criarMes();
      expect(
        doPlano(e.itens).map((i) => i.descricao),
        isNot(contains('Apê · Chaves')),
      );
    });

    test('a cópia do mês seguinte volta a esperar a confirmação', () async {
      e = await novoEstado();
      await e.cadastros.salvarMeta(metaChaves);
      await e.itensRepo.salvar(
        item(
          'inv',
          30000,
          membro: idCasa,
          categoria: 'Investimento',
          recorrente: true,
        ).copyWith(metaId: 'meta-chaves', aporte: EstadoAporte.somado),
      );
      await e.irPara(fev);
      await e.criarMes();
      expect(e.itens.single.aporte, EstadoAporte.pendente);
    });
  });

  group('telas', () {
    Future<void> irParaPlanos(WidgetTester t) async {
      await abrir(t, e);
      await tocar(t, find.text('Metas').last);
      await tocar(t, find.text('Planos'));
    }

    testWidgets('criar um plano com uma linha mensal', (t) async {
      await t.runAsync(() async => e = await novoEstado());
      await irParaPlanos(t);
      expect(find.textContaining('Junte num plano'), findsOneWidget);
      await tocar(t, find.byKey(const ValueKey('novo-plano')));
      await t.enterText(find.byKey(const ValueKey('plano-nome')), 'Terreno');
      await tocar(t, find.byKey(const ValueKey('plano-nova-linha')));
      await t.enterText(find.byKey(const ValueKey('linha-nome')), 'Mensais');
      await t.enterText(
        find.descendant(
          of: find.byKey(const ValueKey('linha-valor')),
          matching: find.byType(TextField),
        ),
        '950',
      );
      await t.enterText(find.byKey(const ValueKey('linha-meses')), '120');
      await t.ensureVisible(find.byKey(const ValueKey('linha-salvar')));
      await tocar(t, find.byKey(const ValueKey('linha-salvar')));
      expect(find.textContaining('120x'), findsOneWidget);
      await tocar(t, find.byKey(const ValueKey('plano-salvar')));
      expect(e.planos.single.nome, 'Terreno');
      expect(e.linhasPlano.single.meses, 120);
      expect(e.itens.single.descricao, 'Terreno · Mensais');
      expect(find.textContaining('950 em jan'), findsOneWidget);

      await tocar(t, find.byKey(ValueKey('plano-${e.planos.single.id}')));
      expect(find.text('Próximos 12 meses'), findsOneWidget);
      expect(find.textContaining('0 de 120 pagas'), findsOneWidget);
      expect(find.textContaining('jan/2027: a pagar'), findsOneWidget);
    });

    testWidgets('linha sem valor mostra o motivo', (t) async {
      await t.runAsync(() async => e = await novoEstado());
      await irParaPlanos(t);
      await tocar(t, find.byKey(const ValueKey('novo-plano')));
      await tocar(t, find.byKey(const ValueKey('plano-nova-linha')));
      await t.ensureVisible(find.byKey(const ValueKey('linha-salvar')));
      await tocar(t, find.byKey(const ValueKey('linha-salvar')));
      expect(find.text('Digite o nome.'), findsOneWidget);
    });

    testWidgets('confirmar os aportes pela página do plano', (t) async {
      await t.runAsync(comPlano);
      await irParaPlanos(t);
      expect(find.textContaining('1 aporte a confirmar'), findsOneWidget);
      await tocar(t, find.byKey(const ValueKey('plano-p')));
      await t.scrollUntilVisible(
        find.byKey(const ValueKey('aportes-meta-chaves')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tocar(t, find.byKey(const ValueKey('aportes-meta-chaves')));
      await tocar(t, find.byKey(const ValueKey('aportes-somar')));
      expect(e.meta('meta-chaves')!.atual, 150000);
      expect(find.byKey(const ValueKey('aportes-meta-chaves')), findsNothing);
    });

    testWidgets('linha nova a partir de um item do mês', (t) async {
      await t.runAsync(() async {
        e = await novoEstado();
        await e.itensRepo.salvar(
          item('t', 95000, membro: idCasa, recorrente: true),
        );
        await e.recarregar();
      });
      await irParaPlanos(t);
      await tocar(t, find.byKey(const ValueKey('novo-plano')));
      await t.enterText(find.byKey(const ValueKey('plano-nome')), 'Terreno');
      await tocar(t, find.byKey(const ValueKey('plano-usar-item')));
      await tocar(t, find.byKey(const ValueKey('usar-item-t')));
      expect(find.text('Nova linha'), findsOneWidget);
      await t.enterText(find.byKey(const ValueKey('linha-nome')), 'Mensais');
      await t.ensureVisible(find.byKey(const ValueKey('linha-salvar')));
      await tocar(t, find.byKey(const ValueKey('linha-salvar')));
      expect(find.textContaining('com os itens do mês'), findsOneWidget);
      await tocar(t, find.byKey(const ValueKey('plano-salvar')));
      final i = e.itens.single;
      expect(i.linhaPlanoId, e.linhasPlano.single.id);
      expect(i.descricao, 'Mensais');
    });

    testWidgets('ligar um item a uma linha do plano', (t) async {
      await t.runAsync(() async {
        await comPlano();
        await e.itensRepo.salvar(item('x', 1000, membro: idCasa));
        await e.recarregar();
      });
      await abrir(t, e);
      await tocar(t, find.byKey(const ValueKey('aba-casa')));
      await t.scrollUntilVisible(
        find.text('Item x'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await assentar(t);
      await tocar(t, find.text('Item x'));
      final chip = find.byKey(const ValueKey('item-linha-c'));
      await t.ensureVisible(chip);
      await tocar(t, chip);
      await tocar(t, find.text('Salvar'));
      expect(e.itens.firstWhere((i) => i.id == 'x').linhaPlanoId, 'c');
    });
  });
}
