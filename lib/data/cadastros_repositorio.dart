import 'package:sqflite/sqflite.dart';

import 'conversao_importacao.dart';
import '../domain/dinheiro.dart';
import '../domain/modelos.dart';

/// Lê e grava membros, categorias, cartões, receitas, cotas, meses e
/// configurações.
class CadastrosRepositorio {
  CadastrosRepositorio(this._db);

  final DatabaseExecutor _db;

  Future<List<Membro>> membros() async {
    final linhas = await _db.query('membros', orderBy: 'ordem, nome');
    return [
      for (final l in linhas)
        Membro(
          id: l['id']! as String,
          nome: l['nome']! as String,
          cor: l['cor']! as int,
          tipo: TipoMembro.values.byName(l['tipo']! as String),
        ),
    ];
  }

  Future<void> salvarMembro(Membro m, {required int ordem}) async {
    final linha = {
      'nome': m.nome,
      'cor': m.cor,
      'tipo': m.tipo.name,
      'ordem': ordem,
    };
    final mudou = await _db.update(
      'membros',
      linha,
      where: 'id = ?',
      whereArgs: [m.id],
    );
    if (mudou == 0) await _db.insert('membros', {'id': m.id, ...linha});
  }

  /// Grava o primeiro uso inteiro, tudo ou nada.
  Future<void> concluirComeco({
    required List<Membro> membros,
    required bool familiar,
    required Competencia mes,
    DadosImportados? dados,
    List<(String, int)>? categorias,
    required Map<String, Object?> Function(Item) linhaDoItem,
  }) => (_db as Database).transaction((t) async {
    final r = CadastrosRepositorio(t);
    if (categorias != null) {
      await t.delete('categorias');
      for (final (i, (nome, cor)) in categorias.indexed) {
        await r.criarCategoria(nome, ordem: i, cor: cor);
      }
    }
    for (final (i, m) in membros.indexed) {
      await r.salvarMembro(m, ordem: i);
    }
    for (final c in dados?.cartoes ?? const <Cartao>[]) {
      await r.salvarCartao(c);
    }
    final conhecidas = {...await r.categorias()};
    for (final i in dados?.itens ?? const <Item>[]) {
      if (conhecidas.add(i.categoria)) {
        await r.criarCategoria(i.categoria, ordem: conhecidas.length);
      }
      await t.insert('itens', linhaDoItem(i));
    }
    for (final m in dados?.metas ?? const <Meta>[]) {
      await r.salvarMeta(m);
    }
    for (final a in (dados?.aportes ?? const <String, int>{}).entries) {
      await r.gravarConfig('aporte:${a.key}', '${a.value}');
    }
    await r.criarMes(mes);
    await r.gravarConfig('modo', familiar ? 'familiar' : 'pessoal');
    await r.gravarConfig('pronto', '1');
  });

  Future<bool> removerMembro(String id) async {
    for (final (tabela, coluna) in const [
      ('itens', 'membro_id'),
      ('cartoes', 'titular_id'),
      ('metas', 'membro_id'),
    ]) {
      final usado = await _db.query(
        tabela,
        where: '$coluna = ?',
        whereArgs: [id],
        limit: 1,
      );
      if (usado.isNotEmpty) return false;
    }
    final dividido = await _db.query(
      'itens',
      where: 'divisao LIKE ?',
      whereArgs: ['%"$id"%'],
      limit: 1,
    );
    if (dividido.isNotEmpty) return false;
    final b = _db.batch();
    b.delete('cotas', where: 'destino = ?', whereArgs: [id]);
    b.delete('config', where: 'chave = ?', whereArgs: ['aporte:$id']);
    b.delete('membros', where: 'id = ?', whereArgs: [id]);
    await b.commit(noResult: true);
    return true;
  }

  Future<void> criarCategoria(String nome, {required int ordem, int? cor}) =>
      _db.insert('categorias', {'nome': nome, 'ordem': ordem, 'cor': cor});

  Future<Map<String, int>> coresDasCategorias() async => {
    for (final l in await _db.query('categorias', where: 'cor IS NOT NULL'))
      l['nome']! as String: l['cor']! as int,
  };

