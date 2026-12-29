import 'package:cota/app/estado.dart';
import 'package:cota/domain/modelos.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'apoio.dart';

void main() {
  late AppEstado e;

  Future<void> preparar(WidgetTester t, List<Item> itens) =>
      t.runAsync(() async {
        e = await novoEstado();
        await e.itensRepo.salvarTodos(itens);
        await e.recarregar();
      });

  testWidgets('adiciona um item pela folha', (t) async {
    await preparar(t, []);
    await abrir(t, e);
    await tocar(t, find.byTooltip('Adicionar item'));
    await t.enterText(find.byKey(const ValueKey('valor')), '123,50');
    await t.enterText(find.byKey(const ValueKey('descricao')), 'Ingresso');
    await tocar(t, find.byKey(const ValueKey('tipo-Pessoal')));
    await t.ensureVisible(find.byKey(const ValueKey('salvar-item')));
    await tocar(t, find.byKey(const ValueKey('salvar-item')));
    expect(e.itens.single.valor, 12350);
    expect(e.itens.single.membroId, 'a');
    expect(e.itens.single.categoria, 'Pessoal');
    expect(find.text('R\$ 123,50'), findsWidgets);
  });

  testWidgets('a sugestão traz tipo, pagamento e parcelas', (t) async {
    await preparar(t, [
      item('Show', 12350, categoria: 'Viagem', parcela: const Parcela(4, 6)),
    ]);
    await abrir(t, e);
    await tocar(t, find.byTooltip('Adicionar item'));
    await t.enterText(find.byKey(const ValueKey('descricao')), 'show');
    await assentar(t);
    await tocar(t, find.byType(ActionChip));
    await t.ensureVisible(find.byKey(const ValueKey('salvar-item')));
    await tocar(t, find.byKey(const ValueKey('salvar-item')));
    final novo = e.itens.firstWhere((i) => i.id != 'Show');
    expect(novo.categoria, 'Viagem');
    expect(novo.parcela, const Parcela(1, 6));
    expect(novo.valor, 12350);
  });

  testWidgets('sem valor a folha avisa e não salva', (t) async {
    await preparar(t, []);
    await abrir(t, e);
    await tocar(t, find.byTooltip('Adicionar item'));
    await t.ensureVisible(find.byKey(const ValueKey('salvar-item')));
    await tocar(t, find.byKey(const ValueKey('salvar-item')));
    expect(find.text('Digite o valor.'), findsOneWidget);
    expect(e.itens, isEmpty);
  });

  testWidgets('desliza, exclui e desfaz', (t) async {
    await preparar(t, [item('x', 10000)]);
    await abrir(t, e);
    await t.drag(find.text('Item x'), const Offset(-300, 0));
    await assentar(t);
    await tocar(t, find.text('Excluir'));
    expect(find.text('Item x'), findsNothing);
    await tocar(t, find.text('Desfazer'));
    expect(find.text('Item x'), findsOneWidget);
  });

  testWidgets('o desfazer some depois de 5 segundos', (t) async {
    await preparar(t, [item('x', 10000)]);
    await abrir(t, e);
    await t.drag(find.text('Item x'), const Offset(-300, 0));
    await assentar(t);
    await tocar(t, find.text('Excluir'));
    await t.pump(const Duration(seconds: 6));
    await assentar(t);
    expect(find.text('Desfazer'), findsNothing);
  });

  testWidgets('mover para outro membro', (t) async {
    await preparar(t, [item('x', 10000)]);
    await abrir(t, e);
    await t.drag(find.text('Item x'), const Offset(-300, 0));
    await assentar(t);
    await tocar(t, find.text('Mover'));
    await tocar(t, find.text('Bia').last);
    expect(e.itens.single.membroId, 'b');
  });

  testWidgets('excluir parcelado pergunta o alcance', (t) async {
    await preparar(t, [item('x', 10000, parcela: const Parcela(3, 5))]);
    await abrir(t, e);
    await t.drag(find.text('Item x'), const Offset(-300, 0));
    await assentar(t);
    await tocar(t, find.text('Excluir'));
    expect(find.text('Só esta parcela (Janeiro 2027)'), findsOneWidget);
    await tocar(t, find.text('Esta e as próximas (3 a 5)'));
    expect(e.itens, isEmpty);
  });

  group('meses', () {
    final fev = jan.proxima();
    late AppEstado e;

    setUp(() async {
      e = await novoEstado();
      await e.itensRepo.salvarTodos([
        item('rec', 8000, recorrente: true, pago: true),
        item('par', 61000, parcela: const Parcela(10, 12)),
        item('fim', 5000, parcela: const Parcela(5, 5)),
        item('solto', 3000),
      ]);
      await e.recarregar();
    });

    Future<void> criarFev() async {
      await e.irPara(fev);
      await e.criarMes();
    }

    test('criar o mês copia recorrentes e avança parcelas', () async {
      await criarFev();
      expect(e.itens.map((i) => i.descricao).toSet(), {'Item rec', 'Item par'});
      expect(
        e.itens.firstWhere((i) => i.descricao == 'Item par').parcela,
        const Parcela(11, 12),
      );
      expect(e.itens.every((i) => !i.pago), isTrue);
    });

    test(
      'mover recorrente para o mês seguinte não some com a conta dele',
      () async {
        await e.moverParaProximoMes(e.itens.firstWhere((i) => i.id == 'rec'));
        await e.moverParaProximoMes(e.itens.firstWhere((i) => i.id == 'par'));
        expect(e.itens.map((i) => i.id).toSet(), {'fim', 'solto'});
        await criarFev();
        expect(e.itens.where((i) => i.descricao == 'Item rec'), hasLength(2));
        expect(
          e.itens.where((i) => i.parcela != null).single.parcela,
          const Parcela(11, 12),
        );
        expect(e.itens.any((i) => i.descricao == 'Item par (10/12)'), isTrue);
        await e.irPara(fev.proxima());
        await e.criarMes();
        expect(e.itens.where((i) => i.descricao == 'Item rec'), hasLength(1));
      },
    );

    test('criar duas vezes não duplica', () async {
      await criarFev();
      await e.criarMes();
      expect(e.itens, hasLength(2));
    });

    test('série repetida no mês gera só a maior parcela', () async {
      await e.salvarItem(
        item(
          'par2',
          61000,
          parcela: const Parcela(11, 12),
        ).copyWith(serie: 'par'),
      );
      await criarFev();
      expect(
        e.itens.where((i) => i.serieId == 'par').single.parcela,
        const Parcela(12, 12),
      );
    });

    test('só esta parcela: a próxima ainda nasce', () async {
      await e.excluirItem(e.itens.firstWhere((i) => i.id == 'par'));
      expect(e.itens.any((i) => i.id == 'par'), isFalse);
      await criarFev();
      expect(
        e.itens.firstWhere((i) => i.descricao == 'Item par').parcela,
        const Parcela(11, 12),
      );
    });

    test(
      'esta e as próximas apaga dos meses criados e o desfazer devolve',
      () async {
        await criarFev();
        await e.irPara(jan);
        final par = e.itens.firstWhere((i) => i.id == 'par');
        final removidos = await e.excluirItem(par, eProximas: true);
        expect(removidos, hasLength(2));
        await e.irPara(fev);
        expect(e.itens.map((i) => i.descricao), ['Item rec']);
        await e.restaurarItens(removidos);
        expect(e.itens, hasLength(2));
      },
    );

    test('desfazer o só esta parcela volta a mostrar', () async {
      final r = await e.excluirItem(e.itens.firstWhere((i) => i.id == 'par'));
      await e.restaurarItens(r);
      expect(e.itens.any((i) => i.id == 'par'), isTrue);
    });
  });
}
