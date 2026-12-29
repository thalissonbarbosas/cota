import 'package:cota/app/ajuda.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'apoio.dart';

void main() {
  testWidgets('o ⓘ abre a explicação de cada tela', (t) async {
    final e = await t.runAsync(novoEstado);
    await abrir(t, e!);
    Future<void> ver(Ajuda a) async {
      await tocar(t, find.byKey(ValueKey('ajuda-${a.name}')).first);
      expect(find.text(a.titulo), findsWidgets);
      expect(find.text(a.explicacoes.first.titulo), findsOneWidget);
      Navigator.of(t.element(find.text(a.titulo).last)).pop();
      await assentar(t);
    }

    await ver(Ajuda.mes);
    await tocar(t, find.text('Metas'));
    await ver(Ajuda.metas);
    await tocar(t, find.text('Planos'));
    await ver(Ajuda.planos);
    await tocar(t, find.text('Cartões'));
    await ver(Ajuda.cartoes);
    await tocar(t, find.text('Mais'));
    await t.scrollUntilVisible(
      find.byKey(const ValueKey('ajuda-backup')),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await ver(Ajuda.backup);
  });

  testWidgets('dúvidas frequentes em Mais abrem a resposta', (t) async {
    final e = await t.runAsync(novoEstado);
    await abrir(t, e!);
    await tocar(t, find.text('Mais'));
    await t.scrollUntilVisible(
      find.text('Dúvidas frequentes'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await t.drag(find.byType(Scrollable).last, const Offset(0, -200));
    await assentar(t);
    await tocar(t, find.text('Dúvidas frequentes'));
    final p = perguntasFrequentes.first;
    expect(find.text(p.texto), findsNothing);
    await tocar(t, find.text(p.titulo));
    expect(find.text(p.texto), findsOneWidget);
  });
}
