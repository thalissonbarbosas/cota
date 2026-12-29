import 'package:cota/domain/calculos.dart';
import 'package:cota/domain/modelos.dart';
import 'package:flutter_test/flutter_test.dart';

// Exemplos de docs/regras-de-calculo.md, com valores inventados e contas feitas à mão.
const julho = Competencia(2026, 7);

Item item(
  String id,
  int valor, {
  String membro = 'a',
  bool pago = false,
  Parcela? parcela,
  bool recorrente = false,
  Map<String, int>? divisao,
  String? cartao,
  Competencia competencia = julho,
}) => Item(
  id: id,
  competencia: competencia,
  membroId: membro,
  descricao: id,
  categoria: 'Pessoal',
  valor: valor,
  pago: pago,
  parcela: parcela,
  recorrente: recorrente,
  divisao: divisao,
  cartaoId: cartao,
);

void main() {
  group('receita e cotas da Casa', () {
    test('receita líquida soma extras e desconta impostos', () {
      expect(
        receitaLiquida(receita: 2000000, extras: 100000, impostos: 90000),
        2010000,
      );
    });

    test('a sobra das cotas é R\$ 15', () {
      const cotas = [
        Cota(destino: 'investimento', valor: 200000),
        Cota(destino: 'casa', valor: 908500),
        Cota(destino: 'a', valor: 600000),
        Cota(destino: 'b', valor: 300000),
      ];
      expect(sobraDasCotas(2010000, cotas), 1500);
    });

    test('cotas acima da receita dão sobra negativa (faltam R\$ 2.085)', () {
      const cotas = [
        Cota(destino: 'investimento', valor: 200000),
        Cota(destino: 'casa', valor: 908500),
        Cota(destino: 'a', valor: 600000),
        Cota(destino: 'b', valor: 300000),
      ];
      expect(sobraDasCotas(1800000, cotas), -208500);
    });

    test('percentual da cota é inteiro e arredondado', () {
      expect(percentual(908500, 1800000), 50);
      expect(percentual(300000, 1800000), 17);
    });

    test('percentual sobre receita zero é zero', () {
      expect(percentual(1000, 0), 0);
    });
  });

  group('saldo previsto do membro', () {
    test('receita − gastos − investimento', () {
      expect(
        saldoPrevisto(receita: 600000, gastos: 410000, investimento: 90000),
        100000,
      );
    });

    test(
      'totais contam a parte do membro nos divididos e o que já foi pago',
      () {
        final itens = [
          item('notebook', 61000, pago: true),
          item('academia', 20000),
          item('hospedagem', 80000, divisao: {'a': 5000, 'b': 5000}),
          item('perfume', 20000, membro: 'b'),
        ];
        final t = totaisDoMembro(
          membroId: 'a',
          itens: itens,
          receita: 600000,
          investimento: 100000,
        );
        expect(t.gastos, 61000 + 20000 + 40000);
        expect(t.pago, 61000);
        expect(t.aPagar, 20000 + 40000);
        expect(t.saldo, 600000 - 121000 - 100000);
      },
    );
  });

  group('divisão de itens', () {
    test('50/50 de R\$ 800 dá R\$ 400 para cada', () {
      expect(dividir(80000, {'a': 5000, 'b': 5000}), {'a': 40000, 'b': 40000});
    });

    test('o centavo que sobra vai para o primeiro', () {
      expect(dividir(101, {'a': 5000, 'b': 5000}), {'a': 51, 'b': 50});
    });

    test('estorno dividido soma o total', () {
      expect(dividir(-101, {'a': 5000, 'b': 5000}), {'a': -51, 'b': -50});
    });

    test('Investimento sai dos gastos', () {
      const inv = Item(
        id: 'i',
        competencia: julho,
        membroId: 'a',
        descricao: 'i',
        categoria: categoriaInvestimento,
        valor: 100000,
      );
      final t = totaisDoMes(
        membroId: 'a',
        itens: [inv, item('x', 5000)],
        receita: 600000,
      );
      expect(t.gastos, 5000);
      expect(t.investimento, 100000);
    });

    test('aporte pulado não conta no investimento do mês', () {
      const pulado = Item(
        id: 'p',
        competencia: julho,
        membroId: 'a',
        descricao: 'p',
        categoria: categoriaInvestimento,
        valor: 30000,
        metaId: 'm',
        aporte: EstadoAporte.ignorado,
      );
      final t = totaisDoMes(
        membroId: 'a',
        itens: [pulado, item('x', 5000)],
        receita: 600000,
      );
      expect([t.gastos, t.investimento], [5000, 0]);
    });

    test('peso acima de 100% é recusado, sem estourar a conta', () {
      expect(() => dividir(100, {'a': 10001, 'b': 0}), throwsArgumentError);
      expect(() => Competencia.daChave('2027-13'), throwsFormatException);
    });

    test('70/30', () {
      expect(dividir(100000, {'a': 7000, 'b': 3000}), {'a': 70000, 'b': 30000});
    });

    test('três partes iguais somam o total', () {
      final partes = dividir(10000, divisaoIgual(['a', 'b', 'c']));
      expect(partes, {'a': 3334, 'b': 3333, 'c': 3333});
    });

    test('divisão sem peso positivo é recusada', () {
      expect(() => dividir(100, {}), throwsArgumentError);
      expect(() => dividir(100, {'a': 0}), throwsArgumentError);
    });

    test('membro fora da divisão não paga nada do item dividido', () {
      final hospedagem = item(
        'hospedagem',
        80000,
        divisao: {'a': 5000, 'b': 5000},
      );
      expect(parteDoMembro(hospedagem, 'casa'), 0);
    });
  });

  group('mês seguinte', () {
    var contador = 0;
    String novoId(Item origem) => '${origem.id}-${++contador}';

    test(
      'parcelado avança para a próxima parcela (Notebook 10/12 → 11/12)',
      () {
        final proximo = gerarProximoMes([
          item('notebook', 61000, parcela: const Parcela(10, 12), pago: true),
        ], novoId);
        expect(proximo, hasLength(1));
        expect(proximo.single.parcela, const Parcela(11, 12));
        expect(proximo.single.competencia, const Competencia(2026, 8));
        expect(proximo.single.pago, isFalse);
        expect(proximo.single.valor, 61000);
      },
    );

    test('última parcela não vai para o mês seguinte (última)', () {
      final proximo = gerarProximoMes([
        item('show', 80000, parcela: const Parcela(5, 5)),
      ], novoId);
      expect(proximo, isEmpty);
    });

    test('recorrente volta no mês seguinte como não pago', () {
      final proximo = gerarProximoMes([
        item('internet', 8000, recorrente: true, pago: true),
      ], novoId);
      expect(proximo.single.descricao, 'internet');
      expect(proximo.single.pago, isFalse);
      expect(proximo.single.id, isNot('internet'));
    });

    test('item avulso não vai para o mês seguinte', () {
      expect(gerarProximoMes([item('gasolina extra', 5000)], novoId), isEmpty);
    });

    test('dezembro vira janeiro do ano seguinte', () {
      final proximo = gerarProximoMes([
        item(
          'internet',
          8000,
          recorrente: true,
          competencia: const Competencia(2026, 12),
        ),
      ], novoId);
      expect(proximo.single.competencia, const Competencia(2027, 1));
    });
  });

  group('fatura do cartão', () {
    test('sem total, vale a soma dos itens do cartão', () {
      expect(
        valorDaFatura(itens: [item('a', 200000), item('b', 100000)]),
        300000,
      );
    });

    test('com total, vale o total', () {
      expect(valorDaFatura(total: 600000, itens: [item('a', 200000)]), 600000);
    });

    test('investimento no cartão não conta duas vezes', () {
      final t = totaisDoMes(
        membroId: 'a',
        itens: [
          item(
            'i',
            10000,
            cartao: 'azul',
          ).copyWith(categoria: categoriaInvestimento),
        ],
        receita: 0,
      );
      expect(t.investimento, 10000);
      expect(t.gastos, 0);
    });

    test('itens no cartão contam no membro; o resto da fatura no dono', () {
      final t = totaisDoMes(
        membroId: 'a',
        itens: [
          item('x', 5000),
          item('y', 2000, cartao: 'azul'),
        ],
        receita: 100000,
        faturas: [
          FaturaDoMes(
            cartao: const Cartao(id: 'azul', nome: 'Azul'),
            donoId: 'a',
            itens: [item('y', 2000, cartao: 'azul')],
            total: 9000,
            paga: true,
          ),
        ],
      );
      expect(t.gastos, 14000);
      expect(t.pago, 7000);
    });
  });

  group('metas', () {
    test('Supermercado 900 de 1.200 está dentro da meta', () {
      expect(progressoDaMeta(90000, 120000), closeTo(0.75, 0.001));
      expect(passouDaMeta(90000, 120000), isFalse);
    });

    test('Gasolina 110 de 100 passou da meta', () {
      expect(passouDaMeta(11000, 10000), isTrue);
    });

    const reserva = Meta(
      id: 'emergencia',
      nome: 'Reserva de emergência',
      alvo: 420000,
      atual: 0,
      aporte: 40000,
    );

    test('sem prazo, o aporte do mês é o valor fixo', () {
      expect(aporteDoMes(reserva, const Competencia(2027, 1)), 40000);
    });

    test(
      'com prazo, o aporte do mês é o atual; sem aporte ou pausada, zero',
      () {
        const viagem = Meta(
          id: 'v',
          nome: 'Viagem',
          alvo: 1200000,
          atual: 0,
          aporte: 50000,
          prazo: Competencia(2027, 12),
        );
        expect(aporteDoMes(viagem, const Competencia(2027, 1)), 50000);
        // Sem aporte, nada a confirmar; pausada também não.
        const semFixo = Meta(
          id: 'v',
          nome: 'V',
          alvo: 1200000,
          atual: 0,
          aporte: 0,
          prazo: Competencia(2027, 12),
        );
        expect(aporteDoMes(semFixo, const Competencia(2027, 1)), 0);
        expect(
          aporteDoMes(viagem.comPausa(true), const Competencia(2027, 1)),
          0,
        );
      },
    );

    test(
      'aporte do mês nunca passa do que falta; prazo vencido recomenda tudo',
      () {
        const quase = Meta(
          id: 'q',
          nome: 'Q',
          alvo: 100001,
          atual: 100000,
          aporte: 1000,
        );
        expect(aporteDoMes(quase, const Competencia(2027, 1)), 1);
        const cheia = Meta(
          id: 'c',
          nome: 'C',
          alvo: 1000,
          atual: 1000,
          aporte: 500,
        );
        expect(aporteDoMes(cheia, const Competencia(2027, 1)), 0);
        const vencida = Meta(
          id: 'x',
          nome: 'X',
          alvo: 90000,
          atual: 30000,
          aporte: 1000,
          prazo: Competencia(2026, 12),
        );
        expect(aporteDoMes(vencida, const Competencia(2027, 1)), 1000);
      },
    );

    test('fases: 4 meses de 500 e o resto dividido até a data', () {
      // 12.000 em jan a dez/2027; jan a abr a 500 = 2.000; mai a dez (8
      // meses) dividem 10.000 = 1.250.
      const viagem = Meta(
        id: 'v',
        nome: 'Viagem',
        alvo: 1200000,
        atual: 0,
        aporte: 30000,
        prazo: Competencia(2027, 12),
        fases: [
          FaseAporte(inicio: Competencia(2027, 1), meses: 4, valor: 50000),
        ],
      );
      const jan = Competencia(2027, 1);
      expect(aporteDoMes(viagem, jan), 50000);
      expect(
        aporteDoMes(viagem, const Competencia(2027, 4), desde: jan),
        50000,
      );
      expect(
        aporteDoMes(viagem, const Competencia(2027, 5), desde: jan),
        125000,
      );
      expect(
        aporteDoMes(viagem, const Competencia(2027, 12), desde: jan),
        125000,
      );
      // Sem data, fora das fases vale o aporte da meta.
      expect(
        aporteDoMes(viagem.comPrazo(null), const Competencia(2027, 5)),
        30000,
      );
      // Pausada, nada.
      expect(aporteDoMes(viagem.comPausa(true), jan), 0);
    });

    test('o automático começa depois da última fase', () {
      // Hoje dez/2026, aporte atual 300, fase jan a mar/2027 de 500, data
      // dez/2027: dez pede 300; abr a dez (9 meses) dividem
      // 12.000 - 1.500 - 300 = 10.200 → 1.133,34.
      const m = Meta(
        id: 'm',
        nome: 'M',
        alvo: 1200000,
        atual: 0,
        aporte: 30000,
        prazo: Competencia(2027, 12),
        fases: [
          FaseAporte(inicio: Competencia(2027, 1), meses: 3, valor: 50000),
        ],
      );
      const dez = Competencia(2026, 12);
      expect(aporteDoMes(m, dez), 30000);
      expect(aporteDoMes(m, const Competencia(2027, 3), desde: dez), 50000);
      expect(aporteDoMes(m, const Competencia(2027, 4), desde: dez), 113334);
      expect(foraDasFases(m, dez), 113334);
      expect(fimDasFases(m), const Competencia(2027, 3));
      // Na data, chega no alvo (com o arredondamento para cima).
      final p = projecaoDaMeta(m, 0, const Competencia(2026, 11), m.prazo!);
      expect(p.naData, 30000 + 150000 + 113334 * 9);
    });

    test('fases que cobrem tudo até a data deixam o resto no aporte', () {
      const m = Meta(
        id: 'm',
        nome: 'M',
        alvo: 300000,
        atual: 0,
        aporte: 1000,
        prazo: Competencia(2027, 2),
        fases: [
          FaseAporte(inicio: Competencia(2027, 1), meses: 2, valor: 100000),
        ],
      );
      expect(aporteDoMes(m, const Competencia(2027, 2)), 100000);
      expect(aporteDoMes(m, const Competencia(2027, 3)), 1000);
    });

    test('fase não passa da data nem cruza outra', () {
      const m = Meta(
        id: 'm',
        nome: 'M',
        alvo: 100000,
        atual: 0,
        aporte: 0,
        prazo: Competencia(2027, 6),
        fases: [FaseAporte(inicio: Competencia(2027, 1), meses: 2, valor: 100)],
      );
      FaseAporte f(int mes, int meses) =>
          FaseAporte(inicio: Competencia(2027, mes), meses: meses, valor: 1);
      expect(problemaDaFase(m, f(3, 4)), isNull);
      expect(problemaDaFase(m, f(3, 5)), 'A fase passa da data da meta.');
      expect(problemaDaFase(m, f(2, 1)), 'A fase cruza outra fase.');
      expect(problemaDaFase(m, f(1, 3), antes: m.fases.first), isNull);
      expect(problemaDaFase(m, f(3, 0)), 'A fase precisa de ao menos 1 mês.');
      // Com fases, o guardado na data chega no alvo.
      final p = projecaoDaMeta(m, 0, const Competencia(2026, 12), m.prazo!);
      expect(p.ideal, 24950); // (100.000 - 200) / 4, para cima
      expect(p.naData, 100000);
    });

    test('alvo 4.200 com R\$ 400 por mês leva 11 meses', () {
      expect(mesesParaMeta(reserva, 40000), 11);
    });

    test('11 meses a partir de jan/2027 terminam em nov/2027', () {
      expect(
        mesPrevistoDaMeta(reserva, 40000, const Competencia(2027, 1)),
        const Competencia(2027, 11),
      );
    });

    test('meta já atingida leva zero meses; sem aporte não tem previsão', () {
      const cheia = Meta(
        id: 'x',
        nome: 'x',
        alvo: 1000,
        atual: 1000,
        aporte: 0,
      );
      expect(mesesParaMeta(cheia, 0), 0);
      expect(mesesParaMeta(reserva, 0), isNull);
    });
  });

  const janeiro = Competencia(2027, 1);

  group('projeção da meta', () {
    const meta = Meta(
      id: 'm',
      nome: 'Viagem',
      alvo: 1200000,
      atual: 300000,
      aporte: 10000,
    );

    test('conta os aportes do mês seguinte até o prazo', () {
      final p = projecaoDaMeta(
        meta,
        50000,
        const Competencia(2026, 12),
        const Competencia(2027, 9),
      );
      expect(p.meses, 9);
      expect(p.naData, 750000);
      expect(p.ideal, 100000);
    });

    test('prazo no mês de hoje não tem aporte e pede o que falta', () {
      final p = projecaoDaMeta(meta, 50000, janeiro, janeiro);
      expect(p.meses, 0);
      expect(p.naData, 300000);
      expect(p.ideal, 900000);
    });

    test('ideal arredonda para cima e zera quando já atingiu', () {
      final p = projecaoDaMeta(meta, 0, janeiro, janeiro.somar(7));
      expect(p.ideal, 128572);
      final feita = projecaoDaMeta(
        const Meta(id: 'x', nome: 'x', alvo: 10, atual: 20, aporte: 0),
        0,
        janeiro,
        janeiro.somar(3),
      );
      expect(feita.ideal, 0);
    });
  });

  group('em qual fatura cai', () {
    const fecha3 = Cartao(
      id: 'c',
      nome: 'C',
      fechamentoDia: 3,
      vencimentoDia: 10,
    );
    const fecha28 = Cartao(
      id: 'c',
      nome: 'C',
      fechamentoDia: 28,
      vencimentoDia: 5,
    );

    test('depois do fechamento vai para a fatura seguinte', () {
      expect(mesDaFatura(DateTime(2026, 12, 6), fecha3), janeiro);
      expect(
        mesDaFatura(DateTime(2026, 12, 2), fecha3),
        const Competencia(2026, 12),
      );
      expect(mesDaFatura(DateTime(2026, 12, 3), fecha3).mes, 12);
    });

    test('vencimento antes do fechamento paga no mês seguinte', () {
      expect(mesDaFatura(DateTime(2026, 12, 6), fecha28), janeiro);
      expect(
        mesDaFatura(DateTime(2026, 12, 29), fecha28),
        const Competencia(2027, 2),
      );
    });

    test('sem fechamento fica no mês da compra', () {
      expect(
        mesDaFatura(DateTime(2027, 1, 30), const Cartao(id: 'c', nome: 'C')),
        janeiro,
      );
    });
  });

  test('comprometido soma as parcelas restantes e o que repete', () {
    final r = comprometidoPorMes([
      item('tv', 10000, parcela: const Parcela(2, 4)),
      item('sofa', 5000, parcela: const Parcela(6, 6)),
      item('voo', 3000, parcela: const Parcela(1, 10)),
      item('luz', 900, recorrente: true),
      item('cinema', 4000),
    ], (i) => i.valor);
    expect(r, [13900, 13900, 3900, 3900, 3900, 3900]);
  });

  test('comprometido: parcela que repete conta uma vez, divisão e fim', () {
    final r = comprometidoPorMes(
      [
        item('tv', 10000, parcela: const Parcela(3, 4), recorrente: true),
        item('agua', 500, recorrente: true, divisao: {'b': 10000}),
        item('taxa', 2000, recorrente: true),
      ],
      (i) => i.divisao == null ? i.valor : 0,
      fim: (i) => i.id == 'taxa' ? const Competencia(2026, 9) : null,
    );
    expect(r, [12000, 2000, 0, 0, 0, 0]);
  });

  test('mensais em aberto: só o que repete sem parcela, maior primeiro', () {
    final r = mensaisEmAberto([
      item('luz', 900, recorrente: true),
      item('aluguel', 150000, recorrente: true),
      item('tv', 10000, parcela: const Parcela(2, 4), recorrente: true),
      item('agua', 500, recorrente: true, divisao: {'b': 10000}),
      item('cinema', 4000),
    ], (i) => i.divisao == null ? i.valor : 0);
    expect(
      [for (final m in r) (m.item.id, m.porMes)],
      [('aluguel', 150000), ('luz', 900)],
    );
  });

  test('parcelas em aberto: as que acabam antes primeiro, sem a última', () {
    final r = parcelasEmAberto([
      item('voo', 3000, parcela: const Parcela(1, 10)),
      item('tv', 10000, parcela: const Parcela(2, 4)),
      item('sofa', 5000, parcela: const Parcela(6, 6)),
      item('luz', 900, recorrente: true),
      item('mesa', 8000, parcela: const Parcela(3, 4), divisao: {'b': 10000}),
    ], (i) => i.divisao == null ? i.valor : 0);
    expect([for (final p in r) p.item.id], ['tv', 'voo']);
    expect(r.first.porMes, 10000);
    expect(r.first.faltam, 2);
    expect(r.first.ultima, const Competencia(2026, 9));
    expect(r.last.faltam, 9);
    expect(r.last.ultima, const Competencia(2027, 4));
  });

  test('parcelas em aberto: o que falta e o empate pela descrição', () {
    final r = parcelasEmAberto([
      item('b', 2500, parcela: const Parcela(1, 3)),
      item('a', 1000, parcela: const Parcela(4, 6)),
    ], (i) => i.valor);
    expect([for (final p in r) p.item.id], ['a', 'b']);
    expect(r.first.restante, 2000);
    expect(r.last.restante, 5000);
    expect(totalEmAberto(r), 7000);
  });

  test('uso do limite: fatura sobre o limite, sem limite é 0', () {
    expect(usoDoLimite(125000, 500000), .25);
    expect(usoDoLimite(600000, 500000), 1.2);
    expect(usoDoLimite(1000, null), 0);
    expect(usoDoLimite(1000, 0), 0);
  });

  test('limite livre: o que sobra, e 0 quando a fatura passa', () {
    expect(limiteLivre(125000, 500000), 375000);
    expect(limiteLivre(600000, 500000), 0);
  });
}
