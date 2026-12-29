import 'package:cota/app/estado.dart';
import 'package:cota/data/backup.dart';
import 'package:cota/domain/modelos.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'apoio.dart';

/// Cenários de ponta a ponta sobre o estado, sem tela.
void main() {
  late AppEstado e;
  const azul = Cartao(id: 'c1', nome: 'Azul', titularId: 'a');
  const casa = Cartao(id: 'c2', nome: 'Casa', titularId: idCasa);
  final fev = jan.proxima();

  setUp(() async {
    e = await novoEstado();
    await e.salvarCartao(azul);
    await e.salvarCartao(casa);
  });

  Item doMes(String descricao) =>
      e.itens.firstWhere((i) => i.descricao == descricao);

  test(
    'mês seguinte leva recorrentes e parcelas do cartão, sem o total',
    () async {
      await e.itensRepo.salvarTodos([
        item('net', 9000, recorrente: true, cartao: 'c1'),
        item('note', 50000, parcela: const Parcela(2, 10), cartao: 'c1'),
        item('show', 30000, cartao: 'c1'),
      ]);
      await e.recarregar();
      await e.salvarFatura(azul, total: 200000);
      await e.alternarFaturaPaga(
        e.faturas.firstWhere((f) => f.cartao.id == 'c1'),
      );
      await e.irPara(fev);
      await e.criarMes();
      final f = e.faturas.single;
      expect(f.cartao.id, 'c1');
      expect(f.noMes, isFalse);
      expect(f.total, isNull);
      expect(f.paga, isFalse);
      expect(f.valor, 9000 + 50000);
      expect(doMes('Item note').parcela, const Parcela(3, 10));
      expect(e.itens.every((i) => !i.pago), isTrue);
    },
  );

  test('dividido no cartão da Casa conta a parte de cada membro', () async {
    await e.salvarItem(
      item(
        'mercado',
        40000,
        membro: idCasa,
        cartao: 'c2',
        divisao: {'a': 5000, 'b': 5000},
      ),
    );
    expect(e.totais(e.membro(idCasa)!).gastos, 0);
    expect(e.totais(e.membro('a')!).gastos, 20000);
    expect(e.totais(e.membro('b')!).gastos, 20000);
  });

  test('item novo num cartão já pago nasce pago', () async {
    await e.salvarFatura(azul, total: 1000, paga: true);
    await e.salvarItem(item('x', 300, cartao: 'c1'));
    expect(doMes('Item x').pago, isTrue);
  });

  test('tirar a fatura do mês desfaz o pago dos itens', () async {
    await e.salvarItem(item('x', 300, cartao: 'c1'));
    await e.salvarFatura(azul, total: 1000, paga: true);
    await e.tirarFatura(azul);
    expect(e.faturas.single.paga, isFalse);
    expect(doMes('Item x').pago, isFalse);
  });

  test('mover item de cartão para o mês seguinte mantém o cartão', () async {
    await e.salvarItem(item('x', 300, cartao: 'c1'));
    await e.moverParaProximoMes(doMes('Item x'));
    await e.irPara(fev);
    expect(doMes('Item x').cartaoId, 'c1');
    expect(e.faturas.single.valor, 300);
  });

  test('excluir e desfazer item de cartão volta a somar na fatura', () async {
    await e.salvarItem(item('x', 300, cartao: 'c1'));
    await e.salvarItem(item('y', 200, cartao: 'c1'));
    final volta = await e.excluirItem(doMes('Item x'));
    expect(e.faturas.single.valor, 200);
    await e.restaurarItens(volta);
    expect(e.faturas.single.valor, 500);
  });

  test('duplicar item de cartão continua no cartão', () async {
    await e.salvarItem(item('x', 300, cartao: 'c1'));
    await e.duplicar(doMes('Item x'));
    expect(e.itens.where((i) => i.cartaoId == 'c1'), hasLength(2));
    expect(e.faturas.single.valor, 600);
  });

  test('criar o mês duas vezes não duplica itens de cartão', () async {
    await e.salvarItem(item('net', 9000, recorrente: true, cartao: 'c1'));
    await e.irPara(fev);
    await e.criarMes();
    await e.criarMes();
    expect(e.itens, hasLength(1));
  });

  test('modo pessoal: os itens de cartão contam na pessoa', () async {
    await e.salvarItem(item('x', 300, cartao: 'c2'));
    await e.mudarModo(false);
    expect(e.faturas.single.donoId, 'a');
    expect(e.totais(e.aba).gastos, 300);
  });

  test('a busca acha itens de cartão', () async {
    await e.salvarItem(item('show', 300, cartao: 'c1'));
    final todos = await e.itensRepo.todos();
    expect(todos.any((i) => i.descricao == 'Item show'), isTrue);
  });

  test('renomear categoria mantém a cor', () async {
    await e.criarCategoria('Pets', cor: 0xFFA99CF5);
    await e.renomearCategoria('Pets', 'Bichos');
    expect(e.corDaCategoria('Bichos'), const Color(0xFFA99CF5));
  });

  test('cores padrão não mudam ao criar outro cartão', () async {
    final antes = e.corDoCartao(azul);
    await e.salvarCartao(const Cartao(id: 'a0', nome: 'Antes', titularId: 'a'));
    expect(e.corDoCartao(azul), antes);
  });

  test('backup leva cores e faturas pagas', () async {
    await e.salvarCartao(const Cartao(id: 'c3', nome: 'Roxo', cor: 0xFFA99CF5));
    await e.salvarFatura(azul, total: 900, paga: true);
    await e.criarCategoria('Pets', cor: 0xFF7FB4F7);
    final bytes = await criarBackup(e.db, 'senha forte');
    final outro = await novoEstado();
    await restaurarBackup(outro.db, bytes, 'senha forte');
    await outro.recarregar();
    expect(outro.cartao('c3')!.cor, 0xFFA99CF5);
    expect(outro.faturas.firstWhere((f) => f.cartao.id == 'c1').paga, isTrue);
    expect(outro.corDaCategoria('Pets'), const Color(0xFF7FB4F7));
  });

  test('não remove membro que é titular de cartão', () async {
    expect(await e.removerMembro(e.membro('a')!), isFalse);
  });

  test('valores negativos (estorno) no cartão reduzem a fatura', () async {
    await e.salvarItem(item('x', 1000, cartao: 'c1'));
    await e.salvarItem(item('estorno', -300, cartao: 'c1'));
    expect(e.faturas.single.valor, 700);
  });

  test('saldo do membro com fatura paga e itens soltos', () async {
    await e.salvarReceitaECotas(const Receita(receita: 10000), const [
      Cota(destino: 'a', valor: 5000),
    ], repetir: false);
    await e.salvarItem(item('solto', 1000, pago: true));
    await e.salvarItem(item('x', 2000, cartao: 'c1'));
    await e.salvarFatura(azul, total: 2500, paga: true);
    final t = e.totais(e.membro('a')!);
    expect(t.gastos, 3500);
    expect(t.pago, 3500);
    expect(t.saldo, 1500);
  });

  test(
    'cartão usado por dois: cada aba vê só o seu, o titular fica com o resto',
    () async {
      const nomad = Cartao(id: 'n', nome: 'Nomad', titularId: 'a');
      await e.salvarCartao(nomad);
      await e.salvarItem(item('meu', 3000, cartao: 'n'));
      await e.salvarItem(item('da casa', 5000, membro: idCasa, cartao: 'n'));
      await e.salvarFatura(nomad, total: 10000);
      final daAna = e.faturasDa(e.membro('a')!).single;
      final daCasa = e.faturasDa(e.membro(idCasa)!).single;
      expect(daAna.itens.map((i) => i.id), ['meu']);
      expect(daAna.valor, 3000 + 2000);
      expect(daCasa.itens.map((i) => i.id), ['da casa']);
      expect(daCasa.valor, 5000);
      expect(e.faturasDa(e.membro('b')!), isEmpty);
      expect(e.faturaDe('n')!.valor, 10000);
      await e.alternarFaturaPaga(e.faturaDe('n')!);
      expect(
        e.itens.where((i) => i.cartaoId == 'n').every((i) => i.pago),
        isTrue,
      );
      expect(e.totais(e.membro('a')!).pago, 5000);
      expect(e.totais(e.membro(idCasa)!).pago, 5000);
    },
  );

  test(
    'mudar o aporte da meta muda o aporte a confirmar e o previsto',
    () async {
      const viagem = Meta(
        id: 'v',
        nome: 'Viagem',
        alvo: 1200000,
        atual: 0,
        aporte: 50000,
        membroId: 'a',
        prazo: Competencia(2027, 12),
      );
      await e.salvarMeta(viagem);
      await e.salvarMeta(
        const Meta(
          id: 'v',
          nome: 'Viagem',
          alvo: 1200000,
          atual: 0,
          aporte: 30000,
          membroId: 'a',
          prazo: Competencia(2027, 12),
        ),
      );
      final ana = e.membros.firstWhere((m) => m.id == 'a');
      expect(e.aportesDa(e.meta('v')!).map((i) => i.valor), [30000]);
      expect(e.aportesPrevistos(ana).map((i) => i.valor), [30000]);
      expect(e.recomendadoDaMeta(e.meta('v')!), 109091);
    },
  );

  test('meta pausada ou com aporte zero não pede aporte', () async {
    const reserva = Meta(
      id: 'r',
      nome: 'Reserva',
      alvo: 300000,
      atual: 0,
      aporte: 20000,
      membroId: 'a',
    );
    await e.salvarMeta(reserva);
    final ana = e.membros.firstWhere((m) => m.id == 'a');
    await e.pausarMeta(e.meta('r')!, true);
    expect(e.meta('r')!.pausada, isTrue);
    expect(e.aportesDa(e.meta('r')!), isEmpty);
    expect(e.aportesPrevistos(ana), isEmpty);
    await e.pausarMeta(e.meta('r')!, false);
    expect(e.aportesPrevistos(ana).map((i) => i.valor), [20000]);
    await e.salvarMeta(reserva.comAporte(0));
    expect(e.aportesDa(e.meta('r')!), isEmpty);
    expect(e.aportesPrevistos(ana), isEmpty);
  });
}
