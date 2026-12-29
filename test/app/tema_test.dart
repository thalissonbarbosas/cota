import 'package:cota/app/estado.dart';
import 'package:cota/app/metas/form_meta.dart';
import 'package:cota/app/mais/form_membro.dart';
import 'package:cota/app/mes/folha_item.dart';
import 'package:cota/app/tema.dart';
import 'package:cota/domain/modelos.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'apoio.dart';

double contraste(Color a, Color b) {
  final x = a.computeLuminance() + .05;
  final y = b.computeLuminance() + .05;
  return x > y ? x / y : y / x;
}

void main() {
  test('todo texto passa de 4,5:1', () {
    for (final c in coresDeMembro) {
      expect(contraste(sobre(Color(c)), Color(c)), greaterThan(4.5));
    }
    for (final p in [Paleta.clara, Paleta.escura]) {
      for (final fundo in [p.fundo, p.superficie]) {
        expect(contraste(p.texto, fundo), greaterThan(4.5));
        expect(contraste(p.secundario, fundo), greaterThan(4.5));
        expect(contraste(p.positivo, fundo), greaterThan(4.5));
        expect(contraste(p.alerta, fundo), greaterThan(4.5));
      }
      expect(contraste(p.alerta, p.fundoAlerta), greaterThan(4.5));
      expect(contraste(p.sobreSuave, p.suave), greaterThan(4.5));
      expect(contraste(p.secundario, p.campo), greaterThan(4.5));
    }
  });

  for (final escuro in [false, true]) {
    testWidgets(
      'telas cabem em celular pequeno com letra grande, escuro=$escuro',
      (t) async {
        late AppEstado e;
        await t.runAsync(() async {
          e = await novoEstado();
          await e.salvarReceitaECotas(const Receita(receita: 2010000), const [
            Cota(destino: idInvestimento, valor: 1),
            Cota(destino: idCasa, valor: 908500),
            Cota(destino: 'a', valor: 600000),
            Cota(destino: 'b', valor: 300000),
          ], repetir: true);
          await e.salvarCartao(
            const Cartao(id: 'c', nome: 'Azul', limite: 900000),
          );
          await e.itensRepo.salvarTodos([
            item('x', 12345678, cartao: 'c', parcela: const Parcela(1, 12)),
            item('y', 100, membro: 'casa', meta: 50),
          ]);
          await e.salvarMeta(
            const Meta(
              id: 'm',
              nome: 'Reserva',
              alvo: 123456789,
              atual: 12345678,
              aporte: 1250,
              membroId: 'casa',
            ),
          );
        });
        t.platformDispatcher.platformBrightnessTestValue = escuro
            ? Brightness.dark
            : Brightness.light;
        t.platformDispatcher.textScaleFactorTestValue = 1.3;
        addTearDown(t.platformDispatcher.clearAllTestValues);
        await abrir(t, e);
        t.view.physicalSize = const Size(800, 1500);
        await assentar(t);
        await tocar(t, find.byKey(const ValueKey('aba-casa')));
        expect(find.text('9.085'), findsOneWidget);
        await tocar(t, find.byTooltip('Adicionar item'));
        expect(find.byType(FolhaItem), findsOneWidget);
        await tocar(t, find.byTooltip('Cancelar'));
        await tocar(t, find.text('Metas'));
        await tocar(t, find.byKey(const ValueKey('meta-m')));
        await tocar(t, find.byKey(const ValueKey('meta-prazo')));
        await tocar(t, find.text('Dez'));
        expect(e.metas.single.prazo, const Competencia(2028, 12));
        await tocar(t, find.byTooltip('Editar meta'));
        expect(find.byType(FormMeta), findsOneWidget);
        Navigator.of(t.element(find.byType(FormMeta))).pop();
        await assentar(t);
        await tocar(t, find.byTooltip('Voltar'));
        await tocar(t, find.text('Cartões'));
        await tocar(t, find.text('Azul'));
        await tocar(t, find.byTooltip('Voltar'));
        await tocar(t, find.text('Mais'));
        expect(t.takeException(), isNull);
      },
    );
  }

  testWidgets('o teclado não cobre o Salvar', (t) async {
    late AppEstado e;
    await t.runAsync(() async => e = await novoEstado());
    await abrir(t, e);
    await tocar(t, find.byTooltip('Adicionar item'));
    t.view.viewInsets = const FakeViewPadding(bottom: 900);
    await assentar(t);
    final salvar = t.getRect(find.byKey(const ValueKey('salvar-item')));
    expect(salvar.bottom, lessThanOrEqualTo((2400 - 900) / 2.5));
  });

  for (final brilho in Brightness.values) {
    testWidgets('a aba aberta é legível no tema $brilho', (t) async {
      late AppEstado e;
      await t.runAsync(() async => e = await novoEstado());
      t.platformDispatcher.platformBrightnessTestValue = brilho;
      addTearDown(t.platformDispatcher.clearAllTestValues);
      await abrir(t, e);
      for (final id in ['casa', 'a', 'b']) {
        await tocar(t, find.byKey(ValueKey('aba-$id')));
        final estilo = t
            .widget<TextButton>(find.byKey(ValueKey('aba-$id')))
            .style!;
        final fundo = estilo.backgroundColor!.resolve({})!;
        final texto = estilo.foregroundColor!.resolve({})!;
        expect(contraste(texto, fundo), greaterThan(4.5));
      }
    });
  }

  testWidgets('a barra de baixo é legível no tema claro', (t) async {
    late AppEstado e;
    await t.runAsync(() async => e = await novoEstado());
    await abrir(t, e);
    for (final nome in ['Mês', 'Metas']) {
      final cor = t.widget<Text>(find.text(nome).last).style!.color!;
      expect(contraste(cor, Paleta.clara.navegacao), greaterThan(4.5));
    }
  });

  test('avisos legíveis nos dois temas', () {
    for (final b in Brightness.values) {
      final tema = temaCota(b).snackBarTheme;
      final fundo = tema.backgroundColor!;
      expect(contraste(tema.contentTextStyle!.color!, fundo), greaterThan(4.5));
      expect(contraste(tema.actionTextColor!, fundo), greaterThan(4.5));
    }
  });
}