  Future<Map<String, int>> tetosDasCategorias() async => {
    for (final l in await _db.query('categorias', where: 'teto IS NOT NULL'))
      l['nome']! as String: l['teto']! as int,
  };

  Future<void> mudarTetoDaCategoria(String nome, int? teto) => _db.update(
    'categorias',
    {'teto': teto},
    where: 'nome = ?',
    whereArgs: [nome],
  );

  Future<void> mudarCorDaCategoria(String nome, int cor) => _db.update(
    'categorias',
    {'cor': cor},
    where: 'nome = ?',
    whereArgs: [nome],
  );

  Future<void> renomearCategoria(String de, String para) async {
    final b = _db.batch();
    b.update('categorias', {'nome': para}, where: 'nome = ?', whereArgs: [de]);
    b.update(
      'itens',
      {'categoria': para},
      where: 'categoria = ?',
      whereArgs: [de],
    );
    await b.commit(noResult: true);
  }

  Future<void> removerCategoria(String nome) =>
      _db.delete('categorias', where: 'nome = ?', whereArgs: [nome]);

  Future<List<String>> categorias() async {
    final linhas = await _db.query('categorias', orderBy: 'ordem, nome');
    return [for (final l in linhas) l['nome']! as String];
  }

  Future<List<Cartao>> cartoes() async {
    final linhas = await _db.query('cartoes', orderBy: 'nome');
    return [
      for (final l in linhas)
        Cartao(
          id: l['id']! as String,
          nome: l['nome']! as String,
          banco: l['banco'] as String?,
          titularId: l['titular_id'] as String?,
          limite: l['limite'] as int?,
          vencimentoDia: l['vencimento_dia'] as int?,
          fechamentoDia: l['fechamento_dia'] as int?,
          cor: l['cor'] as int?,
          corDoBanco: l['cor_do_banco'] != 0,
          degrade: l['degrade'] != 0,
        ),
    ];
  }

  Future<Receita> receita(Competencia c) async {
    final l = await _db.query(
      'receitas',
      where: 'competencia = ?',
      whereArgs: [c.chave],
    );
    if (l.isEmpty) return const Receita();
    return Receita(
      receita: l.first['receita']! as int,
      extras: l.first['extras']! as int,
      impostos: l.first['impostos']! as int,
    );
  }

  Future<List<Cota>> cotas(Competencia c) async {
    final linhas = await _db.query(
      'cotas',
      where: 'competencia = ?',
      whereArgs: [c.chave],
    );
    return [
      for (final l in linhas)
        Cota(destino: l['destino']! as String, valor: l['valor']! as int),
    ];
  }

  Future<void> salvarReceita(Competencia c, Receita r) =>
      _db.insert('receitas', {
        'competencia': c.chave,
        'receita': r.receita,
        'extras': r.extras,
        'impostos': r.impostos,
      }, conflictAlgorithm: ConflictAlgorithm.replace);

  Future<void> salvarCotas(Competencia c, Iterable<Cota> cotas) async {
    final b = _db.batch();
    b.delete('cotas', where: 'competencia = ?', whereArgs: [c.chave]);
    for (final cota in cotas) {
      b.insert('cotas', {
        'competencia': c.chave,
        'destino': cota.destino,
        'valor': cota.valor,
      });
    }
    await b.commit(noResult: true);
  }

  /// Meses já criados depois de [c].
  Future<List<Competencia>> mesesDepoisDe(Competencia c) async {
    final l = await _db.query(
      'meses',
      where: 'competencia > ?',
      whereArgs: [c.chave],
      orderBy: 'competencia',
    );
    return [
      for (final m in l) Competencia.daChave(m['competencia']! as String),
    ];
  }

  Future<void> salvarCartao(Cartao c) async {
    final linha = {
      'nome': c.nome,
      'banco': c.banco,
      'titular_id': c.titularId,
      'limite': c.limite,
      'vencimento_dia': c.vencimentoDia,
      'fechamento_dia': c.fechamentoDia,
      'cor': c.cor,
      'cor_do_banco': c.corDoBanco ? 1 : 0,
      'degrade': c.degrade ? 1 : 0,
    };
    final mudou = await _db.update(
      'cartoes',
      linha,
      where: 'id = ?',
      whereArgs: [c.id],
    );
    if (mudou == 0) await _db.insert('cartoes', {'id': c.id, ...linha});
  }

