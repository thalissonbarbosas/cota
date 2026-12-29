import 'package:cota/app/estado.dart';
import 'package:cota/app/formato.dart';
import 'package:cota/domain/modelos.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../data/planilha_falsa.dart';
import 'apoio.dart';

Future<void> esperar(WidgetTester t, bool Function() ate) async {
  for (var i = 0; i < 100 && !ate(); i++) {
    await assentar(t);
  }
  await assentar(t);
}

void main() {
  tearDown(() => ocultarValores = false);

  Future<void> membro(WidgetTester t, String nome) async {
    await tocar(t, find.text('+ Adicionar membro'));
    await t.enterText(find.byKey(const ValueKey('membro-nome')), nome);
    await t.pump();
    await tocar(t, find.text('Salvar'));
  }

  testWidgets('primeiro uso: familiar, importa, cria PIN e abre o mês', (
    t,
  ) async {
    late AppEstado e;
    await t.runAsync(() async => e = await estadoVazio());
    (e.arquivos as ArquivosFalsos).escolhido = planilhaFalsa(
      planilhaCompleta(),
    );
    await abrir(t, e);
    expect(find.text('Bem-vindo ao Cota'), findsOneWidget);
    await tocar(t, find.byKey(const ValueKey('comecar')));
    expect(find.text('Passo 1 de 4'), findsOneWidget);
    await tocar(t, find.byKey(const ValueKey('backup-depois')));
    await membro(t, 'Ana');
    await membro(t, 'Bia');
    await tocar(t, find.text('Escolher .xlsx'));
    expect(find.textContaining('✓ 2 parcelas abertas'), findsOneWidget);
    await t.ensureVisible(find.byKey(const ValueKey('continuar')));
    await tocar(t, find.byKey(const ValueKey('continuar')));
    await esperar(t, () => e.pronto);
    for (var vez = 0; vez < 2; vez++) {
      for (final d in ['1', '2', '3', '4']) {
        await t.tap(find.byKey(ValueKey('tecla-$d')));
        await t.pump();
      }
      await tocar(t, find.text('Continuar'));
    }
    await esperar(t, () => e.cadeado.temPin);
    expect(find.text('Janeiro 2027'), findsOneWidget);
    expect(find.text('Academia', skipOffstage: false), findsOneWidget);
    expect(find.textContaining('11/12', skipOffstage: false), findsOneWidget);
  });

  Future<void> ateCategorias(WidgetTester t, AppEstado e) async {
    await abrir(t, e);
    await tocar(t, find.byKey(const ValueKey('comecar')));
    await tocar(t, find.byKey(const ValueKey('backup-depois')));
    await tocar(t, find.text('Pessoal'));
    await membro(t, 'Ana');
    await tocar(t, find.byKey(const ValueKey('continuar')));
    expect(find.text('Suas categorias'), findsOneWidget);
  }

  testWidgets('primeiro uso: escolhe sugestões e cria a própria categoria', (
    t,
  ) async {
    late AppEstado e;
    await t.runAsync(() async => e = await estadoVazio());
    await ateCategorias(t, e);
    await tocar(t, find.byKey(const ValueKey('sugestao-Família')));
    await t.enterText(find.byKey(const ValueKey('nova-categoria')), 'Pets');
    await tocar(t, find.byKey(const ValueKey('criar-categoria')));
    expect(find.text('Continuar com 3'), findsOneWidget);
    await tocar(t, find.byKey(const ValueKey('categorias-continuar')));
    await esperar(t, () => e.pronto);
    expect(e.categorias, ['Casa', 'Pessoal', 'Pets']);
    expect(find.text('Passo 4 de 4'), findsOneWidget);
  });

  testWidgets('primeiro uso: começar do zero fica sem categorias', (t) async {
    late AppEstado e;
    await t.runAsync(() async => e = await estadoVazio());
    await ateCategorias(t, e);
    await tocar(t, find.byKey(const ValueKey('do-zero')));
    await esperar(t, () => e.pronto);
    expect(e.categorias, isEmpty);
  });

  testWidgets('primeiro uso: o voltar do Android volta um passo', (t) async {
    late AppEstado e;
    await t.runAsync(() async => e = await estadoVazio());
    await ateCategorias(t, e);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('Como você vai usar?'), findsOneWidget);
  });

  testWidgets('primeiro uso com planilha mantém as categorias iniciais', (
    t,
  ) async {
    late AppEstado e;
    await t.runAsync(() async => e = await estadoVazio());
    (e.arquivos as ArquivosFalsos).escolhido = planilhaFalsa(
      planilhaCompleta(),
    );
    await abrir(t, e);
    await tocar(t, find.byKey(const ValueKey('comecar')));
    await tocar(t, find.byKey(const ValueKey('backup-depois')));
    await membro(t, 'Ana');
    await tocar(t, find.text('Escolher .xlsx'));
    await t.ensureVisible(find.byKey(const ValueKey('continuar')));
    await tocar(t, find.byKey(const ValueKey('continuar')));
    await esperar(t, () => e.pronto);
    expect(e.categorias, containsAll(['Casa', 'Qualidade', 'Empresa']));
  });

  testWidgets('primeiro uso: voltar de um passo para o anterior', (t) async {
    late AppEstado e;
    await t.runAsync(() async => e = await estadoVazio());
    await ateCategorias(t, e);
    await tocar(t, find.byKey(const ValueKey('passo-voltar')));
    expect(find.text('Como você vai usar?'), findsOneWidget);
    expect(find.text('Ana'), findsOneWidget);
  });

  testWidgets('bloqueado, o app pede o PIN e esconde o conteúdo', (t) async {
    late AppEstado e;
    await t.runAsync(() async {
      e = await novoEstado();
      await e.cadeado.criarPin('1234');
      await e.salvarItem(item('x', 100));
    });
    await abrir(t, e);
    expect(find.text('Item x'), findsOneWidget);
    e.cadeado.bloqueado = true;
    e.cadeado.saiu();
    e.cadeado.notifyListeners();
    await t.pump();
    expect(find.text('Digite seu PIN'), findsOneWidget);
    expect(find.text('Item x'), findsNothing);
  });

  testWidgets('trocar para Pessoal e voltar não perde nada', (t) async {
    late AppEstado e;
    await t.runAsync(() async {
      e = await novoEstado();
      await e.salvarReceitaECotas(const Receita(receita: 10000), const [
        Cota(destino: 'a', valor: 3000),
        Cota(destino: 'casa', valor: 2000),
      ], repetir: true);
      await e.mudarModo(false);
    });
    expect(e.abas.map((m) => m.id), ['a']);
    expect(e.totais(e.aba).receita, 10000);
    await t.runAsync(() async {
      await e.salvarReceitaECotas(const Receita(receita: 10000), const [
        Cota(destino: idInvestimento, valor: 500),
      ], repetir: true);
      await e.mudarModo(true);
    });
    expect(e.abas, hasLength(3));
    expect(e.cotaDe('casa'), 2000);
    expect(e.cotaDe(idInvestimento), 500);
  });

  testWidgets('o olho oculta todos os valores', (t) async {
    late AppEstado e;
    await t.runAsync(() async {
      e = await novoEstado();
      await e.salvarItem(item('x', 12345));
    });
    await abrir(t, e);
    expect(find.text('R\$ 123,45'), findsWidgets);
    await tocar(t, find.byTooltip('Ocultar valores'));
    expect(find.textContaining('123,45'), findsNothing);
    expect(find.text('R\$ ••••'), findsWidgets);
    await tocar(t, find.byTooltip('Mostrar valores'));
    expect(find.text('R\$ 123,45'), findsWidgets);
  });

  testWidgets('busca por texto e por pago', (t) async {
    late AppEstado e;
    await t.runAsync(() async {
      e = await novoEstado();
      await e.itensRepo.salvarTodos([
        item('luz', 100, pago: true),
        item('agua', 200, membro: 'b'),
      ]);
      await e.recarregar();
    });
    await abrir(t, e);
    await tocar(t, find.byTooltip('Buscar'));
    expect(find.text('Item luz'), findsOneWidget);
    expect(find.text('Item agua'), findsOneWidget);
    await t.enterText(find.byKey(const ValueKey('busca')), 'LUZ');
    await t.pump();
    expect(find.text('Item agua'), findsNothing);
    await t.enterText(find.byKey(const ValueKey('busca')), '');
    await t.pump();
    await t.ensureVisible(find.byKey(const ValueKey('filtro-Pago')));
    await tocar(t, find.byKey(const ValueKey('filtro-Pago')));
    await tocar(t, find.text('Não pago').last);
    expect(find.text('Item luz'), findsNothing);
    expect(find.text('Item agua'), findsOneWidget);
  });

  testWidgets('categoria: criar, renomear e remover', (t) async {
    late AppEstado e;
    await t.runAsync(() async {
      e = await novoEstado();
      await e.salvarItem(item('x', 100, categoria: 'Viagem'));
    });
    await abrir(t, e);
    await tocar(t, find.text('Mais'));
    await tocar(t, find.text('Categorias'));
    await tocar(t, find.byTooltip('Adicionar categoria'));
    await t.enterText(find.byKey(const ValueKey('categoria-nome')), 'Pets');
    await tocar(t, find.text('Salvar'));
    expect(e.categorias, contains('Pets'));
    await tocar(t, find.text('Viagem').last);
    await t.enterText(find.byKey(const ValueKey('categoria-nome')), 'Férias');
    await tocar(t, find.text('Salvar'));
    expect(e.itens.single.categoria, 'Férias');
    await tocar(t, find.byTooltip('Remover Férias'));
    await tocar(t, find.text('Remover'));
    expect(e.categorias, isNot(contains('Férias')));
    expect(e.itens, hasLength(1));
  });

  testWidgets('backup pede senha de 8 e compartilha o .finbackup', (t) async {
    late AppEstado e;
    await t.runAsync(() async => e = await novoEstado());
    final arquivos = e.arquivos as ArquivosFalsos;
    await abrir(t, e);
    await tocar(t, find.text('Mais'));
    await t.scrollUntilVisible(
      find.text('Fazer backup'),
      100,
      scrollable: find.byType(Scrollable).last,
    );
    await tocar(t, find.text('Fazer backup'));
    await t.enterText(find.byKey(const ValueKey('senha')), 'curta');
    await t.enterText(find.byKey(const ValueKey('senha-repetida')), 'curta');
    await tocar(t, find.text('Continuar'));
    expect(find.text('Senha do backup'), findsOneWidget);
    await t.enterText(find.byKey(const ValueKey('senha')), 'senha forte');
    await t.enterText(
      find.byKey(const ValueKey('senha-repetida')),
      'senha forte',
    );
    await t.pump();
    await tocar(t, find.text('Continuar'));
    await esperar(t, () => arquivos.compartilhado != null);
    expect(arquivos.nome, 'cota-2027-01-05.finbackup');
  });

  test('membro em uso não é removido', () async {
    final e = await novoEstado();
    await e.salvarItem(item('x', 100, divisao: {'a': 5000, 'b': 5000}));
    expect(await e.removerMembro(e.membro('b')!), isFalse);
    await e.excluirItem(e.itens.single);
    expect(await e.removerMembro(e.membro('b')!), isTrue);
    expect(e.pessoas.map((p) => p.id), ['a']);
  });
}
