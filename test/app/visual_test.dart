import 'package:cota/app/estado.dart';
import 'package:cota/app/formato.dart';
import 'package:cota/app/seletor_cor.dart';
import 'package:cota/app/tema.dart';
import 'package:cota/domain/calculos.dart';
import 'package:cota/domain/modelos.dart';
import 'package:cota/domain/planos.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'apoio.dart';

void main() {
  tearDown(() {
    ocultarValores = false;
    degradeGeral = true;
  });

  testWidgets(
    'cartão de banco conhecido mostra a marca; o form oferece as cores dele',
    (t) async {
      late AppEstado e;
      await t.runAsync(() async {
        e = await novoEstado();
        await e.salvarCartao(
          const Cartao(id: 'nu', nome: 'Roxinho', banco: 'Nubank'),
        );
      });
      await abrir(t, e);
      await tocar(t, find.text('Cartões').last);
      expect(find.textContaining('nubank'), findsOneWidget);
      expect(find.textContaining('Roxinho'), findsOneWidget);
      await tocar(t, find.text('Novo cartão'));
      expect(find.byKey(const ValueKey('cores-do-banco')), findsNothing);
      await t.enterText(find.byKey(const ValueKey('cartao-banco')), 'Itaú');
      await t.pump();
      expect(find.byType(SeletorDeCor), findsOneWidget);
      expect(find.text('Cores do Itaú'), findsOneWidget);
    },
  );

  testWidgets('resumo das metas soma o guardado e esconde com o olho', (
    t,
  ) async {
    late AppEstado e;
    await t.runAsync(() async {
      e = await novoEstado();
      for (final (id, atual, alvo) in [
        ('a', 100000, 400000),
        ('b', 50000, 100000),
      ]) {
        await e.salvarMeta(
          Meta(
            id: id,
            nome: id,
            alvo: alvo,
            atual: atual,
            aporte: 0,
            membroId: idCasa,
          ),
        );
      }
    });
    await abrir(t, e);
    await tocar(t, find.text('Metas').last);
    final resumo = find.byKey(const ValueKey('resumo-metas'));
    expect(
      find.descendant(of: resumo, matching: find.text('R\$ 1.500')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: resumo, matching: find.text('30%')),
      findsOneWidget,
    );
    ocultarValores = true;
    await abrir(t, e);
    await tocar(t, find.text('Metas').last);
    expect(
      find.descendant(of: resumo, matching: find.textContaining('1.500')),
      findsNothing,
    );
    expect(
      find.descendant(of: resumo, matching: find.text('••')),
      findsOneWidget,
    );
  });

  testWidgets('cartão do plano mostra o pago sobre o total, como a meta', (
    t,
  ) async {
    late AppEstado e;
    await t.runAsync(() async {
      e = await novoEstado();
      await e.salvarPlano(const Plano(id: 'p', nome: 'Apartamento'), [
        LinhaPlano(
          id: 'm',
          planoId: 'p',
          tipo: TipoLinha.mensal,
          nome: 'Mensalidade',
          membroId: idCasa,
          categoria: 'Casa',
          valor: 10000,
          inicio: e.mesInicial,
          meses: 3,
        ),
      ]);
    });
    await abrir(t, e);
    await tocar(t, find.text('Metas').last);
    await tocar(t, find.text('Planos'));
    expect(find.text('Apartamento'), findsOneWidget);
    expect(find.text('0 de 300 · 0%'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
  });

  testWidgets('aporte do mês embaixo da meta, com aviso no menu', (t) async {
    late AppEstado e;
    await t.runAsync(() async {
      e = await novoEstado();
      await e.salvarMeta(
        const Meta(
          id: 'v',
          nome: 'Viagem',
          alvo: 120000,
          atual: 0,
          aporte: 10000,
          membroId: idCasa,
        ),
      );
    });
    await abrir(t, e);
    expect(find.byKey(const ValueKey('aviso-Metas')), findsOneWidget);
    await tocar(t, find.text('Metas').last);
    expect(find.text('Confirmar R\$ 100'), findsOneWidget);
    await tocar(t, find.byKey(const ValueKey('aportes-v')));
    await tocar(t, find.byKey(const ValueKey('aportes-somar')));
    expect(e.metas.single.atual, 10000);
    expect(find.text('Confirmar R\$ 100'), findsNothing);
    expect(find.byKey(const ValueKey('aviso-Metas')), findsNothing);
  });

  testWidgets('editar cartão de banco: troca para uma cor do seletor livre', (
    t,
  ) async {
    late AppEstado e;
    await t.runAsync(() async {
      e = await novoEstado();
      await e.salvarCartao(
        const Cartao(id: 'nu', nome: 'Roxinho', banco: 'Nubank'),
      );
    });
    await abrir(t, e);
    await tocar(t, find.text('Cartões').last);
    await tocar(t, find.byKey(const ValueKey('cartao-nu')));
    await tocar(t, find.byTooltip('Editar Roxinho'));
    expect(find.byKey(const ValueKey('cores-do-banco')), findsOneWidget);
    expect(find.byType(SeletorDeCor), findsOneWidget);
    await tocar(t, find.byKey(const ValueKey('cor-livre')));
    final barra = find.byKey(const ValueKey('barra-tom'));
    await t.tapAt(t.getTopLeft(barra) + const Offset(1, 12));
    await t.pump();
    final quadro = find.byKey(const ValueKey('quadro-cor'));
    await t.tapAt(t.getTopRight(quadro) + const Offset(-1, 1));
    await t.pump();
    await tocar(t, find.byKey(const ValueKey('usar-cor')));
    await tocar(t, find.text('Salvar'));
    final c = e.cartoes.single;
    final cor = Color(c.cor!);
    expect(c.corDoBanco, isFalse);
    expect(
      [cor.r > .95, cor.g < .05, cor.b < .05],
      [true, true, true],
      reason: hexDaCor(c.cor!),
    );
    expect(e.corDoCartao(c), cor);
  });

  testWidgets('degradê desligado no form do cartão deixa o cartão liso', (
    t,
  ) async {
    late AppEstado e;
    await t.runAsync(() async {
      e = await novoEstado();
      await e.salvarCartao(const Cartao(id: 'c', nome: 'Loja'));
    });
    await abrir(t, e);
    await tocar(t, find.text('Cartões').last);
    await tocar(t, find.byKey(const ValueKey('cartao-c')));
    await tocar(t, find.byTooltip('Editar Loja'));
    await t.ensureVisible(find.byKey(const ValueKey('degrade')));
    await tocar(t, find.byKey(const ValueKey('degrade')));
    await tocar(t, find.text('Salvar'));
    expect(e.cartoes.single.degrade, isFalse);
    final ink = t.widget<Ink>(
      find
          .descendant(
            of: find.byKey(const ValueKey('cartao-aberto')),
            matching: find.byType(Ink),
          )
          .first,
    );
    expect((ink.decoration! as BoxDecoration).gradient, isNull);
  });

  test('gradienteDe sem degradê é cor lisa', () {
    const cor = Color(0xFF336699);
    expect(gradienteDe(cor, ligado: false).colors, [cor, cor]);
    expect(gradienteDe(cor).colors.toSet().length, 3);
    degradeGeral = false;
    expect(gradienteDe(cor).colors, [cor, cor]);
  });

  testWidgets('degradê: chave geral em Mais', (t) async {
    late AppEstado e;
    await t.runAsync(() async => e = await novoEstado());
    await abrir(t, e);
    await tocar(t, find.text('Mais').last);
    await t.scrollUntilVisible(
      find.byKey(const ValueKey('degrade-geral')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tocar(t, find.byKey(const ValueKey('degrade-geral')));
    expect(degradeGeral, isFalse);
    await t.runAsync(() => e.mudarDegrade(true));
    await t.pump();
    expect(degradeGeral, isTrue);
  });

  testWidgets('segurar e arrastar uma meta sobre outra muda a ordem', (
    t,
  ) async {
    late AppEstado e;
    await t.runAsync(() async {
      e = await novoEstado();
      for (final (id, nome) in [('a1', 'Avião'), ('b2', 'Barco')]) {
        await e.salvarMeta(
          Meta(
            id: id,
            nome: nome,
            alvo: 1000,
            atual: 0,
            aporte: 0,
            membroId: 'a',
          ),
        );
      }
    });
    await abrir(t, e);
    await tocar(t, find.text('Metas').last);
    await tocar(
      t,
      find.descendant(of: find.byType(Tab), matching: find.text('Ana')),
    );
    expect(find.textContaining('Segure uma meta'), findsOneWidget);
    final de = t.getCenter(find.byKey(const ValueKey('meta-b2')));
    final para = t.getCenter(find.byKey(const ValueKey('meta-a1')));
    final g = await t.startGesture(de);
    await t.pump(kLongPressTimeout + const Duration(milliseconds: 100));
    await g.moveTo(para);
    await t.pump();
    await g.up();
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await t.pumpAndSettle();
    expect([for (final m in e.metas) m.id], ['b2', 'a1']);
  });

  testWidgets('aportes previstos no fim do mês: pular risca e desfazer volta', (
    t,
  ) async {
    late AppEstado e;
    await t.runAsync(() async {
      e = await novoEstado();
      await e.salvarMeta(
        const Meta(
          id: 'm',
          nome: 'Viagem',
          alvo: 100000,
          atual: 0,
          aporte: 20000,
          membroId: 'a',
        ),
      );
    });
    await abrir(t, e);
    await tocar(t, find.text('Ana').first);
    final ana = e.membro('a')!;
    const id = 'aporte-do-mes:m';
    await t.scrollUntilVisible(
      find.byKey(const ValueKey('pular-$id')),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Aportes previstos'), findsOneWidget);
    expect(e.totais(ana).investimento, 20000);
    await tocar(t, find.byKey(const ValueKey('pular-$id')));
    expect(find.text('pulado'), findsOneWidget);
    expect(e.totais(ana).investimento, 0);
    await tocar(t, find.byKey(const ValueKey('desfazer-$id')));
    expect(find.text('pulado'), findsNothing);
    expect(e.totais(ana).investimento, 20000);
    await tocar(t, find.byKey(const ValueKey('confirmar-$id')));
    expect(e.meta('m')!.atual, 20000);
    expect(find.textContaining('somado na meta'), findsOneWidget);
    expect(e.totais(ana).investimento, 20000);
  });

  testWidgets(
    'antes do começo do app, o aporte da meta no primeiro mês confirma, desmarca e pula',
    (t) async {
      late AppEstado e;
      await t.runAsync(() async {
        e = await novoEstado(agora: () => DateTime(2026, 12, 14));
        await e.salvarMeta(
          const Meta(
            id: 'm',
            nome: 'Viagem',
            alvo: 100000,
            atual: 0,
            aporte: 20000,
            membroId: 'a',
          ),
        );
      });
      await abrir(t, e);
      await tocar(t, find.text('Ana').first);
      const id = 'aporte-do-mes:m';
      await t.scrollUntilVisible(
        find.byKey(const ValueKey('pular-$id')),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tocar(t, find.byKey(const ValueKey('confirmar-$id')));
      expect(e.meta('m')!.atual, 20000);
      expect(find.byKey(const ValueKey('pular-$id')), findsNothing);
      await tocar(t, find.byKey(const ValueKey('confirmar-$id')));
      expect(e.meta('m')!.atual, 0);
      await tocar(t, find.byKey(const ValueKey('pular-$id')));
      expect(find.text('pulado'), findsOneWidget);
      expect(e.meta('m')!.atual, 0);
    },
  );

  testWidgets('item de plano: tocar de novo desfaz a confirmação', (t) async {
    late AppEstado e;
    await t.runAsync(() async {
      e = await novoEstado();
      await e.salvarMeta(
        const Meta(
          id: 'c',
          nome: 'Carro',
          alvo: 900000,
          atual: 0,
          aporte: 30000,
          membroId: 'a',
        ),
      );
      await e.salvarPlano(const Plano(id: 'p', nome: 'Um'), [
        LinhaPlano(
          id: 'j',
          planoId: 'p',
          tipo: TipoLinha.juntar,
          nome: 'Carro',
          membroId: 'a',
          categoria: 'Casa',
          metaId: 'c',
          inicio: e.mesInicial,
        ),
      ]);
    });
    await abrir(t, e);
    await tocar(t, find.text('Ana').first);
    final item = e.aportesPrevistos(e.membro('a')!).single;
    final chave = ValueKey('confirmar-${item.id}');
    await t.scrollUntilVisible(
      find.byKey(chave),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tocar(t, find.byKey(chave));
    expect(e.meta('c')!.atual, 30000);
    expect(e.itens.firstWhere((i) => i.id == item.id).pago, isTrue);
    await tocar(t, find.byKey(chave));
    expect(e.meta('c')!.atual, 0);
    final volta = e.itens.firstWhere((i) => i.id == item.id);
    expect([volta.pago, volta.aporte], [false, EstadoAporte.pendente]);
  });

  testWidgets('adicionar valor avulso na meta soma no guardado', (t) async {
    late AppEstado e;
    await t.runAsync(() async {
      e = await novoEstado();
      await e.salvarMeta(
        const Meta(
          id: 'm',
          nome: 'Viagem',
          alvo: 100000,
          atual: 1000,
          aporte: 20000,
          membroId: 'a',
        ),
      );
    });
    await abrir(t, e);
    await tocar(t, find.text('Metas'));
    await tocar(t, find.text('Ana').first);
    await tocar(t, find.byKey(const ValueKey('meta-m')));
    await tocar(t, find.byKey(const ValueKey('adicionar-na-meta')));
    await t.enterText(
      find.descendant(
        of: find.byKey(const ValueKey('valor-avulso')),
        matching: find.byType(TextField),
      ),
      '250,50',
    );
    await assentar(t);
    await tocar(t, find.byKey(const ValueKey('confirmar-avulso')));
    expect(e.meta('m')!.atual, 26050);
    expect(e.aportesDa(e.meta('m')!), hasLength(1));
  });

  testWidgets('fase de aporte: 4 meses de 500, o resto calculado', (t) async {
    late AppEstado e;
    await t.runAsync(() async {
      e = await novoEstado();
      await e.salvarMeta(
        Meta(
          id: 'm',
          nome: 'Viagem',
          alvo: 1200000,
          atual: 0,
          aporte: 30000,
          membroId: 'a',
          prazo: e.mesDeHoje.somar(11),
        ),
      );
    });
    await abrir(t, e);
    await tocar(t, find.text('Metas'));
    await tocar(t, find.text('Ana').first);
    await tocar(t, find.byKey(const ValueKey('meta-m')));
    await t.ensureVisible(find.byKey(const ValueKey('adicionar-fase')));
    await tocar(t, find.byKey(const ValueKey('adicionar-fase')));
    for (var i = 0; i < 3; i++) {
      await tocar(t, find.byKey(const ValueKey('fase-mais')));
    }
    await t.enterText(
      find.descendant(
        of: find.byKey(const ValueKey('fase-valor')),
        matching: find.byType(TextField),
      ),
      '500',
    );
    await assentar(t);
    expect(find.textContaining('R\$ 1.250'), findsOneWidget);
    await tocar(t, find.byKey(const ValueKey('fase-salvar')));
    final m = e.meta('m')!;
    expect(m.fases, [FaseAporte(inicio: e.mesDeHoje, meses: 4, valor: 50000)]);
    expect(e.aporteDaMeta(m), 50000);
    expect(aporteDoMes(m, e.mesDeHoje.somar(4), desde: e.mesDeHoje), 125000);
    expect(find.byKey(const ValueKey('fase-depois')), findsOneWidget);
    // A fase nova começa depois da última.
    await t.ensureVisible(find.byKey(const ValueKey('adicionar-fase')));
    await tocar(t, find.byKey(const ValueKey('adicionar-fase')));
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('fase-inicio')),
        matching: find.text(nomeDoMes(e.mesDeHoje.somar(4))),
      ),
      findsOneWidget,
    );
    await t.tapAt(const Offset(10, 10));
    await assentar(t);
    await tocar(t, find.byKey(ValueKey('fase-${e.mesDeHoje.chave}')));
    await tocar(t, find.byKey(const ValueKey('fase-remover')));
    expect(e.meta('m')!.fases, isEmpty);
  });

  testWidgets('metas ficam de duas em duas na fileira', (t) async {
    late AppEstado e;
    await t.runAsync(() async {
      e = await novoEstado();
      for (final id in ['m1', 'm2']) {
        await e.salvarMeta(
          Meta(
            id: id,
            nome: id,
            alvo: 1000,
            atual: 0,
            aporte: 0,
            membroId: 'a',
          ),
        );
      }
    });
    await abrir(t, e);
    await tocar(t, find.text('Metas'));
    await tocar(t, find.text('Ana').first);
    expect(
      t.getTopLeft(find.byKey(const ValueKey('meta-m1'))).dy,
      t.getTopLeft(find.byKey(const ValueKey('meta-m2'))).dy,
    );
  });
}