  /// Tira o cartão; os itens ficam, com o nome dele como forma de pagamento.
  Future<void> excluirCartao(Cartao c) async {
    final b = _db.batch();
    b.update(
      'itens',
      {'cartao_id': null, 'forma_pagamento': c.nome},
      where: 'cartao_id = ?',
      whereArgs: [c.id],
    );
    b.delete('cartoes', where: 'id = ?', whereArgs: [c.id]);
    await b.commit(noResult: true);
  }

  /// Total e situação da fatura no mês; null se o mês não tem a fatura.
  Future<({Centavos? total, bool paga})?> fatura(
    Competencia c,
    String cartaoId,
  ) async {
    final l = await _db.query(
      'faturas',
      where: 'competencia = ? AND cartao_id = ?',
      whereArgs: [c.chave, cartaoId],
    );
    if (l.isEmpty) return null;
    return (total: l.first['total'] as int?, paga: l.first['paga'] == 1);
  }

  Future<void> salvarFatura(
    Competencia c,
    String cartaoId, {
    Centavos? total,
    bool paga = false,
  }) => _db.insert('faturas', {
    'competencia': c.chave,
    'cartao_id': cartaoId,
    'total': total,
    'paga': paga ? 1 : 0,
  }, conflictAlgorithm: ConflictAlgorithm.replace);

  Future<void> excluirFatura(Competencia c, String cartaoId) => _db.delete(
    'faturas',
    where: 'competencia = ? AND cartao_id = ?',
    whereArgs: [c.chave, cartaoId],
  );

  Future<List<Meta>> metas() async {
    final linhas = await _db.query('metas', orderBy: 'ordem, nome');
    final fases = <String, List<FaseAporte>>{};
    for (final f in await _db.query('fases_meta', orderBy: 'inicio, ordem')) {
      (fases[f['meta_id']! as String] ??= []).add(
        FaseAporte(
          inicio: Competencia.daChave(f['inicio']! as String),
          meses: f['meses']! as int,
          valor: f['valor']! as int,
        ),
      );
    }
    return [
      for (final l in linhas)
        Meta(
          id: l['id']! as String,
          nome: l['nome']! as String,
          alvo: l['alvo']! as int,
          atual: l['atual']! as int,
          aporte: l['aporte']! as int,
          membroId: l['membro_id'] as String?,
          cor: l['cor'] as int?,
          icone: l['icone'] as String?,
          prazo: switch (l['prazo']) {
            final String p => Competencia.daChave(p),
            _ => null,
          },
          degrade: l['degrade'] != 0,
          pausada: l['pausada'] == 1,
          fases: fases[l['id']] ?? const [],
        ),
    ];
  }

  /// Grava a meta mantendo a posição dela; uma meta nova vai para o fim.
  Future<void> salvarMeta(Meta m) async {
    final dados = _linhaDaMeta(m);
    final mudou = await _db.update(
      'metas',
      dados,
      where: 'id = ?',
      whereArgs: [m.id],
    );
    if (mudou > 0) return _salvarFases(m);
    final fim = await _db.rawQuery('SELECT MAX(ordem) AS o FROM metas');
    await _db.insert('metas', {
      ...dados,
      'ordem': ((fim.first['o'] as int?) ?? -1) + 1,
    });
    await _salvarFases(m);
  }

  Future<void> _salvarFases(Meta m) async {
    await _db.delete('fases_meta', where: 'meta_id = ?', whereArgs: [m.id]);
    for (final (i, f) in m.fases.indexed) {
      await _db.insert('fases_meta', {
        'meta_id': m.id,
        'inicio': f.inicio.chave,
        'meses': f.meses,
        'valor': f.valor,
        'ordem': i,
      });
    }
  }

