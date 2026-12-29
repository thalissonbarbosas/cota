import 'package:cota/app/estado.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'apoio.dart';

void main() {
  late AppEstado e;

  Future<void> preparar(WidgetTester t) => t.runAsync(() async {
    e = await novoEstado();
    await e.db.insert('cotas', {
      'competencia': '2027-01',
      'destino': 'a',
      'valor': 600000,
    });
    await e.itensRepo.salvarTodos([
      item('x', 10000, pago: true),
      item('y', 30000),
      item('inv', 100000, categoria: 'Investimento'),
      item('div', 80000, divisao: {'a': 5000, 'b': 5000}),
    ]);
    await e.recarregar();
  });

  Finder total(String nome, String valor) => find.descendant(
    of: find.byKey(ValueKey('total-$nome')),
    matching: find.text(valor),
  );

  testWidgets('a aba do membro mostra os 4 totais e o pago', (t) async {
    await preparar(t);
    await abrir(t, e);
    expect(total('Receita', 'R\$ 6.000,00'), findsOneWidget);
    expect(total('Gastos', 'R\$ 800,00'), findsOneWidget);
    expect(total('Investimento', 'R\$ 1.000,00'), findsOneWidget);
    expect(total('Saldo previsto', 'R\$ 4.200,00'), findsOneWidget);
    expect(total('Pago', '13%'), findsOneWidget);
  });

  testWidgets('tocar no quadrado marca pago e atualiza o total', (t) async {
    await preparar(t);
    await abrir(t, e);
    await tocar(t, find.byKey(const ValueKey('pago-y')));
    expect(total('Pago', '50%'), findsOneWidget);
    await tocar(t, find.byKey(const ValueKey('pago-y')));
    expect(total('Pago', '13%'), findsOneWidget);
  });

  testWidgets('navega entre meses', (t) async {
    await preparar(t);
    await abrir(t, e);
    await tocar(t, find.byTooltip('Próximo mês'));
    expect(find.text('Fevereiro 2027'), findsOneWidget);
    expect(find.text('Nenhum item neste mês.'), findsOneWidget);
  });
}
