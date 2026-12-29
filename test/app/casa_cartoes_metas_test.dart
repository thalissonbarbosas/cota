import 'package:cota/app/estado.dart';
import 'package:cota/app/formato.dart';
import 'package:cota/app/mes/linha_item.dart';
import 'package:cota/app/tema.dart';
import 'package:cota/domain/modelos.dart';
import 'package:cota/app/circulo_check.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'apoio.dart';

void main() {
  late AppEstado e;
  const azul = Cartao(id: 'c1', nome: 'Azul', limite: 2000000);

  Future<void> preparar(WidgetTester t, [List<Item> itens = const []]) =>
      t.runAsync(() async {
        e = await novoEstado();
        await e.cadastros.salvarCartao(azul);
        await e.itensRepo.salvarTodos(itens);
        await e.recarregar();
      });

  testWidgets('cotas acima da receita mostram quanto falta', (t) async {
    await preparar(t);
    await abrir(t, e);
    await tocar(t, find.byKey(const ValueKey('aba-casa')));
    await tocar(t, find.byKey(const ValueKey('distribuicao')));
    await t.enterText(
      find.descendant(
        of: find.byKey(const ValueKey('receita')),
        matching: find.byType(TextField),
      ),
      '18.000',
    );
    for (final (id, v) in [
      ('investimento', '2.000'),
      ('casa', '9.085'),
      ('a', '6.000'),
      ('b', '3.000'),
    ]) {
      await t.enterText(
        find.descendant(
          of: find.byKey(ValueKey('cota-$id')),
          matching: find.byType(TextField),
        ),
        v,
      );
    }
    await t.pump();
    expect(find.textContaining('Faltam R\$ 2.085'), findsOneWidget);
    expect(find.text('50%'), findsOneWidget);
    await t.scrollUntilVisible(
      find.text('Salvar cotas'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tocar(t, find.text('Salvar cotas'));
    expect(find.text('Faltam R\$ 2.085'), findsOneWidget);
    expect(find.text('9.085'), findsWidgets);
    expect(e.cotaDe('a'), 600000);
  });

  testWidgets('dividir muda os totais de cada membro', (t) async {
    await preparar(t, [
      item('hotel', 100000, membro: 'casa', divisao: {'a': 5000, 'b': 5000}),
    ]);
    await abrir(t, e);
    expect(e.totais(e.membro('a')!).gastos, 50000);
    await tocar(t, find.text('Item hotel'));
    await tocar(t, find.text('70 / 30'));
    await t.ensureVisible(find.byKey(const ValueKey('salvar-item')));
    await tocar(t, find.byKey(const ValueKey('salvar-item')));
    expect(e.totais(e.membro('a')!).gastos, 70000);
    expect(e.totais(e.membro('b')!).gastos, 30000);
    expect(e.totais(e.membro('casa')!).gastos, 0);
  });

  testWidgets('divisão livre que não soma 100% não salva', (t) async {
    await preparar(t, [
      item('hotel', 100000, divisao: {'a': 5000, 'b': 5000}),
    ]);
    await abrir(t, e);
    await tocar(t, find.text('Item hotel'));
    await tocar(t, find.text('Outro'));
    await t.enterText(find.byKey(const ValueKey('pct-a')), '80');
    await t.ensureVisible(find.byKey(const ValueKey('salvar-item')));
    await tocar(t, find.byKey(const ValueKey('salvar-item')));
    expect(find.text('A divisão precisa somar 100%.'), findsOneWidget);
    expect(e.itens.single.divisao, {'a': 5000, 'b': 5000});
  });

  testWidgets('a barra da meta fica laranja quando passa', (t) async {
    await preparar(t, [
      item('ok', 90000, meta: 120000),
      item('passou', 11000, meta: 10000),
    ]);
    await abrir(t, e);
    Color cor(String id) => t
        .widget<LinearProgressIndicator>(
          find.descendant(
            of: find.descendant(
              of: find.byKey(ValueKey(id)),
              matching: find.byType(BarraMeta),
            ),
            matching: find.byType(LinearProgressIndicator),
          ),
        )
        .color!;
    expect(cor('ok'), Paleta.clara.positivo);
    expect(cor('passou'), Cores.coralForte);
  });

  test('repetir cotas para no mês ajustado à mão', () async {
    e = await novoEstado();
    Future<void> cota(int v) => e.salvarReceitaECotas(const Receita(), [
      Cota(destino: 'a', valor: v),
    ], repetir: true);
    await cota(70);
    for (var i = 0; i < 2; i++) {
      await e.irPara(e.mes.proxima());
      await e.criarMes();
    }
    await cota(99);
    await e.irPara(jan);
    await cota(80);
    await e.irPara(jan.somar(1));
    expect(e.cotaDe('a'), 80);
    await e.irPara(jan.somar(2));
    expect(e.cotaDe('a'), 99);
  });

  test('repetir alcança mês que nunca foi ajustado à mão', () async {
    e = await novoEstado();
    Future<void> cota(int v, {required bool repetir}) => e.salvarReceitaECotas(
      const Receita(),
      [Cota(destino: 'a', valor: v)],
      repetir: repetir,
    );
    await cota(70, repetir: true);
    for (var i = 0; i < 2; i++) {
      await e.irPara(e.mes.proxima());
      await e.criarMes();
    }
    await e.irPara(jan.somar(1));
    await cota(99, repetir: false);
    await cota(99, repetir: true);
    await e.irPara(jan.somar(2));
    expect(e.cotaDe('a'), 99);
  });

  test('cotas e receita passam para o mês criado; extras não', () async {
    e = await novoEstado();
    await e.salvarReceitaECotas(
      const Receita(receita: 100, extras: 50, impostos: 10),
      const [Cota(destino: 'a', valor: 70)],
      repetir: true,
    );
    await e.irPara(jan.proxima());
    await e.criarMes();
    expect(e.cotaDe('a'), 70);
    expect(e.liquida, 90);
  });

  test('sem repetir, o mês novo nasce sem cotas', () async {
    e = await novoEstado();
    await e.salvarReceitaECotas(const Receita(receita: 100), const [
      Cota(destino: 'a', valor: 70),
    ], repetir: false);
    await e.irPara(jan.proxima());
    await e.criarMes();
    expect(e.cotas, isEmpty);
  });

  testWidgets('a meta mostra o aporte e o mês previsto', (t) async {
    await preparar(t);
    await t.runAsync(() async {
      await e.salvarMeta(
        const Meta(
          id: 'm',
          nome: 'Emergência',
          alvo: 420000,
          atual: 0,
          aporte: 40000,
          membroId: 'casa',
        ),
      );
    });
    await abrir(t, e);
    await tocar(t, find.text('Metas'));
    expect(find.textContaining('400/mês · previsto nov/2027'), findsOneWidget);
  });

  group('fatura como item do mês', () {
    Future<void> comItens() async {
      e = await novoEstado();
      await e.salvarCartao(
        const Cartao(id: 'c1', nome: 'Azul', titularId: 'a'),
      );
      await e.itensRepo.salvarTodos([
        item('show', 20000, cartao: 'c1'),
        item('voo', 10000, membro: 'b', cartao: 'c1'),
        item('solto', 5000),
      ]);
      await e.recarregar();
    }

    test('sem total, cada membro conta o que lançou', () async {
      await comItens();
      expect(e.faturas.single.valor, 30000);
      expect(e.totais(e.membro('a')!).gastos, 25000);
      expect(e.totais(e.membro('b')!).gastos, 10000);
    });

    test('com total, o resto vai para o titular', () async {
      await comItens();
      await e.salvarFatura(e.cartoes.single, total: 80000);
      expect(e.totais(e.membro('a')!).gastos, 75000);
    });

    test('pagar a fatura marca os itens; o item sozinho não muda', () async {
      await comItens();
      await e.salvarFatura(e.cartoes.single);
      await e.alternarFaturaPaga(e.faturas.single);
      expect(e.faturas.single.paga, isTrue);
      expect(
        e.itens.where((i) => i.cartaoId == 'c1').every((i) => i.pago),
        isTrue,
      );
      expect(e.totais(e.membro('a')!).pago, 20000);
      await e.alternarPago(e.itens.firstWhere((i) => i.id == 'show'));
      expect(e.itens.firstWhere((i) => i.id == 'show').pago, isTrue);
    });

    test('sem titular, conta na Casa; tirar do mês mantém os itens', () async {
      e = await novoEstado();
      const verde = Cartao(id: 'c2', nome: 'Verde');
      await e.salvarCartao(verde);
      await e.salvarFatura(verde, total: 60000);
      expect(e.totais(e.membro(idCasa)!).gastos, 60000);
      await e.salvarItem(item('x', 100, cartao: 'c2'));
      await e.tirarFatura(verde);
      expect(e.faturas.single.total, isNull);
      expect(e.itens, hasLength(1));
    });

    test('excluir o cartão leva a fatura e mantém os itens', () async {
      await comItens();
      await e.salvarFatura(e.cartoes.single, total: 1000);
      await e.excluirCartao(e.cartoes.single);
      expect(e.faturas, isEmpty);
      expect(e.itens, hasLength(3));
      expect(e.itens.first.formaPagamento, 'Azul');
    });

    testWidgets('a fatura aparece na lista e trava o quadrado dos itens', (
      t,
    ) async {
      await t.runAsync(comItens);
      await abrir(t, e);
      expect(find.byKey(const ValueKey('f-c1')), findsOneWidget);
      final item = t.widget<CirculoDeCheck>(
        find.byKey(const ValueKey('pago-show')),
      );
      expect(item.onChanged, isNull);
      await tocar(t, find.byKey(const ValueKey('fatura-c1')));
      expect(e.faturas.single.paga, isTrue);
      expect(
        t.widget<CirculoDeCheck>(find.byKey(const ValueKey('pago-show'))).value,
        isTrue,
      );
    });

    testWidgets('digitar o total na fatura', (t) async {
      await t.runAsync(comItens);
      await abrir(t, e);
      await t.ensureVisible(find.byKey(const ValueKey('f-c1')));
      await tocar(t, find.byKey(const ValueKey('f-c1')));
      await t.enterText(find.byKey(const ValueKey('total-fatura')), '800');
      await t.pump();
      await tocar(t, find.text('Salvar fatura'));
      expect(e.faturas.single.valor, 80000);
    });
  });

  testWidgets('categorias em abas: troca por toque e por arrasto', (t) async {
    await preparar(t, [
      item('a1', 100, categoria: 'Pessoal'),
      item('a2', 200, categoria: 'Viagem'),
    ]);
    await abrir(t, e);
    expect(find.text('Item a1'), findsOneWidget);
    await tocar(t, find.widgetWithText(Tab, 'Viagem'));
    expect(find.text('Item a2'), findsOneWidget);
    expect(find.text('Item a1'), findsNothing);
    await t.fling(find.text('Item a2'), const Offset(400, 0), 1000);
    await assentar(t);
    expect(find.text('Item a1'), findsOneWidget);
  });

  testWidgets('lista do mês do maior para o menor, com R\$', (t) async {
    await preparar(t, [item('p', 100), item('g', 900), item('m', 500)]);
    await abrir(t, e);
    final ys = [
      for (final id in ['g', 'm', 'p']) t.getTopLeft(find.text('Item $id')).dy,
    ];
    expect(ys, orderedEquals([...ys]..sort()));
    expect(find.text('R\$ 9,00'), findsOneWidget);
  });

  testWidgets('cartão novo é de quem está aberto; qualquer membro lança nele', (
    t,
  ) async {
    await preparar(t);
    await abrir(t, e);
    await tocar(t, find.byKey(const ValueKey('aba-b')));
    await tocar(t, find.text('Cartões').last);
    await tocar(t, find.text('Novo cartão'));
    await t.enterText(find.byKey(const ValueKey('cartao-nome')), 'Roxo');
    await t.pump();
    await tocar(t, find.text('Salvar'));
    final roxo = e.cartoes.firstWhere((c) => c.nome == 'Roxo');
    expect(roxo.titularId, 'b');
    expect(roxo.cor, isNotNull);
    await tocar(t, find.text('Mês').last);
    await tocar(t, find.byTooltip('Adicionar item'));
    await tocar(t, find.byKey(const ValueKey('de-a')));
    expect(find.widgetWithText(ChoiceChip, 'Roxo'), findsOneWidget);
  });

  test('a cor da categoria fica guardada', () async {
    e = await novoEstado();
    await e.criarCategoria('Pets', cor: 0xFFA99CF5);
    expect(e.corDaCategoria('Pets'), const Color(0xFFA99CF5));
    await e.mudarCorDaCategoria('Pets', 0xFF7FB4F7);
    expect(e.corDaCategoria('Pets'), const Color(0xFF7FB4F7));
  });

  testWidgets('a Casa mostra receita, gastos de todos e cada um lado a lado', (
    t,
  ) async {
    await preparar(t, [item('a1', 400000), item('c1', 700000, membro: idCasa)]);
    await t.runAsync(
      () => e.salvarReceitaECotas(const Receita(receita: 1000000), const [
        Cota(destino: 'a', valor: 300000),
        Cota(destino: idCasa, valor: 600000),
      ], repetir: false),
    );
    await abrir(t, e);
    await tocar(t, find.byKey(const ValueKey('aba-casa')));
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('casa-gastos')),
        matching: find.text('R\$ 11.000'),
      ),
      findsOneWidget,
    );
    expect(find.text('Passou R\$ 1.000 da receita'), findsOneWidget);
    Finder linha(String id, String v) => find.descendant(
      of: find.byKey(ValueKey('casa-linha-$id')),
      matching: find.text(v),
    );
    expect(linha('a', '-1.000'), findsOneWidget);
    expect(linha(idCasa, '-1.000'), findsOneWidget);
  });

  testWidgets('a Casa soma parcelas e mensais de todos e abre a lista', (
    t,
  ) async {
    await preparar(t, [
      item('tv', 30000, parcela: const Parcela(1, 3)),
      item('sofa', 20000, membro: idCasa, parcela: const Parcela(3, 4)),
      item('luz', 9000, membro: idCasa, recorrente: true),
    ]);
    await abrir(t, e);
    await tocar(t, find.byKey(const ValueKey('aba-casa')));
    expect(find.text('Já comprometido'), findsOneWidget);
    expect(find.text('próximo mês R\$ 590'), findsOneWidget);
    await tocar(t, find.byKey(const ValueKey('parcelas-futuras')));
    expect(
      find.text(
        'Ainda faltam R\$ 800 em parcelas depois deste mês · '
        'R\$ 90/mês no que repete todo mês',
      ),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('mensal-luz')), findsOneWidget);
    expect(find.text('Todo mês'), findsOneWidget);
    final sofa = t.getTopLeft(find.byKey(const ValueKey('parcela-sofa')));
    final tv = t.getTopLeft(find.byKey(const ValueKey('parcela-tv')));
    expect(sofa.dy, lessThan(tv.dy));
    expect(find.text('3/4 · falta 1 · até fev/2027'), findsOneWidget);
    expect(find.text('R\$ 300/mês'), findsOneWidget);
    expect(find.text('falta R\$ 600'), findsOneWidget);
  });

  testWidgets('cartões empilhados: o toque abre a fatura e a fileira troca', (
    t,
  ) async {
    await preparar(t);
    await t.runAsync(
      () => e.salvarCartao(
        const Cartao(id: 'c2', nome: 'Roxo', banco: 'Banco X'),
      ),
    );
    await abrir(t, e);
    await tocar(t, find.text('Cartões').last);
    expect(find.text('Toque num cartão para abrir'), findsOneWidget);
    expect(find.text('Banco X'), findsOneWidget);
    await tocar(t, find.byKey(const ValueKey('cartao-c1')));
    expect(find.byKey(const ValueKey('cartao-aberto')), findsOneWidget);
    expect(find.widgetWithText(AppBar, 'Azul'), findsOneWidget);
    expect(
      find.text('0% do limite de R\$ 20.000 · livre R\$ 20.000'),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('trocar-c2')), findsNothing);
    await t.drag(
      find.byKey(const ValueKey('cartao-aberto')),
      const Offset(-600, 0),
    );
    await assentar(t);
    expect(find.widgetWithText(AppBar, 'Roxo'), findsOneWidget);
    await tocar(t, find.byKey(const ValueKey('fatura-anterior')).last);
    expect(find.widgetWithText(AppBar, 'Azul'), findsOneWidget);
    await tocar(t, find.byKey(const ValueKey('fatura-seguinte')).first);
    expect(find.widgetWithText(AppBar, 'Roxo'), findsOneWidget);
    // Renomear muda a ordem (por nome), e a página segue o cartão.
    await tocar(t, find.byTooltip('Editar Roxo'));
    await t.enterText(find.byKey(const ValueKey('cartao-nome')), 'Amarelo');
    await tocar(t, find.text('Salvar'));
    expect(find.widgetWithText(AppBar, 'Amarelo'), findsOneWidget);
    expect(e.cartoes.first.nome, 'Amarelo');
    await tocar(t, find.byTooltip('Editar Amarelo'));
    expect(find.byKey(const ValueKey('cartao-nome')), findsOneWidget);
  });

  testWidgets('o topo de um cartão de trás abre ele, não o de cima', (t) async {
    await preparar(t);
    await t.runAsync(() async {
      await e.salvarCartao(const Cartao(id: 'c2', nome: 'Roxo'));
      await e.salvarCartao(const Cartao(id: 'c3', nome: 'Verde'));
    });
    await abrir(t, e);
    await tocar(t, find.text('Cartões').last);
    final topo = t.getTopLeft(find.byKey(const ValueKey('cartao-c2')));
    await t.tapAt(topo + const Offset(40, 6));
    await assentar(t);
    expect(find.widgetWithText(AppBar, 'Roxo'), findsWidgets);
    expect(find.textContaining('do limite'), findsNothing);
  });

  testWidgets('valores ocultos: cartões e fatura sem números', (t) async {
    addTearDown(() => ocultarValores = false);
    await preparar(t, [item('x', 81200, cartao: 'c1')]);
    ocultarValores = true;
    await abrir(t, e);
    await tocar(t, find.text('Cartões').last);
    final numero = find.textContaining(RegExp(r'R\$ \d'));
    expect(numero, findsNothing);
    await tocar(t, find.byKey(const ValueKey('cartao-c1')));
    expect(numero, findsNothing);
    expect(find.text('limite de R\$ ••••'), findsOneWidget);
  });
}
