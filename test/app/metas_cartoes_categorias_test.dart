import 'dart:convert';

import 'package:cota/app/estado.dart';
import 'package:cota/data/exportar_csv.dart';
import 'package:cota/domain/modelos.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'apoio.dart';

void main() {
  group('banco', () {
    test(
      'meta guarda ícone e prazo; cartão o fechamento; categoria o teto',
      () async {
        final e = await novoEstado();
        await e.salvarMeta(
          const Meta(
            id: 'm',
            nome: 'Viagem',
            alvo: 100,
            atual: 0,
            aporte: 0,
            icone: 'viagem',
            prazo: Competencia(2027, 9),
          ),
        );
        await e.salvarCartao(
          const Cartao(id: 'c', nome: 'C', fechamentoDia: 3, vencimentoDia: 10),
        );
        await e.mudarTetoDaCategoria('Pessoal', 150000);
        expect(e.metas.single.icone, 'viagem');
        expect(e.metas.single.prazo, const Competencia(2027, 9));
        expect(e.cartoes.single.fechamentoDia, 3);
        expect(e.tetos, {'Pessoal': 150000});
        await e.renomearCategoria('Pessoal', 'Eu');
        expect(e.tetos, {'Eu': 150000});
        await e.mudarTetoDaCategoria('Eu', null);
        expect(e.tetos, isEmpty);
      },
    );
  });

  group('CSV', () {
    test('ponto e vírgula, vírgula decimal, aspas e sem excluídos', () {
      final bytes = csvDosItens(
        [
          item('a', 123456, cartao: 'c', parcela: const Parcela(2, 5)),
          item(
            'b',
            5,
            divisao: {'a': 5000, 'b': 5000},
          ).copyWith(descricao: 'Pão; "fresco"'),
          item('c', 100).copyWith(excluido: true),
        ],
        {'a': 'Ana', 'b': 'Bia', 'c': 'Azul'},
      );
      expect(bytes.take(3), [0xEF, 0xBB, 0xBF]);
      final linhas = utf8.decode(bytes.sublist(3)).trim().split('\r\n');
      expect(linhas, hasLength(3));
      expect(linhas[0], startsWith('Mês;Membro;Descrição'));
      expect(
        linhas[1],
        '2027-01;Ana;Item a;Pessoal;1234,56;não;Azul;2/5;não;;;',
      );
      expect(linhas[2], contains('"Pão; ""fresco"""'));
      expect(linhas[2], contains(';0,05;'));
      expect(linhas[2], contains('Ana 50% · Bia 50%'));
    });

    test('item de plano sai com o nome do plano e da linha', () {
      final bytes = csvDosItens(
        [item('a', 100).copyWith(linhaPlanoId: 'l1')],
        {'a': 'Ana', 'l1': 'Apartamento · Mensalidade'},
      );
      final linha = utf8.decode(bytes.sublist(3)).trim().split('\r\n')[1];
      expect(linha, endsWith(';Apartamento · Mensalidade'));
    });

    test('texto que parece fórmula sai como texto, valor negativo não', () {
      final bytes = csvDosItens(
        [item('a', -1500).copyWith(descricao: '=HYPERLINK("x")')],
        {'a': '@Ana'},
      );
      final linha = utf8.decode(bytes.sublist(3)).trim().split('\r\n')[1];
      expect(linha, startsWith('2027-01;\'@Ana;"\'=HYPERLINK(""x"")";'));
      expect(linha, contains(';-15,00;'));
    });

    test('exporta o mês aberto com o nome do mês', () async {
      final e = await novoEstado();
      await e.itensRepo.salvarTodos([item('x', 1000)]);
      await e.exportarCsv(anoTodo: false);
      final a = e.arquivos as ArquivosFalsos;
      expect(a.nome, 'cota-2027-01.csv');
      expect(utf8.decode(a.compartilhado!), contains('Item x'));
      await e.exportarCsv(anoTodo: true);
      expect(a.nome, 'cota-2027.csv');
    });
  });

  group('telas', () {
    late AppEstado e;

    testWidgets('página da meta mostra quanto terá na data e o ideal', (
      t,
    ) async {
      await t.runAsync(() async {
        e = await novoEstado();
        await e.salvarMeta(
          const Meta(
            id: 'm',
            nome: 'Viagem',
            alvo: 1200000,
            atual: 300000,
            aporte: 50000,
            membroId: 'casa',
            prazo: Competencia(2027, 9),
          ),
        );
      });
      await abrir(t, e);
      await tocar(t, find.text('Metas'));
      expect(find.byIcon(Icons.flight_outlined), findsOneWidget);
      expect(find.textContaining('até set/2027'), findsOneWidget);
      await tocar(t, find.byKey(const ValueKey('meta-m')));
      expect(find.text('Em Setembro 2027 você terá'), findsOneWidget);
      expect(
        t.widget<Text>(find.byKey(const ValueKey('meta-na-data'))).data,
        'R\$ 7.000',
      );
      expect(
        t.widget<Text>(find.byKey(const ValueKey('meta-ideal'))).data,
        'R\$ 1.125',
      );
      expect(find.text('Faltam R\$ 5.000 na data.'), findsOneWidget);
    });

    testWidgets('categoria acima do teto avisa na aba', (t) async {
      await t.runAsync(() async {
        e = await novoEstado();
        await e.itensRepo.salvarTodos([item('x', 15000)]);
        await e.mudarTetoDaCategoria('Pessoal', 10000);
      });
      await abrir(t, e);
      expect(find.byKey(const ValueKey('passou-Pessoal')), findsOneWidget);
      await tocar(
        t,
        find.descendant(
          of: find.byType(TabBar),
          matching: find.text('Pessoal'),
        ),
      );
      expect(find.text('Passou R\$ 50 do teto'), findsOneWidget);
    });

    testWidgets('parcelas futuras aparecem no resumo do membro', (t) async {
      await t.runAsync(() async {
        e = await novoEstado();
        await e.itensRepo.salvarTodos([
          item('tv', 30000, parcela: const Parcela(1, 3)),
        ]);
        await e.recarregar();
      });
      await abrir(t, e);
      expect(find.byKey(const ValueKey('parcelas-futuras')), findsOneWidget);
      expect(find.text('próximo mês R\$ 300'), findsOneWidget);
    });

    testWidgets('compra no cartão depois do fechamento vai para a fatura '
        'seguinte', (t) async {
      await t.runAsync(() async {
        e = await novoEstado();
        await e.salvarCartao(
          const Cartao(
            id: 'c',
            nome: 'Azul',
            titularId: 'a',
            fechamentoDia: 3,
            vencimentoDia: 10,
          ),
        );
        await e.itensRepo.salvarTodos([item('velho', 100, cartao: 'c')]);
        await e.recarregar();
        await e.alternarFaturaPaga(e.faturas.single);
      });
      await abrir(t, e);
      await tocar(t, find.byTooltip('Adicionar item'));
      await t.enterText(find.byKey(const ValueKey('valor')), '80');
      await t.enterText(find.byKey(const ValueKey('descricao')), 'Livro');
      await tocar(t, find.widgetWithText(ChoiceChip, 'Azul'));
      expect(find.textContaining('Fevereiro 2027'), findsOneWidget);
      await t.ensureVisible(find.byKey(const ValueKey('salvar-item')));
      await tocar(t, find.byKey(const ValueKey('salvar-item')));
      expect(find.text('Lançado em Fevereiro 2027'), findsOneWidget);
      final fev = await t.runAsync(
        () => e.itensRepo.doMes(const Competencia(2027, 2)),
      );
      expect(fev!.single.descricao, 'Livro');
      expect(fev.single.pago, isFalse);
    });
  });
}
