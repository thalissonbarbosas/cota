import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../domain/modelos.dart';

/// Lê e grava itens do mês.
class ItensRepositorio {
  ItensRepositorio(this._db);

  final DatabaseExecutor _db;

  Future<void> salvar(Item item) => _db.insert(
    'itens',
    paraLinha(item),
    conflictAlgorithm: ConflictAlgorithm.replace,
  );

  Future<void> salvarTodos(Iterable<Item> itens) async {
    final b = _db.batch();
    for (final i in itens) {
      b.insert(
        'itens',
        paraLinha(i),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await b.commit(noResult: true);
  }

  /// Itens do mês. [comExcluidos] inclui as parcelas tiradas só deste mês.
  Future<List<Item>> doMes(
    Competencia competencia, {
    bool comExcluidos = false,
  }) async {
    final linhas = await _db.query(
      'itens',
      where: comExcluidos
          ? 'competencia = ?'
          : 'competencia = ? AND excluido = 0',
      whereArgs: [competencia.chave],
      orderBy: 'categoria, descricao',
    );
    return linhas.map(_daLinha).toList();
  }

  Future<void> excluir(String id) =>
      _db.delete('itens', where: 'id = ?', whereArgs: [id]);

  /// Todos os itens visíveis, do mês mais novo para o mais antigo.
  Future<List<Item>> todos({bool comExcluidos = false}) async {
    final linhas = await _db.query(
      'itens',
      where: comExcluidos ? null : 'excluido = 0',
      orderBy: 'competencia DESC, descricao',
    );
    return linhas.map(_daLinha).toList();
  }

  /// Todos os itens da série [serieId], de todos os meses.
  Future<List<Item>> daSerie(String serieId) async {
    final linhas = await _db.query(
      'itens',
      where: 'serie = ? OR id = ?',
      whereArgs: [serieId, serieId],
    );
    return linhas.map(_daLinha).toList();
  }

  /// Itens da série de [item], deste mês em diante.
  Future<List<Item>> serieAPartirDe(Item item) async {
    final linhas = await _db.query(
      'itens',
      where: '(serie = ? OR id = ?) AND competencia >= ?',
      whereArgs: [item.serieId, item.serieId, item.competencia.chave],
    );
    return linhas.map(_daLinha).toList();
  }

  /// Itens ligados a qualquer das [linhas], de todos os meses.
  Future<List<Item>> dasLinhas(Iterable<String> linhas) async {
    final ids = linhas.toList();
    if (ids.isEmpty) return [];
    final linhasDb = await _db.query(
      'itens',
      where: 'linha_plano IN (${List.filled(ids.length, '?').join(', ')})',
      whereArgs: ids,
      orderBy: 'competencia',
    );
    return linhasDb.map(_daLinha).toList();
  }

  /// Aportes ainda sem resposta, de qualquer meta.
  Future<List<Item>> aportesPendentes() async {
    final linhas = await _db.query(
      'itens',
      where: "meta_id IS NOT NULL AND aporte = 'pendente' AND excluido = 0",
      orderBy: 'competencia',
    );
    return linhas.map(_daLinha).toList();
  }

  /// Responde um aporte ainda pendente; devolve false se já tinha resposta.
  Future<bool> responderAporte(String id, EstadoAporte resposta) async =>
      await _db.update(
        'itens',
        {
          'aporte': resposta.name,
          if (resposta == EstadoAporte.somado) 'pago': 1,
        },
        where: "id = ? AND aporte = 'pendente'",
        whereArgs: [id],
      ) ==
      1;

  /// Volta o aporte respondido para a fila, sem pagar; devolve o valor que
  /// tinha somado na meta (zero se era pulo ou já estava na fila).
  Future<int> desfazerResposta(String id) async {
    final linhas = await _db.query(
      'itens',
      columns: ['aporte', 'valor'],
      where: "id = ? AND aporte != 'pendente'",
      whereArgs: [id],
    );
    if (linhas.isEmpty) return 0;
    await _db.update(
      'itens',
      {'aporte': EstadoAporte.pendente.name, 'pago': 0},
      where: 'id = ?',
      whereArgs: [id],
    );
    final l = linhas.single;
    return l['aporte'] == EstadoAporte.somado.name ? l['valor']! as int : 0;
  }

  /// Tira da fila os aportes ainda pendentes da meta.
  Future<void> ignorarAportesDa(String metaId) => _db.update(
    'itens',
    {'aporte': EstadoAporte.ignorado.name},
    where: "meta_id = ? AND aporte = 'pendente'",
    whereArgs: [metaId],
  );

  /// Desliga os itens das [linhas] (o item fica, sem plano).
  Future<void> soltarDasLinhas(Iterable<String> linhas) async {
    for (final id in linhas) {
      await _db.update(
        'itens',
        {'linha_plano': null},
        where: 'linha_plano = ?',
        whereArgs: [id],
      );
    }
  }

  Future<void> excluirTodos(Iterable<Item> itens) async {
    final b = _db.batch();
    for (final i in itens) {
      b.delete('itens', where: 'id = ?', whereArgs: [i.id]);
    }
    await b.commit(noResult: true);
  }

  Map<String, Object?> paraLinha(Item i) => {
    'id': i.id,
    'competencia': i.competencia.chave,
    'membro_id': i.membroId,
    'descricao': i.descricao,
    'categoria': i.categoria,
    'valor': i.valor,
    'pago': i.pago ? 1 : 0,
    'forma_pagamento': i.formaPagamento,
    'cartao_id': i.cartaoId,
    'parcela_atual': i.parcela?.atual,
    'parcela_total': i.parcela?.total,
    'recorrente': i.recorrente ? 1 : 0,
    'divisao': i.dividido ? jsonEncode(i.divisao) : null,
    'meta': i.meta,
    'observacao': i.observacao,
    'serie': i.serie,
    'excluido': i.excluido ? 1 : 0,
    'linha_plano': i.linhaPlanoId,
    'meta_id': i.metaId,
    'aporte': i.aporte.name,
  };

  Item _daLinha(Map<String, Object?> l) {
    final atual = l['parcela_atual'] as int?;
    final total = l['parcela_total'] as int?;
    final divisao = l['divisao'] as String?;
    return Item(
      id: l['id']! as String,
      competencia: Competencia.daChave(l['competencia']! as String),
      membroId: l['membro_id']! as String,
      descricao: l['descricao']! as String,
      categoria: l['categoria']! as String,
      valor: l['valor']! as int,
      pago: l['pago'] == 1,
      formaPagamento: l['forma_pagamento'] as String?,
      cartaoId: l['cartao_id'] as String?,
      parcela: atual == null || total == null ? null : Parcela(atual, total),
      recorrente: l['recorrente'] == 1,
      divisao: divisao == null
          ? null
          : (jsonDecode(divisao) as Map<String, dynamic>).map(
              (k, v) => MapEntry(k, v as int),
            ),
      meta: l['meta'] as int?,
      observacao: l['observacao'] as String?,
      serie: l['serie'] as String?,
      excluido: l['excluido'] == 1,
      linhaPlanoId: l['linha_plano'] as String?,
      metaId: l['meta_id'] as String?,
      aporte:
          EstadoAporte.values.asNameMap()[l['aporte']] ?? EstadoAporte.ignorado,
    );
  }
}
