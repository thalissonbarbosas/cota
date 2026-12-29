import 'package:cota/data/conversao_importacao.dart';
import 'package:cota/data/importador.dart';
import 'package:cota/data/planilha.dart';
import 'package:cota/domain/modelos.dart';
import 'package:flutter_test/flutter_test.dart';

import 'planilha_falsa.dart';

void main() {
  final imp = importar(planilhaFalsa(planilhaCompleta()));
  ItemImportado um(String nome) =>
      imp.itens.singleWhere((i) => i.descricao == nome);

  test('entram recorrentes e parcelas abertas; fatura e avulso não', () {
    expect(imp.itens.map((i) => i.descricao).toSet(), {
      'Academia',
      'Remédio',
      'Celular',
      'Aluguel',
      'Notebook',
    });
    expect(imp.recorrentes, 3);
    expect(imp.parcelas, 2);
  });

  test('a parcela avança e os centavos batem', () {
    expect(um('Notebook').parcela, const Parcela(11, 12));
    expect(um('Notebook').dividido, isTrue);
    expect(um('Notebook').valor, 130000);
    expect(um('Celular').parcela, const Parcela(3, 3));
    expect(um('Academia').valor, 12050);
    expect(um('Remédio').categoria, 'Família');
  });

  test('metas, aportes e cartões', () {
    expect(imp.metas.map((m) => m.nome), ['Emergência', 'Viagem']);
    expect(imp.metas.first.percentual, 2000);
    expect(imp.metas.last.bloco, 'Ana');
    expect(imp.aportes, {null: 200000, 'Ana': 100000});
    expect(imp.cartoes, hasLength(4));
    expect(imp.cartoes.last.limite, isNull);
  });

  test('layout antigo: meta do item e parcela entre parênteses', () {
    final antigo = importar(
      planilhaFalsa({'Novembro': mesAntigo(), 'Dezembro': mesAntigo()}),
    );
    final por = {for (final i in antigo.itens) i.descricao: i};
    expect(por.keys.toSet(), {'Notebook', 'Mercado', 'Lavadora'});
    expect(por['Mercado']!.meta, 120000);
    expect(por['Lavadora']!.parcela, const Parcela(5, 10));
    expect(por['Notebook']!.parcela, const Parcela(6, 12));
  });

  test('sem a aba Dezembro ou sem ser xlsx, avisa', () {
    expect(
      () => importar(planilhaFalsa({'Janeiro': mesAntigo()})),
      throwsA(isA<PlanilhaInvalida>()),
    );
    expect(() => importar([1, 2, 3]), throwsA(isA<PlanilhaInvalida>()));
  });

  group('conversão', () {
    const ana = Membro(id: 'a', nome: 'Ana', cor: 1);
    const bia = Membro(id: 'b', nome: 'Bia', cor: 2);
    var n = 0;
    DadosImportados converter(List<Membro> p, {bool familiar = true}) =>
        converterImportacao(
          imp,
          pessoas: p,
          familiar: familiar,
          mes: const Competencia(2027, 1),
          novoId: () => 'id${n++}',
        );

    test('familiar: dono pelo nome, divididos meio a meio', () {
      final d = converter([bia, ana]);
      Item item(String nome) => d.itens.singleWhere((i) => i.descricao == nome);
      expect(item('Academia').membroId, 'a');
      expect(item('Celular').membroId, 'b');
      expect(item('Aluguel').membroId, idCasa);
      expect(item('Aluguel').recorrente, isTrue);
      expect(item('Notebook').divisao, {'a': 5000, 'b': 5000});
      expect(d.aportes, {idCasa: 200000, 'a': 100000});
    });

    test('cartão só é ligado quando é um só', () {
      final d = converter([ana, bia]);
      final azul = d.cartoes.firstWhere((c) => c.nome == 'Azul').id;
      final loja = d.cartoes.firstWhere((c) => c.nome == 'Loja').id;
      Item item(String nome) => d.itens.singleWhere((i) => i.descricao == nome);
      expect(item('Academia').cartaoId, azul);
      expect(item('Notebook').cartaoId, loja);
      expect(item('Remédio').cartaoId, isNull);
      expect(item('Remédio').formaPagamento, 'Cartão');
    });

    test('pessoal: só o bloco da pessoa e a parte dela', () {
      final d = converter([ana], familiar: false);
      expect(d.itens.map((i) => i.descricao).toSet(), {
        'Academia',
        'Remédio',
        'Notebook',
      });
      expect(d.itens.last.valor, 65000);
      expect(d.itens.last.divisao, isNull);
      expect(d.metas.single.nome, 'Viagem');
    });
  });
}
