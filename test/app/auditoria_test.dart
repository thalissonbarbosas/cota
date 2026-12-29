import 'package:cota/app/estado.dart';
import 'package:cota/app/formato.dart';
import 'package:cota/app/seguranca/cadeado.dart';
import 'package:cota/data/backup.dart';
import 'package:cota/data/banco.dart';
import 'package:cota/data/conversao_importacao.dart';
import 'package:cota/data/importador.dart';
import 'package:cota/domain/calculos.dart';
import 'package:cota/domain/dinheiro.dart';
import 'package:cota/domain/modelos.dart';
import 'package:cota/domain/planos.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../data/planilha_falsa.dart';
import 'apoio.dart';

/// Linha de células a partir de [primeira]; null pula a coluna.
Map<String, Object> linha(int l, String primeira, List<Object?> valores) => {
  for (final (i, v) in valores.indexed)
    if (v != null) '${String.fromCharCode(primeira.codeUnitAt(0) + i)}$l': v,
};

Future<AppEstado> estadoEm(DateTime quando) async {
  sqfliteFfiInit();
  final db = await abrirBanco(
    inMemoryDatabasePath,
    fabrica: databaseFactoryFfiNoIsolate,
  );
  final x = AppEstado(
    db,
    agora: () => quando,
    arquivos: ArquivosFalsos(),
    atualizador: AtualizadorFalso(),
    cadeado: Cadeado(cofre: CofreFalso(), biometria: BiometriaFalsa()),
  );
  await x.iniciar();
  return x;
}