  /// Põe as metas na ordem de [ids].
  Future<void> ordenarMetas(List<String> ids) async {
    final b = _db.batch();
    for (final (i, id) in ids.indexed) {
      b.update('metas', {'ordem': i}, where: 'id = ?', whereArgs: [id]);
    }
    await b.commit(noResult: true);
  }

  Map<String, Object?> _linhaDaMeta(Meta m) => {
    'id': m.id,
    'nome': m.nome,
    'alvo': m.alvo,
    'atual': m.atual,
    'aporte': m.aporte,
    'membro_id': m.membroId,
    'cor': m.cor,
    'icone': m.icone,
    'prazo': m.prazo?.chave,
    'degrade': m.degrade ? 1 : 0,
    'pausada': m.pausada ? 1 : 0,
  };

  Future<void> excluirMeta(String id) async {
    await _db.delete('aportes_metas', where: 'meta_id = ?', whereArgs: [id]);
    await _db.delete('fases_meta', where: 'meta_id = ?', whereArgs: [id]);
    await _db.delete('metas', where: 'id = ?', whereArgs: [id]);
  }

  /// As metas que já tiveram o aporte de [mes] respondido.
  /// As respostas aos aportes de [mes]: se somou e quanto, por meta.
  Future<Map<String, ({bool somado, Centavos valor})>> respostasDosAportes(
    Competencia mes,
  ) async => {
    for (final l in await _db.query(
      'aportes_metas',
      where: 'mes = ?',
      whereArgs: [mes.chave],
    ))
      l['meta_id']! as String: (
        somado: l['estado'] == 'somado',
        valor: l['valor']! as int,
      ),
  };

  /// Apaga a resposta ao aporte de [mes] da meta; devolve o valor somado
  /// na meta (zero se era pulo ou não havia resposta).
  Future<Centavos> apagarRespostaDaMeta(String metaId, Competencia mes) async {
    final linhas = await _db.query(
      'aportes_metas',
      where: 'meta_id = ? AND mes = ?',
      whereArgs: [metaId, mes.chave],
    );
    if (linhas.isEmpty) return 0;
    await _db.delete(
      'aportes_metas',
      where: 'meta_id = ? AND mes = ?',
      whereArgs: [metaId, mes.chave],
    );
    final l = linhas.single;
    return l['estado'] == 'somado' ? l['valor']! as int : 0;
  }

  /// Grava a resposta ao aporte do mês; false se já tinha resposta.
  Future<bool> responderAporteDaMeta(
    String metaId,
    Competencia mes,
    Centavos valor, {
    required bool somado,
  }) async {
    final ja = await _db.query(
      'aportes_metas',
      where: 'meta_id = ? AND mes = ?',
      whereArgs: [metaId, mes.chave],
    );
    if (ja.isNotEmpty) return false;
    await _db.insert('aportes_metas', {
      'meta_id': metaId,
      'mes': mes.chave,
      'valor': valor,
      'estado': somado ? 'somado' : 'ignorado',
    });
    return true;
  }

  Future<bool> mesExiste(Competencia c) async => (await _db.query(
    'meses',
    where: 'competencia = ?',
    whereArgs: [c.chave],
  )).isNotEmpty;

  Future<Competencia?> primeiroMes() async {
    final l = await _db.query('meses', orderBy: 'competencia', limit: 1);
    return l.isEmpty
        ? null
        : Competencia.daChave(l.first['competencia']! as String);
  }

  Future<bool> temMesAntesDe(Competencia c) async => (await _db.query(
    'meses',
    where: 'competencia < ?',
    whereArgs: [c.chave],
    limit: 1,
  )).isNotEmpty;

  Future<void> criarMes(Competencia c) => _db.insert('meses', {
    'competencia': c.chave,
  }, conflictAlgorithm: ConflictAlgorithm.ignore);

  Future<String?> config(String chave) async {
    final l = await _db.query('config', where: 'chave = ?', whereArgs: [chave]);
    return l.isEmpty ? null : l.first['valor']! as String;
  }

  Future<void> gravarConfig(String chave, String valor) => _db.insert(
    'config',
    {'chave': chave, 'valor': valor},
    conflictAlgorithm: ConflictAlgorithm.replace,
  );
}
