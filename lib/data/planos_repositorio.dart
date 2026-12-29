import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../domain/modelos.dart';
import '../domain/planos.dart';

/// Lê e grava planos e as linhas deles.
class PlanosRepositorio {
  PlanosRepositorio(this._db);

  final DatabaseExecutor _db;

  Future<List<Plano>> planos() async => [
    for (final l in await _db.query('planos', orderBy: 'ordem, nome'))
      Plano(
        id: l['id']! as String,
        nome: l['nome']! as String,
        icone: l['icone'] as String?,
        cor: l['cor'] as int?,
        degrade: l['degrade'] != 0,
      ),
  ];

  Future<List<LinhaPlano>> linhas() async => [
    for (final l in await _db.query('linhas_plano', orderBy: 'ordem'))
      _linha(l),
  ];

  Future<void> salvarPlano(Plano p, List<LinhaPlano> linhas) async {
    await _db.insert('planos', {
      'id': p.id,
      'nome': p.nome,
      'icone': p.icone,
      'cor': p.cor,
      'degrade': p.degrade ? 1 : 0,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    await _db.delete('linhas_plano', where: 'plano_id = ?', whereArgs: [p.id]);
    for (final (ordem, l) in linhas.indexed) {
      await _db.insert('linhas_plano', {..._paraLinha(l), 'ordem': ordem});
    }
  }

  Future<void> excluirPlano(String id) =>
      _db.delete('planos', where: 'id = ?', whereArgs: [id]);

  Map<String, Object?> _paraLinha(LinhaPlano l) => {
    'id': l.id,
    'plano_id': l.planoId,
    'tipo': l.tipo.name,
    'nome': l.nome,
    'membro_id': l.membroId,
    'categoria': l.categoria,
    'valor': l.valor,
    'inicio': l.inicio?.chave,
    'meses': l.meses,
    'datas': l.datas.isEmpty
        ? null
        : jsonEncode([
            for (final (m, v) in l.datas) [m.chave, v],
          ]),
    'meta_id': l.metaId,
    'cartao_id': l.cartaoId,
    'pagas_antes': l.pagasAntes,
  };

  LinhaPlano _linha(Map<String, Object?> l) {
    final inicio = l['inicio'] as String?;
    final datas = l['datas'] as String?;
    return LinhaPlano(
      id: l['id']! as String,
      planoId: l['plano_id']! as String,
      tipo: TipoLinha.values.byName(l['tipo']! as String),
      nome: l['nome']! as String,
      membroId: l['membro_id']! as String,
      categoria: l['categoria']! as String,
      valor: l['valor']! as int,
      inicio: inicio == null ? null : Competencia.daChave(inicio),
      meses: l['meses'] as int?,
      datas: datas == null
          ? const []
          : [
              for (final d in jsonDecode(datas) as List)
                (Competencia.daChave((d as List)[0] as String), d[1] as int),
            ],
      metaId: l['meta_id'] as String?,
      cartaoId: l['cartao_id'] as String?,
      pagasAntes: l['pagas_antes']! as int,
    );
  }
}