void main() {
  late AppEstado e;
  const azul = Cartao(id: 'c1', nome: 'Azul', titularId: 'a');
  const casa = Cartao(id: 'c2', nome: 'Casa', titularId: idCasa);
  final fev = jan.proxima();
  final mar = fev.proxima();
  final abr = mar.proxima();

  setUp(() async {
    e = await novoEstado();
    ocultarValores = false;
  });
  tearDown(() => ocultarValores = false);

  Future<void> criar(Competencia c) async {
    await e.irPara(c);
    await e.criarMes();
  }

  Item com(Item i, {String? descricao, Competencia? mes, String? serie}) =>
      i.copyWith(descricao: descricao, competencia: mes, serie: serie);

  // ---------------------------------------------------------------- meses

  test(
    'navegação: virada de ano, saltos, começo do app e meses pulados',
    () async {
      const dez = Competencia(2026, 12);
      expect(dez.proxima(), jan);
      expect(jan.anterior(), dez);
      expect(jan.somar(-13), const Competencia(2025, 12));
      expect(jan.somar(23), const Competencia(2028, 12));
      expect(jan.somar(24), const Competencia(2029, 1));
      expect(const Competencia(2027, 3).chave, '2027-03');
      expect(Competencia.daChave('2028-12'), const Competencia(2028, 12));
      expect(dez.compareTo(jan), lessThan(0));

      expect((await estadoEm(DateTime(2026, 6, 10))).mes, jan);
      expect(
        (await estadoEm(DateTime(2027, 5, 31))).mes,
        const Competencia(2027, 5),
      );
      expect(
        (await estadoEm(DateTime(2027, 12, 31, 23, 59))).mes,
        const Competencia(2027, 12),
      );

      await e.irPara(mar);
      expect(e.mesCriado, isFalse);
      expect(e.mesAnteriorCriado, isFalse);
      expect(e.temMeses, isTrue);
      await e.irPara(fev);
      expect(e.mesAnteriorCriado, isTrue);
      expect(e.mesCriado, isFalse);
      await e.criarMes();
      expect(e.mesCriado, isTrue);
      await e.irPara(mar);
      expect(e.mesAnteriorCriado, isTrue);
      await e.irPara(jan);
      expect(e.temMeses, isFalse);
      expect(e.mesAnteriorCriado, isFalse);
      expect(e.primeiro, jan);
    },
  );

  // ------------------------------------------------------------- parcelas

  test(
    'parcela: última não segue; virada de ano; 12/12 em dezembro acaba',
    () async {
      final dez27 = const Competencia(2027, 12);
      await e.itensRepo.salvarTodos([
        item('ult', 5000, parcela: const Parcela(5, 5)),
        com(item('meio', 7000, parcela: const Parcela(11, 12)), mes: dez27),
      ]);
      await criar(fev);
      expect(e.itens, isEmpty);
      final jan28 = dez27.proxima();
      await criar(jan28);
      expect(jan28, const Competencia(2028, 1));
      final m = e.itens.single;
      expect(m.parcela, const Parcela(12, 12));
      expect(m.valor, 7000);
      expect(m.serie, 'meio');
      await criar(jan28.proxima());
      expect(e.itens, isEmpty);
    },
  );

  test('mesma série repetida no mês: só a mais avançada segue', () async {
    await e.itensRepo.salvarTodos([
      com(item('p3', 100, parcela: const Parcela(3, 5)), serie: 's'),
      com(item('p4', 100, parcela: const Parcela(4, 5)), serie: 's'),
    ]);
    await criar(fev);
    expect(e.itens.single.parcela, const Parcela(5, 5));
  });

  test(
    '"só esta parcela": a próxima nasce, não ressuscita, e "esta e as próximas" desfaz',
    () async {
      await e.salvarItem(item('p', 10000, parcela: const Parcela(3, 5)));
      await e.excluirItem(e.itens.single);
      expect(e.itens, isEmpty);
      expect(
        (await e.itensRepo.doMes(jan, comExcluidos: true)).single.excluido,
        isTrue,
      );
      await criar(fev);
      expect(e.itens.single.parcela, const Parcela(4, 5));
      await e.excluirItem(e.itens.single);
      await e.criarMes();
      expect(e.itens, isEmpty);
      expect(await e.itensRepo.doMes(fev, comExcluidos: true), hasLength(1));
      await criar(mar);
      expect(e.itens.single.parcela, const Parcela(5, 5));

      // série nova: tirar "esta e as próximas" no meio
      await e.irPara(jan);
      await e.salvarItem(item('q', 500, parcela: const Parcela(1, 6)));
      await criar(fev);
      await criar(mar);
      await e.irPara(fev);
      final q = e.itens.singleWhere((i) => i.descricao == 'Item q');
      final volta = await e.excluirItem(q, eProximas: true);
      expect(volta, hasLength(2));
      await e.irPara(mar);
      expect(e.itens.where((i) => i.descricao == 'Item q'), isEmpty);
      await e.irPara(jan);
      expect(e.itens.any((i) => i.descricao == 'Item q'), isTrue);
      await e.restaurarItens(volta);
      await e.irPara(mar);
      expect(
        e.itens.singleWhere((i) => i.descricao == 'Item q').parcela,
        const Parcela(3, 6),
      );
    },
  );

  test(
    'mover parcela para o mês seguinte: cópia avulsa e a série continua',
    () async {
      await e.salvarItem(
        item('p', 100, parcela: const Parcela(3, 5), pago: true),
      );
      await e.moverParaProximoMes(e.itens.single);
      expect(e.itens, isEmpty);
      await e.irPara(fev);
      final copia = e.itens.single;
      expect(copia.descricao, 'Item p (3/5)');
      expect(copia.parcela, isNull);
      expect(copia.recorrente, isFalse);
      expect(copia.pago, isTrue);
      await e.criarMes();
      expect(e.itens, hasLength(2));
      final serie = e.itens.singleWhere((i) => i.parcela != null);
      expect(serie.parcela, const Parcela(4, 5));
      expect(serie.pago, isFalse);
      expect(serie.serie, 'p');
    },
  );

  test(
    'recorrente: copia tudo menos o pago, mantém a série e leva o novo valor',
    () async {
      await e.itensRepo.salvarTodos([
        item(
          'net',
          8000,
          recorrente: true,
          pago: true,
          categoria: 'Casa',
          meta: 12000,
          divisao: {'a': 5000, 'b': 5000},
        ).copyWith(observacao: 'fibra'),
        item('gas', 3000, pago: true),
      ]);
      await e.recarregar();
      await criar(fev);
      final n = e.itens.single;
      expect(n.id, isNot('net'));
      expect(n.valor, 8000);
      expect(n.pago, isFalse);
      expect(n.recorrente, isTrue);
      expect(n.serie, 'net');
      expect(n.categoria, 'Casa');
      expect(n.meta, 12000);
      expect(n.divisao, {'a': 5000, 'b': 5000});
      expect(n.observacao, 'fibra');
      expect(n.competencia, fev);
      await e.alternarPago(n);
      await e.salvarItem(e.itens.single.copyWith(valor: 9000));
      await criar(mar);
      final m = e.itens.single;
      expect(m.serie, 'net');
      expect(m.valor, 9000);
      expect(m.pago, isFalse);
    },
  );

  // -------------------------------------------------------------- divisão

  test(
    'divisão: centavos sobrando em 3 membros, estorno, pesos desiguais',
    () async {
      await e.salvarMembro(
        const Membro(id: 'c', nome: 'Cris', cor: 0xFFF3C96B),
      );
      Future<List<int>> partes(int valor, Map<String, int> div) async {
        final it = item('s', valor, membro: idCasa, divisao: div);
        await e.salvarItem(it);
        final r = [
          for (final m in ['a', 'b', 'c']) e.totais(e.membro(m)!).gastos,
        ];
        expect(e.totais(e.membro(idCasa)!).gastos, 0);
        await e.excluirItem(it);
        return r;
      }

      const tres = {'a': 3333, 'b': 3333, 'c': 3333};
      expect(await partes(10000, tres), [3334, 3333, 3333]);
      expect(await partes(101, tres), [34, 34, 33]);
      expect(await partes(-101, tres), [-34, -34, -33]);
      expect(await partes(1, tres), [1, 0, 0]);
      expect(await partes(2, tres), [1, 1, 0]);
      expect(await partes(100, {'a': 1, 'b': 1, 'c': 1}), [34, 33, 33]);
      expect(await partes(999, {'a': 5000, 'b': 3000, 'c': 2000}), [
        499,
        300,
        200,
      ]);
      expect(await partes(1, {'a': 7000, 'b': 3000}), [1, 0, 0]);
      expect(await partes(100, {'a': 10000, 'b': 0, 'c': 0}), [100, 0, 0]);
      expect(() => dividir(100, {'a': 0, 'b': 0}), throwsArgumentError);
      expect(() => dividir(100, {}), throwsArgumentError);
    },
  );

  // ---------------------------------------------------------------- cotas

  test(
    'cotas: "repetir" atualiza os meses seguintes até o primeiro ajustado à mão',
    () async {
      await e.salvarReceitaECotas(const Receita(receita: 1000000), const [
        Cota(destino: 'a', valor: 400000),
        Cota(destino: 'casa', valor: 100000),
      ], repetir: true);
      await criar(fev);
      await criar(mar);
      await criar(abr);
      expect(e.cotaDe('a'), 400000);
      await e.irPara(mar);
      await e.salvarReceitaECotas(const Receita(receita: 1200000), const [
        Cota(destino: 'a', valor: 450000),
      ], repetir: false);
      expect(e.cotaDe('casa'), 100000);
      await e.irPara(jan);
      await e.salvarReceitaECotas(const Receita(receita: 1000000), const [
        Cota(destino: 'a', valor: 500000),
        Cota(destino: 'casa', valor: 150000),
      ], repetir: true);
      Future<List<int>> doMes(Competencia c) async {
        await e.irPara(c);
        return [e.cotaDe('a'), e.cotaDe('casa')];
      }

      expect(await doMes(fev), [500000, 150000]);
      expect(await doMes(mar), [450000, 100000]);
      expect(await doMes(abr), [400000, 100000]);
      await criar(abr.proxima());
      expect([e.cotaDe('a'), e.cotaDe('casa')], [400000, 100000]);
    },
  );

  test(
    'cotas: sobra, "faltam" e mês novo sem repetir copia receita e impostos, sem extras nem cotas',
    () async {
      await e.salvarReceitaECotas(
        const Receita(receita: 2000000, extras: 100000, impostos: 90000),
        const [
          Cota(destino: 'a', valor: 200000),
          Cota(destino: 'b', valor: 908500),
          Cota(destino: 'casa', valor: 600000),
          Cota(destino: idInvestimento, valor: 300000),
        ],
        repetir: false,
      );
      expect(e.liquida, 2010000);
      expect(sobraDasCotas(e.liquida, e.cotas), 1500);
      expect(sobraDasCotas(1800000, e.cotas), -208500);
      expect(percentual(908500, 1800000), 50);
      await criar(fev);
      expect(e.receita.receita, 2000000);
      expect(e.receita.impostos, 90000);
      expect(e.receita.extras, 0);
      expect(e.cotas, isEmpty);
      expect(e.liquida, 1910000);
      await e.salvarReceitaECotas(const Receita(receita: 2000000), const [
        Cota(destino: 'a', valor: 1000),
      ], repetir: true);
      await criar(mar);
      expect(e.cotaDe('a'), 1000);
    },
  );

  test(
    'modo familiar x pessoal: receita, cota de investimento e saldo',
    () async {
      await e.salvarReceitaECotas(
        const Receita(receita: 1000000, impostos: 100000),
        const [
          Cota(destino: 'a', valor: 400000),
          Cota(destino: idInvestimento, valor: 150000),
          Cota(destino: 'casa', valor: 50000),
        ],
        repetir: false,
      );
      await e.salvarItem(item('inv', 100000, categoria: 'Investimento'));
      await e.salvarItem(item('g', 30000, pago: true));
      var t = e.totais(e.membro('a')!);
      expect(
        [t.receita, t.investimento, t.gastos, t.pago, t.saldo],
        [400000, 100000, 30000, 30000, 270000],
      );
      await e.mudarModo(false);
      t = e.totais(e.aba);
      expect(
        [t.receita, t.investimento, t.gastos, t.pago, t.saldo, t.aPagar],
        [900000, 250000, 30000, 30000, 620000, 0],
      );
      await e.mudarModo(true);
      expect(e.totais(e.membro('a')!).saldo, 270000);
    },
  );

  // -------------------------------------------------------------- faturas

  test(
    'fatura: itens contam no próprio membro, o resto no titular ou na Casa',
    () async {
      await e.salvarCartao(azul);
      await e.salvarCartao(casa);
      await e.salvarCartao(const Cartao(id: 'c3', nome: 'Solta'));
      await e.salvarItem(item('i1', 200000, cartao: 'c1'));
      await e.salvarItem(item('i2', 100000, cartao: 'c1'));
      await e.salvarItem(item('i3', 50000, cartao: 'c3'));
      await e.salvarFatura(azul, total: 600000);
      await e.salvarFatura(casa, total: 100000);
      final f1 = e.faturaDe('c1')!;
      expect(
        [f1.donoId, f1.valor, f1.noMes, f1.itens.length],
        ['a', 600000, true, 2],
      );
      final f3 = e.faturaDe('c3')!;
      expect(
        [f3.donoId, f3.valor, f3.noMes, f3.total],
        [idCasa, 50000, false, null],
      );
      final f2 = e.faturaDe('c2')!;
      expect([f2.donoId, f2.valor, f2.itens.length], [idCasa, 100000, 0]);
      expect(e.totais(e.membro('a')!).gastos, 650000);
      expect(e.totais(e.membro('b')!).gastos, 0);
      expect(e.totais(e.membro(idCasa)!).gastos, 100000);
      await e.salvarItem(item('solto', 10000));
      expect(e.totais(e.membro('a')!).gastos, 660000);
    },
  );

  test(
    'fatura paga: propaga aos itens, mantém o total e só mexe nos itens do cartão',
    () async {
      await e.salvarCartao(azul);
      await e.salvarItem(item('i1', 200000, cartao: 'c1'));
      await e.salvarItem(item('i2', 100000, cartao: 'c1'));
      await e.salvarItem(item('solto', 5000, pago: true));
      await e.salvarItem(item('aberto', 7000));
      Item doMes(String i) => e.itens.firstWhere((x) => x.id == i);

      // sem fatura lançada: pagar cria a fatura sem total
      await e.alternarFaturaPaga(e.faturaDe('c1')!);
      var f = e.faturaDe('c1')!;
      expect([f.paga, f.noMes, f.total, f.valor], [true, true, null, 300000]);
      expect(doMes('i1').pago && doMes('i2').pago, isTrue);
      expect(doMes('aberto').pago, isFalse);
      expect(doMes('solto').pago, isTrue);
      await e.alternarPago(doMes('i1'));
      expect(doMes('i1').pago, isTrue);

      await e.salvarFatura(azul, total: 700000);
      f = e.faturaDe('c1')!;
      expect([f.paga, f.valor], [true, 700000]);
      var t = e.totais(e.membro('a')!);
      expect([t.gastos, t.pago, t.aPagar], [712000, 705000, 7000]);

      await e.alternarFaturaPaga(f);
      f = e.faturaDe('c1')!;
      expect([f.paga, f.total], [false, 700000]);
      expect(doMes('i1').pago || doMes('i2').pago, isFalse);
      expect(doMes('solto').pago, isTrue);

      await e.tirarFatura(azul);
      f = e.faturaDe('c1')!;
      expect([f.noMes, f.paga, f.total, f.valor], [false, false, null, 300000]);
    },
  );

  test(
    'remover cartão: itens ficam soltos com o nome, pagos, e a fatura some',
    () async {
      await e.salvarCartao(azul);
      await e.salvarItem(item('i1', 200000, cartao: 'c1'));
      await e.salvarItem(item('i2', 100000, cartao: 'c1'));
      await e.salvarFatura(azul, total: 600000, paga: true);
      await e.excluirCartao(azul);
      expect(e.cartao('c1'), isNull);
      expect(e.faturas, isEmpty);
      expect(await e.db.query('faturas'), isEmpty);
      expect(
        e.itens.map((i) => (i.cartaoId, i.formaPagamento, i.pago)),
        everyElement((null, 'Azul', true)),
      );
      final t = e.totais(e.membro('a')!);
      expect([t.gastos, t.pago], [300000, 300000]);
    },
  );

  test('remover membro: só sem uso, e leva cota e aporte junto', () async {
    await e.salvarMembro(const Membro(id: 'c', nome: 'Cris', cor: 0xFFF3C96B));
    await e.salvarReceitaECotas(const Receita(receita: 10000), const [
      Cota(destino: 'c', valor: 1000),
    ], repetir: false);
    await e.salvarCartao(const Cartao(id: 'cc', nome: 'Roxo', titularId: 'c'));
    await e.salvarMeta(
      const Meta(
        id: 'm',
        nome: 'Viagem',
        alvo: 1000,
        atual: 0,
        aporte: 10000,
        membroId: 'c',
      ),
    );
    expect(await e.removerMembro(e.membro('c')!), isFalse);
    await e.excluirCartao(e.cartao('cc')!);
    expect(await e.removerMembro(e.membro('c')!), isFalse);
    await e.excluirMeta(e.metas.single);
    expect(await e.removerMembro(e.membro('c')!), isTrue);
    expect(e.membro('c'), isNull);
    expect(e.cotaDe('c'), 0);
    expect(await e.cadastros.config('aporte:c'), isNull);
  });

  test(
    'histórico de 6 meses inclui fatura; modo pessoal junta os cartões na pessoa',
    () async {
      await e.salvarCartao(azul);
      await e.salvarCartao(const Cartao(id: 'c4', nome: 'Bia', titularId: 'b'));
      await e.salvarItem(item('r', 100000, recorrente: true));
      await e.salvarItem(item('x', 5, cartao: 'c1'));
      await e.salvarFatura(azul, total: 200000);
      expect(e.historico['a'], [0, 0, 0, 0, 0, 300000]);
      expect(e.historico['b'], [0, 0, 0, 0, 0, 0]);
      await criar(fev);
      expect(e.historico['a'], [0, 0, 0, 0, 300000, 100000]);
      expect(e.historico['a'], hasLength(6));

      await e.irPara(jan);
      await e.salvarFatura(e.cartao('c4')!, total: 700000);
      expect(e.faturaDe('c4')!.donoId, 'b');
      expect(e.totais(e.membro('b')!).gastos, 700000);
      await e.mudarModo(false);
      expect(e.faturaDe('c4')!.donoId, 'a');
      expect(e.totais(e.aba).gastos, 100000 + 200000 + 700000);
      expect(e.totais(e.membro('b')!).gastos, 0);
      await e.mudarModo(true);
      expect(e.totais(e.membro('a')!).gastos, 300000);
    },
  );

  // ---------------------------------------------------------------- metas

  test('metas: previsão, já atingida e aporte zero', () {
    Meta m(int alvo, {int atual = 0}) =>
        Meta(id: 'm', nome: 'M', alvo: alvo, atual: atual, aporte: 0);
    expect(mesesParaMeta(m(420000), 40000), 11);
    expect(
      mesPrevistoDaMeta(m(420000), 40000, jan),
      const Competencia(2027, 11),
    );
    expect(mesesParaMeta(m(400000), 40000), 10);
    expect(
      mesPrevistoDaMeta(m(1300000), 100000, jan),
      const Competencia(2028, 1),
    );
    expect(mesesParaMeta(m(100000, atual: 30001), 10000), 7);
    expect(mesPrevistoDaMeta(m(100001, atual: 100000), 1000, jan), jan);
    expect(mesesParaMeta(m(420000, atual: 420000), 0), 0);
    expect(mesesParaMeta(m(420000), 0), isNull);
    expect(mesesParaMeta(m(420000), -5), isNull);
  });

  test('aporte do mês: confirmar soma, negar não soma e não volta', () async {
    await e.salvarMeta(
      const Meta(
        id: 'm',
        nome: 'Viagem',
        alvo: 120000,
        atual: 0,
        aporte: 10000,
        membroId: 'a',
      ),
    );
    final pendente = e.aportesDa(e.metas.single).single;
    expect([eAporteDoMes(pendente), pendente.valor], [true, 10000]);
    expect(e.temAporteAConfirmar, isTrue);
    await e.responderAportes(e.metas.single, somar: [pendente]);
    expect(e.metas.single.atual, 10000);
    expect(e.aportesDa(e.metas.single), isEmpty);
    expect(e.temAporteAConfirmar, isFalse);
    // Responder de novo o mesmo mês não soma outra vez.
    await e.responderAportes(e.metas.single, somar: [pendente]);
    expect(e.metas.single.atual, 10000);

    await e.salvarMeta(
      const Meta(
        id: 'n',
        nome: 'Carro',
        alvo: 50000,
        atual: 0,
        aporte: 5000,
        membroId: 'a',
      ),
    );
    final carro = e.metas.firstWhere((x) => x.id == 'n');
    await e.responderAportes(carro, ignorar: e.aportesDa(carro));
    expect(e.metas.firstWhere((x) => x.id == 'n').atual, 0);
    expect(e.aportesDa(e.metas.firstWhere((x) => x.id == 'n')), isEmpty);
    expect(e.inicioDaPrevisao(carro), e.mesDeHoje.proxima());
  });

  test(
    'em dezembro, antes da folha começar, o aporte a confirmar é o de dezembro',
    () async {
      final d = await novoEstado(agora: () => DateTime(2026, 12, 13));
      await d.salvarMeta(
        const Meta(
          id: 'm',
          nome: 'Viagem',
          alvo: 120000,
          atual: 0,
          aporte: 10000,
        ),
      );
      final meta = d.metas.single;
      expect(d.aportesDa(meta).single.competencia, const Competencia(2026, 12));
      expect(d.inicioDaPrevisao(meta), const Competencia(2026, 12));
      await d.responderAportes(meta, somar: d.aportesDa(meta));
      expect(d.inicioDaPrevisao(d.metas.single), const Competencia(2027, 1));
      expect(d.aportesDa(d.metas.single), isEmpty);
    },
  );

  test('mover meta muda a ordem e editar não tira do lugar', () async {
    for (final (id, nome) in [
      ('a1', 'Zebra'),
      ('b2', 'Avião'),
      ('c3', 'Moto'),
    ]) {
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
    List<String> ordem() => [for (final m in e.metas) m.id];
    expect(ordem(), ['a1', 'b2', 'c3']);
    await e.moverMeta(e.metas[2], e.metas[0]);
    expect(ordem(), ['c3', 'a1', 'b2']);
    await e.moverMeta(e.metas[0], e.metas[2]);
    expect(ordem(), ['a1', 'b2', 'c3']);
    await e.salvarMeta(e.metas[1].comAtual(500));
    expect(ordem(), ['a1', 'b2', 'c3']);
  });

  test('negar o aporte mantém o aporte atual no mês seguinte', () async {
    final hoje = e.mesInicial;
    await e.salvarMeta(
      Meta(
        id: 'v',
        nome: 'Viagem',
        alvo: 120000,
        atual: 0,
        aporte: 5000,
        membroId: 'a',
        prazo: hoje.somar(11),
      ),
    );
    expect(e.aporteDaMeta(e.metas.single), 5000);
    await e.responderAportes(
      e.metas.single,
      ignorar: e.aportesDa(e.metas.single),
    );
    expect(e.aporteDaMeta(e.metas.single), 5000);
  });

  LinhaPlano juntar(String id, String plano, String? meta, {int valor = 0}) =>
      LinhaPlano(
        id: id,
        planoId: plano,
        tipo: TipoLinha.juntar,
        nome: 'Juntar',
        membroId: 'a',
        categoria: 'Casa',
        metaId: meta,
        valor: valor,
        inicio: e.mesInicial,
      );

  test(
    'plano segue as fases da meta e o juntar avulso, o próprio valor',
    () async {
      await e.salvarMeta(
        Meta(
          id: 'c',
          nome: 'Carro',
          alvo: 1200000,
          atual: 0,
          aporte: 100000,
          membroId: 'a',
          prazo: e.mesInicial.somar(11),
        ),
      );
      await e.salvarPlano(const Plano(id: 'p', nome: 'Um'), [
        juntar('j', 'p', 'c'),
        juntar('r', 'p', null, valor: 20000),
      ]);
      Item? doMes(String linha) => e.itens
          .where((i) => i.linhaPlanoId == linha && i.competencia == e.mes)
          .firstOrNull;
      expect(doMes('j')!.valor, 100000);
      expect(doMes('r')!.valor, 20000);
      expect(doMes('r')!.metaId, isNull);
      await e.salvarMeta(
        e.meta('c')!.comFases([
          FaseAporte(inicio: e.mesInicial, meses: 4, valor: 50000),
        ]),
      );
      expect(doMes('j')!.valor, 50000);
    },
  );

  test('aporte do plano tirado com a meta em zero volta com a fase', () async {
    await e.salvarMeta(
      Meta(
        id: 'c',
        nome: 'Chaves',
        alvo: 6000000,
        atual: 0,
        aporte: 30000,
        membroId: 'a',
        prazo: e.mesInicial.somar(18),
      ),
    );
    await e.salvarPlano(const Plano(id: 'p', nome: 'Apê'), [
      juntar('j', 'p', 'c'),
    ]);
    Item? doMes() => e.itens
        .where((i) => i.linhaPlanoId == 'j' && i.competencia == e.mes)
        .firstOrNull;
    expect(doMes()!.valor, 30000);
    // Aporte zero: a meta não pede nada e o item sai do mês.
    await e.salvarMeta(e.meta('c')!.comAporte(0));
    expect(doMes(), isNull);
    // Com a fase, o item volta, com o valor dela.
    await e.salvarMeta(
      e.meta('c')!.comFases([
        FaseAporte(inicio: e.mesInicial, meses: 3, valor: 120000),
      ]),
    );
    expect(doMes()!.valor, 120000);
    expect(doMes()!.aporte, EstadoAporte.pendente);
  });

  test(
    'ao abrir, aporte do plano que o app tirou volta se a meta pede',
    () async {
      await e.salvarMeta(
        Meta(
          id: 'c',
          nome: 'Chaves',
          alvo: 6000000,
          atual: 0,
          aporte: 0,
          membroId: 'a',
          prazo: e.mesInicial.somar(18),
          fases: [FaseAporte(inicio: e.mesInicial, meses: 3, valor: 120000)],
        ),
      );
      await e.salvarPlano(const Plano(id: 'p', nome: 'Apê'), [
        juntar('j', 'p', 'c'),
      ]);
      final i = e.itens.singleWhere((i) => i.linhaPlanoId == 'j');
      // Como no banco de um beta antigo: tirado do mês, com o valor velho.
      await e.itensRepo.salvar(
        i.copyWith(
          excluido: true,
          valor: 335000,
          aporte: EstadoAporte.ignorado,
        ),
      );
      await e.recarregar();
      final volta = e.itens.singleWhere((x) => x.id == i.id);
      expect(volta.valor, 120000);
      expect(volta.aporte, EstadoAporte.pendente);
    },
  );

  test('linha com meta segue o aporte da meta, não o próprio valor', () async {
    await e.salvarMeta(
      const Meta(
        id: 'c',
        nome: 'Carro',
        alvo: 900000,
        atual: 0,
        aporte: 3000,
        membroId: 'a',
      ),
    );
    await e.salvarPlano(const Plano(id: 'p1', nome: 'Um'), [
      juntar('j1', 'p1', 'c'),
    ]);
    await e.salvarPlano(const Plano(id: 'p2', nome: 'Dois'), [
      juntar('j2', 'p2', 'c', valor: 7000),
    ]);
    expect(e.meta('c')!.aporte, 3000);
    final doPlano = e.itens.where((i) => i.metaId == 'c');
    expect(doPlano, hasLength(2));
    expect(doPlano.map((i) => i.valor), everyElement(3000));
  });

  test('ao atualizar, meta de plano sem aporte fica com o da linha', () async {
    await e.salvarMeta(
      const Meta(
        id: 'c',
        nome: 'Carro',
        alvo: 900000,
        atual: 0,
        aporte: 0,
        membroId: 'a',
      ),
    );
    await e.salvarPlano(const Plano(id: 'p', nome: 'Um'), [
      juntar('j', 'p', 'c', valor: 4000),
    ]);
    await e.cadastros.salvarMeta(e.meta('c')!.comAporte(0));
    await e.cadastros.gravarConfig('aporte-unico', '0');
    await e.recarregar();
    expect(e.meta('c')!.aporte, 4000);
    expect(e.aporteDaMeta(e.meta('c')!), 4000);
  });

  test(
    'em dezembro, o aporte de janeiro fica em janeiro e desfazer duas vezes tira uma',
    () async {
      final e = await novoEstado(agora: () => DateTime(2026, 12, 14));
      await e.salvarMeta(
        const Meta(
          id: 'v',
          nome: 'Viagem',
          alvo: 100000,
          atual: 0,
          aporte: 10000,
          membroId: 'a',
        ),
      );
      final jan = e.aportesPrevistos(e.membro('a')!).single;
      expect(jan.competencia, const Competencia(2027, 1));
      expect(e.podeResponderAporte(jan), isTrue);
      await e.responderAportes(e.meta('v')!, somar: [jan]);
      expect(
        await e.cadastros.respostasDosAportes(const Competencia(2027, 1)),
        contains('v'),
      );
      expect(await e.cadastros.respostasDosAportes(e.mesDeHoje), isEmpty);
      expect(e.meta('v')!.atual, 10000);
      final somado = e.aportesPrevistos(e.membro('a')!).single;
      await e.desfazerAporte(e.meta('v')!, somado);
      await e.desfazerAporte(e.meta('v')!, somado);
      expect(e.meta('v')!.atual, 0);
    },
  );

  test(
    'desfazer o pulo do aporte volta a previsão para o mês de hoje',
    () async {
      await e.salvarMeta(
        const Meta(
          id: 'v',
          nome: 'Viagem',
          alvo: 100000,
          atual: 0,
          aporte: 10000,
          membroId: 'a',
        ),
      );
      final m = e.meta('v')!;
      await e.pularAporte(m, e.aportesDa(m).single);
      expect(e.inicioDaPrevisao(m), e.mesDeHoje.proxima());
      final pulado = e.aportesPrevistos(e.membro('a')!).single;
      expect(pulado.aporte, EstadoAporte.ignorado);
      await e.desfazerAporte(m, pulado);
      expect(e.inicioDaPrevisao(m), e.mesDeHoje);
      expect(e.aportesDa(m), hasLength(1));
    },
  );

  test(
    'meta de um plano: o aporte é um só, sem aporte do mês à parte',
    () async {
      await e.salvarMeta(
        Meta(
          id: 'c',
          nome: 'Chaves',
          alvo: 120000,
          atual: 0,
          aporte: 5000,
          membroId: 'a',
          prazo: e.mesInicial.somar(5),
        ),
      );
      await e.salvarPlano(const Plano(id: 'p', nome: 'Apê'), [
        LinhaPlano(
          id: 'j',
          planoId: 'p',
          tipo: TipoLinha.juntar,
          nome: 'Chaves',
          membroId: 'a',
          categoria: 'Casa',
          metaId: 'c',
          inicio: e.mesInicial,
          meses: 6,
        ),
      ]);
      final m = e.meta('c')!;
      expect(e.aporteDaMeta(m), aporteDoMes(m, e.mesDeHoje));
      expect(e.aportesDa(m).where(eAporteDoMes), isEmpty);
      // Mudar o aporte na meta muda o item ainda não pago do plano.
      await e.salvarMeta(m.comAporte(8000));
      final doPlano = e.itens.where((i) => i.metaId == 'c');
      expect(doPlano, isNotEmpty);
      expect(doPlano.map((i) => i.valor), everyElement(8000));
    },
  );

  // ------------------------------------------------------------- dinheiro

  test('lerReais: formatos válidos de borda', () {
    expect(lerReais('0,05'), 5);
    expect(lerReais('007,05'), 705);
    expect(lerReais('1.234.567,89'), 123456789);
    expect(lerReais('1.234.567'), 123456700);
    expect(lerReais('R\$1.000'), 100000);
    expect(lerReais('1.5'), 150);
    expect(lerReais('10.5'), 1050);
    expect(lerReais('1.234,5'), 123450);
    expect(lerReais(' 12 , 50 '), 1250);
    expect(lerReais('R\$ -5'), -500);
    expect(lerReais('-0,00'), 0);
    expect(lerReais('0'), 0);
    expect(lerReais('99999999999,99'), 9999999999999);
    expect(lerReais('12,'), isNull);
    expect(lerReais('1e3'), isNull);
    expect(lerReais('R\$'), isNull);
  });

  test(
    'lerReais: recusa sinal duplicado, sinal nos centavos e hexadecimal',
    () {
      final aceitos = [
        for (final t in ['--5', '5,-5', '5,+5', '0x10', '0xA,50'])
          if (lerReais(t) != null) '$t -> ${lerReais(t)}',
      ];
      expect(aceitos, isEmpty);
    },
  );

  test('formatação: reais, curto, símbolo, percentual e ida e volta', () {
    expect(formatarReais(0), 'R\$ 0,00');
    expect(formatarReais(99), 'R\$ 0,99');
    expect(formatarReais(100), 'R\$ 1,00');
    expect(formatarReais(99999), 'R\$ 999,99');
    expect(formatarReais(100000), 'R\$ 1.000,00');
    expect(formatarReais(123456789), 'R\$ 1.234.567,89');
    expect(formatarReais(-5), '-R\$ 0,05');
    expect(formatarReais(-123456789), '-R\$ 1.234.567,89');
    expect(curto(12300), '123');
    expect(curto(12345), '123,45');
    expect(curto(1234500), '12.345');
    expect(curto(10), '0,10');
    expect(curto(0), '0');
    expect(curto(-3000), '-30');
    expect(curtoComSimbolo(123456), 'R\$ 1.234,56');
    expect(curtoComSimbolo(100), 'R\$ 1');
    for (final (v, s) in [
      (1250, '12,5'),
      (5000, '50'),
      (10000, '100'),
      (1000, '10'),
      (3333, '33,33'),
      (50, '0,5'),
      (5, '0,05'),
      (0, '0'),
    ]) {
      expect(curtoPercentual(v), s, reason: '$v');
    }
    for (final v in [0, 5, 99, 100, 123456, -3000, 100000, 99999999, -1]) {
      expect(lerReais(formatarReais(v)), v, reason: '$v');
    }
  });

  test('o olho: persiste, esconde curto e volta', () async {
    expect(ocultarValores, isFalse);
    await e.alternarOcultar();
    expect(ocultarValores, isTrue);
    expect(await e.cadastros.config('ocultar'), '1');
    expect(curto(12345), '••••');
    expect(curtoComSimbolo(12345), 'R\$ ••••');
    expect(curto(0), '••••');
    ocultarValores = false;
    await e.recarregar();
    expect(ocultarValores, isTrue);
    await e.alternarOcultar();
    expect(ocultarValores, isFalse);
    expect(await e.cadastros.config('ocultar'), '0');
    expect(curto(12345), '123,45');
  });

  // ---------------------------------------------------------------- busca

  test(
    'sugestões: 2+ letras, sem caixa, uma por descrição, mais novas primeiro, sem excluídas',
    () async {
      await e.itensRepo.salvarTodos([
        com(item('j1', 1), descricao: 'MERCADO LIVRE'),
        com(item('j2', 2), descricao: 'Merc extra'),
        com(item('j3', 3), descricao: 'Mercado'),
        com(item('f1', 4), descricao: 'Mercado Livre', mes: fev),
        com(item('f2', 5), descricao: 'Mercearia', mes: fev),
        com(item('f3', 6), descricao: 'Mercúrio', mes: fev),
        com(
          item('f4', 7),
          descricao: 'Mercadinho',
          mes: fev,
        ).copyWith(excluido: true),
      ]);
      List<String> nomes(List<Item> l) => [for (final i in l) i.descricao];
      expect(nomes(await e.sugestoes('m')), isEmpty);
      expect(nomes(await e.sugestoes('  m ')), isEmpty);
      expect(nomes(await e.sugestoes('merc')), [
        'Mercado Livre',
        'Mercearia',
        'Mercúrio',
        'Merc extra',
      ]);
      expect(nomes(await e.sugestoes('  MERCADO ')), [
        'Mercado Livre',
        'Mercado',
      ]);
      expect(await e.itensRepo.todos(), hasLength(6));
      expect(await e.itensRepo.todos(comExcluidos: true), hasLength(7));
    },
  );

  // --------------------------------------------------------------- backup

  test(
    'backup: ida e volta pelo app leva tombstones, divisão, fatura e a geração do mês',
    () async {
      await e.salvarCartao(azul);
      await e.salvarItem(item('p', 100, parcela: const Parcela(3, 5)));
      await e.excluirItem(e.itens.single);
      await e.salvarItem(
        item(
          'net',
          8001,
          recorrente: true,
          categoria: 'Casa',
          divisao: {'a': 5000, 'b': 5000},
        ),
      );
      await e.salvarItem(item('i1', 2000, cartao: 'c1'));
      await e.salvarFatura(azul, total: 6000, paga: true);
      await e.salvarReceitaECotas(
        const Receita(receita: 9000, impostos: 500),
        const [Cota(destino: 'a', valor: 4000)],
        repetir: true,
      );
      await e.salvarMeta(
        const Meta(id: 'm', nome: 'M', alvo: 9000, atual: 0, aporte: 777),
      );
      await e.responderAportes(
        e.metas.single,
        somar: e.aportesDa(e.metas.single),
      );
      final bytes = await criarBackup(e.db, 'Sênha-ção 123');

      final outro = await novoEstado();
      await outro.salvarItem(item('lixo', 1));
      await restaurarBackup(outro.db, bytes, 'Sênha-ção 123');
      await outro.recarregar();
      expect(outro.itens.map((i) => i.id).toSet(), {'net', 'i1'});
      expect(
        (await outro.itensRepo.doMes(jan, comExcluidos: true)),
        hasLength(3),
      );
      var a = outro.totais(outro.membro('a')!);
      expect([a.gastos, a.pago, a.receita], [4001 + 6000, 6000, 4000]);
      expect(outro.totais(outro.membro('b')!).gastos, 4000);
      expect(outro.liquida, 8500);
      expect([outro.metas.single.aporte, outro.metas.single.atual], [777, 777]);
      expect(outro.aportesDa(outro.metas.single), isEmpty);
      await outro.irPara(fev);
      await outro.criarMes();
      expect(outro.itens.map((i) => '${i.descricao}|${i.parcela}').toSet(), {
        'Item net|null',
        'Item p|4/5',
      });
      expect(outro.cotaDe('a'), 4000);
    },
  );

  test(
    'backup: senha errada, maiúscula trocada, truncado ou de versão nova não mexem nos dados',
    () async {
      await e.salvarItem(item('x', 100));
      final bytes = await criarBackup(e.db, 'senha forte');
      final outro = await novoEstado();
      await outro.salvarItem(item('y', 200));
      Matcher invalido([String? motivo]) => throwsA(
        isA<BackupInvalido>().having(
          (x) => x.motivo,
          'motivo',
          motivo ?? isNotEmpty,
        ),
      );
      await expectLater(
        restaurarBackup(outro.db, bytes, 'Senha forte'),
        invalido('Senha errada ou arquivo danificado.'),
      );
      await expectLater(
        restaurarBackup(outro.db, bytes, ''),
        invalido('Senha errada ou arquivo danificado.'),
      );
      await expectLater(
        restaurarBackup(
          outro.db,
          bytes.sublist(0, bytes.length - 1),
          'senha forte',
        ),
        invalido(),
      );
      await expectLater(
        restaurarBackup(outro.db, const [], 'senha forte'),
        invalido('Este arquivo não é um backup do Cota.'),
      );
      final nova = await criarBackup(
        e.db,
        'senha forte',
        versao: versaoDoBanco + 1,
      );
      await expectLater(
        restaurarBackup(outro.db, nova, 'senha forte'),
        invalido('Este backup é de uma versão mais nova do app.'),
      );
      await outro.recarregar();
      expect(outro.itens.map((i) => i.id), ['y']);
    },
  );

  // ------------------------------------------------------------ importador

  test(
    'importador: parcela final, parcela inválida, dono diferente, valor zero, linha 36 e sem Novembro',
    () {
      final base = {'B1': 'ANA', 'H1': 'BIA', 'N5': 'Descrição'};
      final nov = {
        ...base,
        ...linha(5, 'B', ['SEGURO', 'Casa', 50]),
        ...linha(8, 'H', ['Gym', 'Pessoal', 70]),
      };
      final dez = {
        ...base,
        ...linha(5, 'B', ['Seguro', 'Casa', 50]),
        ...linha(6, 'B', ['Viagem fim', 'Viagem', 300, null, '12/12']),
        ...linha(7, 'B', ['Curso', 'Pessoal', 100, null, '13/12']),
        ...linha(8, 'B', ['Gym', 'Pessoal', 70]),
        ...linha(9, 'B', ['Zero', 'Pessoal', 0]),
        ...linha(10, 'B', ['Ok', 'Pessoal', 19.99, null, '1/3']),
        ...linha(36, 'B', ['Tarde', 'Pessoal', 10, null, '1/2']),
      };
      final imp = importar(planilhaFalsa({'Novembro': nov, 'Dezembro': dez}));
      final por = {for (final i in imp.itens) i.descricao: i};
      expect(por.keys.toSet(), {'Seguro', 'Ok'});
      expect(por['Seguro']!.valor, 5000);
      expect(por['Seguro']!.parcela, isNull);
      expect(por['Ok']!.valor, 1999);
      expect(por['Ok']!.parcela, const Parcela(2, 3));
      expect(imp.blocos, ['ANA', 'BIA']);
      expect([imp.recorrentes, imp.parcelas], [1, 1]);
      expect(imp.metas, isEmpty);
      expect(imp.aportes, isEmpty);

      final semNov = importar(
        planilhaFalsa({
          'Dezembro': mesNovo(
            parcelaNotebook: '10/12',
            parcelaHotel: '5/5',
            comAvulso: true,
          ),
        }),
      );
      expect(semNov.itens.map((i) => i.descricao).toSet(), {
        'Celular',
        'Notebook',
      });
    },
  );

  test(
    'conversão: blocos ligados pela ordem, dono ausente pulado e parte da pessoa no pessoal',
    () {
      Map<String, Object> mes(String a, String b) => {
        'B1': a,
        'H1': b,
        'N5': 'Descrição',
        ...linha(5, 'B', ['Seguro', 'Casa', 50]),
        ...linha(5, 'H', ['Plano', 'Casa', 80]),
        ...linha(6, 'N', ['Hotel', null, 'Viagem', '/', 1.01]),
      };
      var n = 0;
      DadosImportados converter(
        Map<String, Object> planilha,
        List<Membro> pessoas, {
        bool familiar = true,
      }) => converterImportacao(
        importar(planilhaFalsa({'Novembro': planilha, 'Dezembro': planilha})),
        pessoas: pessoas,
        familiar: familiar,
        mes: jan,
        novoId: () => 'id${n++}',
      );
      const ana = Membro(id: 'a', nome: 'Ana', cor: 1);
      const bia = Membro(id: 'b', nome: 'Bia', cor: 2);

      final porOrdem = converter(mes('CARLA', 'DUDA'), [ana, bia]);
      Item um(DadosImportados d, String nome) =>
          d.itens.singleWhere((i) => i.descricao == nome);
      expect(um(porOrdem, 'Seguro').membroId, 'a');
      expect(um(porOrdem, 'Plano').membroId, 'b');
      expect(um(porOrdem, 'Hotel').membroId, idCasa);
      expect(um(porOrdem, 'Hotel').valor, 101);
      expect(um(porOrdem, 'Hotel').divisao, {'a': 5000, 'b': 5000});

      final sozinha = converter(mes('CARLA', 'DUDA'), [ana]);
      expect(sozinha.itens.map((i) => i.descricao).toSet(), {
        'Seguro',
        'Hotel',
      });
      expect(um(sozinha, 'Hotel').divisao, isNull);

      final pessoal = converter(mes('ANA', 'BIA'), [bia], familiar: false);
      expect(pessoal.itens.map((i) => i.descricao).toSet(), {'Plano', 'Hotel'});
      expect(um(pessoal, 'Hotel').membroId, 'b');
      // 1,01 em 50/50: o centavo sobra para o primeiro (Ana); a Bia fica com 0,50
      expect(um(pessoal, 'Hotel').valor, 50);
    },
  );
}
