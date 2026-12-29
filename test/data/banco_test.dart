import 'dart:io';

import 'package:cota/data/banco.dart';
import 'package:cota/data/itens_repositorio.dart';
import 'package:cota/data/planos_repositorio.dart';
import 'package:cota/domain/calculos.dart';
import 'package:cota/domain/modelos.dart';
import 'package:cota/domain/planos.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  late Database db;
  late ItensRepositorio repo;

  setUp(() async {
    db = await abrirBanco(inMemoryDatabasePath, fabrica: databaseFactoryFfi);
    await db.insert('membros', {
      'id': 'a',
      'nome': 'Ana',
      'cor': 0xFF2457C5,
      'tipo': 'pessoa',
    });
    await db.insert('membros', {
      'id': 'b',
      'nome': 'Bia',
      'cor': 0xFFE2753F,
      'tipo': 'pessoa',
    });
    await db.insert('cartoes', {'id': 'azul', 'nome': 'Cartão Azul'});
    repo = ItensRepositorio(db);
  });

  tearDown(() => db.close());

  test('o banco novo já vem com as categorias da planilha', () async {
    final linhas = await db.query('categorias', orderBy: 'ordem');
    expect(linhas.map((l) => l['nome']), categoriasIniciais);
  });

  test('item parcelado e dividido volta igual do banco', () async {
    const original = Item(
      id: 'hotel',
      competencia: Competencia(2027, 1),
      membroId: 'a',
      descricao: 'Hospedagem',
      categoria: 'Viagem',
      valor: 80000,
      cartaoId: 'azul',
      parcela: Parcela(3, 5),
      divisao: {'a': 5000, 'b': 5000},
    );
    await repo.salvar(original);
    final lido = (await repo.doMes(const Competencia(2027, 1))).single;
    expect(lido.parcela, const Parcela(3, 5));
    expect(lido.divisao, {'a': 5000, 'b': 5000});
    expect(lido.cartaoId, 'azul');
    expect(lido.pago, isFalse);
    expect(lido.valor, 80000);
  });

  test('criar o mês seguinte grava recorrentes e próximas parcelas', () async {
    const jan = Competencia(2027, 1);
    await repo.salvarTodos(const [
      Item(
        id: 'internet',
        competencia: jan,
        membroId: 'a',
        descricao: 'Internet',
        categoria: 'Casa',
        valor: 8000,
        recorrente: true,
        pago: true,
      ),
      Item(
        id: 'notebook',
        competencia: jan,
        membroId: 'a',
        descricao: 'Notebook',
        categoria: 'Pessoal',
        valor: 61000,
        parcela: Parcela(12, 12),
      ),
      Item(
        id: 'hotel',
        competencia: jan,
        membroId: 'a',
        descricao: 'Hospedagem',
        categoria: 'Viagem',
        valor: 80000,
        parcela: Parcela(3, 5),
      ),
    ]);
    final novos = gerarProximoMes(await repo.doMes(jan), (o) => '${o.id}-fev');
    await repo.salvarTodos(novos);

    final fev = await repo.doMes(jan.proxima());
    expect(fev.map((i) => i.descricao), ['Internet', 'Hospedagem']);
    expect(
      fev.firstWhere((i) => i.id == 'hotel-fev').parcela,
      const Parcela(4, 5),
    );
    expect(fev.every((i) => !i.pago), isTrue);
    expect(await repo.doMes(jan), hasLength(3));
  });

  test('excluir remove só o item pedido', () async {
    const jan = Competencia(2027, 1);
    await repo.salvarTodos(const [
      Item(
        id: 'a',
        competencia: jan,
        membroId: 'a',
        descricao: 'A',
        categoria: 'Casa',
        valor: 100,
      ),
      Item(
        id: 'b',
        competencia: jan,
        membroId: 'a',
        descricao: 'B',
        categoria: 'Casa',
        valor: 200,
      ),
    ]);
    await repo.excluir('a');
    expect((await repo.doMes(jan)).map((i) => i.id), ['b']);
  });

  test('plano com linhas e item ligado voltam iguais do banco', () async {
    final planos = PlanosRepositorio(db);
    const plano = Plano(id: 'p', nome: 'Terreno', icone: 'casa');
    const linhas = [
      LinhaPlano(
        id: 'l1',
        planoId: 'p',
        tipo: TipoLinha.mensal,
        nome: 'Mensais',
        membroId: 'a',
        categoria: 'Casa',
        valor: 95000,
        inicio: Competencia(2027, 1),
        meses: 120,
        cartaoId: 'azul',
        pagasAntes: 3,
      ),
      LinhaPlano(
        id: 'l2',
        planoId: 'p',
        tipo: TipoLinha.datas,
        nome: 'Cartório',
        membroId: 'a',
        categoria: 'Casa',
        datas: [(Competencia(2027, 2), 120000), (Competencia(2027, 5), 1)],
      ),
    ];
    await planos.salvarPlano(plano, linhas);
    await repo.salvar(
      const Item(
        id: 'i',
        competencia: Competencia(2027, 1),
        membroId: 'a',
        descricao: 'Terreno · Mensais',
        categoria: 'Casa',
        valor: 95000,
        linhaPlanoId: 'l1',
        metaId: 'm',
        aporte: EstadoAporte.somado,
      ),
    );
    final lidas = await planos.linhas();
    expect((await planos.planos()).single.icone, 'casa');
    expect(lidas.map((l) => l.id), ['l1', 'l2']);
    expect(lidas.first.fim, const Competencia(2036, 12));
    expect(lidas.first.cartaoId, 'azul');
    expect(lidas.first.pagasAntes, 3);
    expect(lidas.last.datas, linhas.last.datas);
    final item = (await repo.dasLinhas(['l1'])).single;
    expect(item.metaId, 'm');
    expect(item.aporte, EstadoAporte.somado);

    await repo.soltarDasLinhas(['l1']);
    await planos.excluirPlano('p');
    expect(await planos.linhas(), isEmpty);
    expect(
      (await repo.doMes(const Competencia(2027, 1))).single.linhaPlanoId,
      isNull,
    );
  });

  test('a migração 12 roda de novo sem erro', () async {
    final pasta = await Directory.systemTemp.createTemp('cota');
    addTearDown(() => pasta.delete(recursive: true));
    final caminho = '${pasta.path}/v11.db';
    final velho = await abrirBanco(caminho, fabrica: databaseFactoryFfi);
    await velho.setVersion(11);
    await velho.close();
    final novo = await abrirBanco(caminho, fabrica: databaseFactoryFfi);
    expect(await novo.getVersion(), versaoDoBanco);
    await novo.close();
  });

  test('banco v12 sobe para o 13 com o aporte fixo, uma vez só', () async {
    final pasta = await Directory.systemTemp.createTemp('cota');
    addTearDown(() => pasta.delete(recursive: true));
    final caminho = '${pasta.path}/v12.db';
    final velho = await abrirBanco(caminho, fabrica: databaseFactoryFfi);
    await velho.execute('DROP TABLE aportes_metas');
    await velho.execute('ALTER TABLE metas DROP COLUMN aporte');
    await velho.insert('membros', {
      'id': 'a',
      'nome': 'Ana',
      'cor': 1,
      'tipo': 'pessoa',
    });
    await velho.insert('config', {'chave': 'aporte:a', 'valor': '200000'});
    await velho.insert('metas', {
      'id': 'm',
      'nome': 'm',
      'alvo': 1,
      'atual': 0,
      'percentual_aporte': 2000,
      'membro_id': 'a',
    });
    await velho.setVersion(12);
    await velho.close();
    var novo = await abrirBanco(caminho, fabrica: databaseFactoryFfi);
    expect((await novo.query('metas')).single['aporte'], 40000);
    expect(await novo.query('aportes_metas'), isEmpty);
    await novo.update('metas', {'aporte': 12345});
    await novo.setVersion(12);
    await novo.close();
    novo = await abrirBanco(caminho, fabrica: databaseFactoryFfi);
    expect((await novo.query('metas')).single['aporte'], 12345);
    await novo.close();
  });

  test('banco v13 sobe para o 14 com os cartões nas cores do banco', () async {
    final pasta = await Directory.systemTemp.createTemp('cota');
    addTearDown(() => pasta.delete(recursive: true));
    final caminho = '${pasta.path}/v13.db';
    final velho = await abrirBanco(caminho, fabrica: databaseFactoryFfi);
    await velho.execute('ALTER TABLE cartoes DROP COLUMN cor_do_banco');
    await velho.insert('cartoes', {
      'id': 'nu',
      'nome': 'Roxinho',
      'banco': 'Nubank',
    });
    await velho.setVersion(13);
    await velho.close();
    var novo = await abrirBanco(caminho, fabrica: databaseFactoryFfi);
    expect((await novo.query('cartoes')).single['cor_do_banco'], 1);
    await novo.update('cartoes', {'cor_do_banco': 0});
    await novo.setVersion(13);
    await novo.close();
    novo = await abrirBanco(caminho, fabrica: databaseFactoryFfi);
    expect((await novo.query('cartoes')).single['cor_do_banco'], 0);
    await novo.close();
  });

  test('banco v17 sobe para o 18 com a tabela de fases', () async {
    final pasta = await Directory.systemTemp.createTemp('cota');
    addTearDown(() => pasta.delete(recursive: true));
    final caminho = '${pasta.path}/v17.db';
    final velho = await abrirBanco(caminho, fabrica: databaseFactoryFfi);
    await velho.execute('DROP TABLE fases_meta');
    await velho.setVersion(17);
    await velho.close();
    final novo = await abrirBanco(caminho, fabrica: databaseFactoryFfi);
    expect(await novo.query('fases_meta'), isEmpty);
    await novo.close();
  });

  test('banco v16 sobe para o 17 com as metas sem pausa', () async {
    final pasta = await Directory.systemTemp.createTemp('cota');
    addTearDown(() => pasta.delete(recursive: true));
    final caminho = '${pasta.path}/v16.db';
    final velho = await abrirBanco(caminho, fabrica: databaseFactoryFfi);
    await velho.execute('ALTER TABLE metas DROP COLUMN pausada');
    await velho.insert('metas', {
      'id': 'm',
      'nome': 'Reserva',
      'alvo': 1000,
      'atual': 0,
      'aporte': 100,
    });
    await velho.setVersion(16);
    await velho.close();
    final novo = await abrirBanco(caminho, fabrica: databaseFactoryFfi);
    expect((await novo.query('metas')).single['pausada'], 0);
    await novo.close();
  });

  test('banco v15 sobe para o 16 com as metas na ordem antiga', () async {
    final pasta = await Directory.systemTemp.createTemp('cota');
    addTearDown(() => pasta.delete(recursive: true));
    final caminho = '${pasta.path}/v15.db';
    final velho = await abrirBanco(caminho, fabrica: databaseFactoryFfi);
    await velho.execute('ALTER TABLE metas DROP COLUMN ordem');
    await velho.setVersion(15);
    await velho.close();
    var novo = await abrirBanco(caminho, fabrica: databaseFactoryFfi);
    final colunas = await novo.rawQuery('PRAGMA table_info(metas)');
    expect(colunas.firstWhere((c) => c['name'] == 'ordem')['dflt_value'], '0');
    await novo.setVersion(15);
    await novo.close();
    novo = await abrirBanco(caminho, fabrica: databaseFactoryFfi);
    await novo.close();
  });

  test('banco v14 sobe para o 15 com degradê ligado em tudo', () async {
    final pasta = await Directory.systemTemp.createTemp('cota');
    addTearDown(() => pasta.delete(recursive: true));
    final caminho = '${pasta.path}/v14.db';
    final velho = await abrirBanco(caminho, fabrica: databaseFactoryFfi);
    for (final tabela in ['metas', 'planos', 'cartoes']) {
      await velho.execute('ALTER TABLE $tabela DROP COLUMN degrade');
    }
    await velho.insert('planos', {'id': 'p', 'nome': 'Casa'});
    await velho.insert('cartoes', {'id': 'c', 'nome': 'Loja'});
    await velho.setVersion(14);
    await velho.close();
    final novo = await abrirBanco(caminho, fabrica: databaseFactoryFfi);
    for (final tabela in ['planos', 'cartoes']) {
      expect((await novo.query(tabela)).single['degrade'], 1, reason: tabela);
    }
    final colunas = await novo.rawQuery('PRAGMA table_info(metas)');
    expect(
      colunas.firstWhere((c) => c['name'] == 'degrade')['dflt_value'],
      '1',
    );
    await novo.close();
  });

  test('a migração 13 vira a parte do aporte em valor fixo', () async {
    final db = await abrirBanco(
      inMemoryDatabasePath,
      fabrica: databaseFactoryFfi,
    );
    addTearDown(db.close);
    await db.insert('membros', {
      'id': 'a',
      'nome': 'Ana',
      'cor': 1,
      'tipo': 'pessoa',
    });
    await db.insert('config', {'chave': 'aporte:a', 'valor': '200000'});
    for (final (id, dono, pct) in [('m', 'a', 2000), ('n', null, 5000)]) {
      await db.insert('metas', {
        'id': id,
        'nome': id,
        'alvo': 1,
        'atual': 0,
        'percentual_aporte': pct,
        'membro_id': dono,
      });
    }
    await aporteFixoDasMetas(db);
    final aportes = {
      for (final l in await db.query('metas')) l['id']: l['aporte'],
    };
    // 20% de R$ 2.000 são R$ 400; sem aporte do dono, zero.
    expect(aportes, {'m': 40000, 'n': 0});
  });

  test('as migrações 6 e 7 trocam só as cores padrão antigas', () async {
    final pasta = await Directory.systemTemp.createTemp('cota');
    addTearDown(() => pasta.delete(recursive: true));
    final caminho = '${pasta.path}/v5.db';
    final velho = await abrirBanco(caminho, fabrica: databaseFactoryFfi);
    for (final (id, cor) in [('velha', 0xFF2457C5), ('minha', 0xFF123456)]) {
      await velho.insert('membros', {
        'id': id,
        'nome': id,
        'cor': cor,
        'tipo': 'pessoa',
      });
    }
    await velho.setVersion(5);
    await velho.close();
    final novo = await abrirBanco(caminho, fabrica: databaseFactoryFfi);
    final cores = {
      for (final l in await novo.query('membros')) l['id']: l['cor'],
    };
    await novo.close();
    expect(cores, {'velha': 0xFF6BD3F3, 'minha': 0xFF123456});
  });

  test('a migração 8 leva o pago para a fatura e tira os restos', () async {
    final pasta = await Directory.systemTemp.createTemp('cota');
    addTearDown(() => pasta.delete(recursive: true));
    final caminho = '${pasta.path}/v7.db';
    final velho = await abrirBanco(caminho, fabrica: databaseFactoryFfi);
    await velho.insert('membros', {
      'id': 'a',
      'nome': 'A',
      'cor': 1,
      'tipo': 'pessoa',
    });
    for (final c in ['c1', 'c2']) {
      await velho.insert('cartoes', {'id': c, 'nome': c});
    }
    Map<String, Object?> it(String id, String cartao, int pago) => {
      'id': id,
      'competencia': '2027-01',
      'membro_id': 'a',
      'descricao': id,
      'categoria': 'Casa',
      'valor': 10,
      'pago': pago,
      'cartao_id': cartao,
    };
    await velho.insert('itens', it('resto-c1-2027-01', 'c1', 1));
    await velho.insert('itens', it('x', 'c1', 0));
    await velho.insert('itens', it('y', 'c2', 1));
    await velho.setVersion(7);
    await velho.execute('DROP TABLE faturas');
    await velho.execute(
      'CREATE TABLE faturas (competencia TEXT NOT NULL, '
      'cartao_id TEXT NOT NULL, total INTEGER NOT NULL, '
      'PRIMARY KEY (competencia, cartao_id))',
    );
    await velho.insert('faturas', {
      'competencia': '2027-01',
      'cartao_id': 'c1',
      'total': 500,
    });
    await velho.close();
    final novo = await abrirBanco(caminho, fabrica: databaseFactoryFfi);
    final faturas = {
      for (final l in await novo.query('faturas'))
        l['cartao_id']: (l['total'], l['paga']),
    };
    final itens = (await novo.query('itens')).map((l) => l['id']).toSet();
    await novo.close();
    expect(faturas, {'c1': (500, 1), 'c2': (null, 1)});
    expect(itens, {'x', 'y'});
  });
}
