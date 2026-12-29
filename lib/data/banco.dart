import 'package:sqflite/sqflite.dart';

/// Versão atual do esquema. Cada mudança ganha um passo em [_migracoes].
const versaoDoBanco = 18;

/// Abre (ou cria) o banco do Cota. [fabrica] permite usar o sqflite_ffi
/// nos testes; no app fica o padrão do sqflite.
Future<Database> abrirBanco(String caminho, {DatabaseFactory? fabrica}) {
  final f = fabrica ?? databaseFactory;
  return f.openDatabase(
    caminho,
    options: OpenDatabaseOptions(
      version: versaoDoBanco,
      singleInstance: caminho != inMemoryDatabasePath,
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: (db, versao) async {
        for (var v = 1; v <= versao; v++) {
          await _migracoes[v]!(db);
        }
      },
      onUpgrade: (db, de, para) async {
        for (var v = de + 1; v <= para; v++) {
          await _migracoes[v]!(db);
        }
      },
    ),
  );
}

final Map<int, Future<void> Function(Database)> _migracoes = {
  1: (db) async {
    final b = db.batch();
    b.execute('''
      CREATE TABLE membros (
        id TEXT PRIMARY KEY,
        nome TEXT NOT NULL,
        cor INTEGER NOT NULL,
        tipo TEXT NOT NULL CHECK (tipo IN ('pessoa', 'casa')),
        ordem INTEGER NOT NULL DEFAULT 0
      )''');
    b.execute('''
      CREATE TABLE cartoes (
        id TEXT PRIMARY KEY,
        nome TEXT NOT NULL,
        banco TEXT,
        titular_id TEXT REFERENCES membros(id),
        limite INTEGER,
        vencimento_dia INTEGER
      )''');
    b.execute('''
      CREATE TABLE itens (
        id TEXT PRIMARY KEY,
        competencia TEXT NOT NULL,
        membro_id TEXT NOT NULL REFERENCES membros(id),
        descricao TEXT NOT NULL,
        categoria TEXT NOT NULL,
        valor INTEGER NOT NULL,
        pago INTEGER NOT NULL DEFAULT 0,
        forma_pagamento TEXT,
        cartao_id TEXT REFERENCES cartoes(id),
        parcela_atual INTEGER,
        parcela_total INTEGER,
        recorrente INTEGER NOT NULL DEFAULT 0,
        divisao TEXT,
        meta INTEGER,
        observacao TEXT,
        CHECK ((parcela_atual IS NULL) = (parcela_total IS NULL))
      )''');
    b.execute('CREATE INDEX itens_competencia ON itens (competencia)');
    b.execute('''
      CREATE TABLE receitas (
        competencia TEXT PRIMARY KEY,
        receita INTEGER NOT NULL DEFAULT 0,
        extras INTEGER NOT NULL DEFAULT 0,
        impostos INTEGER NOT NULL DEFAULT 0
      )''');
    b.execute('''
      CREATE TABLE cotas (
        competencia TEXT NOT NULL,
        destino TEXT NOT NULL,
        valor INTEGER NOT NULL,
        PRIMARY KEY (competencia, destino)
      )''');
    b.execute('''
      CREATE TABLE metas (
        id TEXT PRIMARY KEY,
        nome TEXT NOT NULL,
        alvo INTEGER NOT NULL,
        atual INTEGER NOT NULL DEFAULT 0,
        percentual_aporte INTEGER NOT NULL DEFAULT 0
      )''');
    b.execute('''
      CREATE TABLE categorias (
        nome TEXT PRIMARY KEY,
        ordem INTEGER NOT NULL DEFAULT 0
      )''');
    for (final (i, nome) in categoriasIniciais.indexed) {
      b.insert('categorias', {'nome': nome, 'ordem': i});
    }
    await b.commit(noResult: true);
  },
  2: (db) async {
    final b = db.batch();
    b.execute('''
      CREATE TABLE config (
        chave TEXT PRIMARY KEY,
        valor TEXT NOT NULL
      )''');
    b.execute('CREATE TABLE meses (competencia TEXT PRIMARY KEY)');
    await b.commit(noResult: true);
  },
  3: (db) async {
    await db.execute('ALTER TABLE itens ADD COLUMN serie TEXT');
    await db.execute(
      'ALTER TABLE itens ADD COLUMN excluido INTEGER NOT NULL DEFAULT 0',
    );
  },
  4: (db) => db.execute('''
      CREATE TABLE faturas (
        competencia TEXT NOT NULL,
        cartao_id TEXT NOT NULL REFERENCES cartoes(id) ON DELETE CASCADE,
        total INTEGER NOT NULL,
        PRIMARY KEY (competencia, cartao_id)
      )'''),
  5: (db) => db.execute(
    'ALTER TABLE metas ADD COLUMN membro_id TEXT REFERENCES membros(id)',
  ),
  6: (db) => trocarCoresPadrao(db, 6),
  7: (db) => trocarCoresPadrao(db, 7),
  8: (db) async {
    await db.execute('''
      CREATE TABLE faturas_nova (
        competencia TEXT NOT NULL,
        cartao_id TEXT NOT NULL REFERENCES cartoes(id) ON DELETE CASCADE,
        total INTEGER,
        paga INTEGER NOT NULL DEFAULT 0,
        PRIMARY KEY (competencia, cartao_id)
      )''');
    await db.execute('''
      INSERT INTO faturas_nova (competencia, cartao_id, total)
      SELECT competencia, cartao_id, total FROM faturas''');
    await db.execute('DROP TABLE faturas');
    await db.execute('ALTER TABLE faturas_nova RENAME TO faturas');
    await marcarFaturasPagas(db);
    await tirarRestosDeFatura(db);
  },
  9: (db) => trocarCoresPadrao(db, 9),
  10: (db) async {
    for (final tabela in ['cartoes', 'metas', 'categorias']) {
      final colunas = await db.rawQuery('PRAGMA table_info($tabela)');
      if (colunas.any((c) => c['name'] == 'cor')) continue;
      await db.execute('ALTER TABLE $tabela ADD COLUMN cor INTEGER');
    }
  },
  11: (db) async {
    for (final (tabela, coluna, tipo) in [
      ('metas', 'icone', 'TEXT'),
      ('metas', 'prazo', 'TEXT'),
      ('cartoes', 'fechamento_dia', 'INTEGER'),
      ('categorias', 'teto', 'INTEGER'),
    ]) {
      final colunas = await db.rawQuery('PRAGMA table_info($tabela)');
      if (colunas.any((c) => c['name'] == coluna)) continue;
      await db.execute('ALTER TABLE $tabela ADD COLUMN $coluna $tipo');
    }
  },
  12: (db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS planos (
        id TEXT PRIMARY KEY,
        nome TEXT NOT NULL,
        icone TEXT,
        cor INTEGER,
        ordem INTEGER NOT NULL DEFAULT 0
      )''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS linhas_plano (
        id TEXT PRIMARY KEY,
        plano_id TEXT NOT NULL REFERENCES planos(id) ON DELETE CASCADE,
        tipo TEXT NOT NULL CHECK (tipo IN ('mensal', 'datas', 'juntar')),
        nome TEXT NOT NULL,
        membro_id TEXT NOT NULL,
        categoria TEXT NOT NULL,
        valor INTEGER NOT NULL DEFAULT 0,
        inicio TEXT,
        meses INTEGER,
        datas TEXT,
        meta_id TEXT,
        cartao_id TEXT,
        pagas_antes INTEGER NOT NULL DEFAULT 0,
        ordem INTEGER NOT NULL DEFAULT 0
      )''');
    final colunas = await db.rawQuery('PRAGMA table_info(itens)');
    for (final (coluna, tipo) in [
      ('linha_plano', 'TEXT'),
      ('meta_id', 'TEXT'),
      ('aporte', "TEXT NOT NULL DEFAULT 'pendente'"),
    ]) {
      if (colunas.any((c) => c['name'] == coluna)) continue;
      await db.execute('ALTER TABLE itens ADD COLUMN $coluna $tipo');
    }
  },
  13: (db) async {
    final colunas = await db.rawQuery('PRAGMA table_info(metas)');
    if (!colunas.any((c) => c['name'] == 'aporte')) {
      await db.execute(
        'ALTER TABLE metas ADD COLUMN aporte INTEGER NOT NULL DEFAULT 0',
      );
      await aporteFixoDasMetas(db);
    }
    await db.execute('''
      CREATE TABLE IF NOT EXISTS aportes_metas (
        meta_id TEXT NOT NULL,
        mes TEXT NOT NULL,
        valor INTEGER NOT NULL,
        estado TEXT NOT NULL CHECK (estado IN ('somado', 'ignorado')),
        PRIMARY KEY (meta_id, mes)
      )''');
  },
  14: (db) async {
    final colunas = await db.rawQuery('PRAGMA table_info(cartoes)');
    if (colunas.any((c) => c['name'] == 'cor_do_banco')) return;
    await db.execute(
      'ALTER TABLE cartoes ADD COLUMN cor_do_banco INTEGER NOT NULL DEFAULT 1',
    );
  },
  15: (db) async {
    for (final tabela in ['metas', 'planos', 'cartoes']) {
      final colunas = await db.rawQuery('PRAGMA table_info($tabela)');
      if (colunas.any((c) => c['name'] == 'degrade')) continue;
      await db.execute(
        'ALTER TABLE $tabela ADD COLUMN degrade INTEGER NOT NULL DEFAULT 1',
      );
    }
  },
  16: (db) async {
    final colunas = await db.rawQuery('PRAGMA table_info(metas)');
    if (colunas.any((c) => c['name'] == 'ordem')) return;
    await db.execute(
      'ALTER TABLE metas ADD COLUMN ordem INTEGER NOT NULL DEFAULT 0',
    );
  },
  17: (db) async {
    final colunas = await db.rawQuery('PRAGMA table_info(metas)');
    if (colunas.any((c) => c['name'] == 'pausada')) return;
    await db.execute(
      'ALTER TABLE metas ADD COLUMN pausada INTEGER NOT NULL DEFAULT 0',
    );
  },
  18: (db) => db.execute('''
    CREATE TABLE IF NOT EXISTS fases_meta (
      meta_id TEXT NOT NULL REFERENCES metas(id) ON DELETE CASCADE,
      inicio TEXT NOT NULL,
      meses INTEGER NOT NULL CHECK (meses BETWEEN 1 AND 600),
      valor INTEGER NOT NULL CHECK (valor >= 0),
      ordem INTEGER NOT NULL DEFAULT 0
    )'''),
};

/// Antes do alpha 13 a meta tinha uma parte (em pontos-base) do aporte
/// mensal do dono; vira o valor fixo dessa parte.
Future<void> aporteFixoDasMetas(DatabaseExecutor db) => db.execute('''
  UPDATE metas SET aporte = COALESCE((
    SELECT CAST(valor AS INTEGER) FROM config
    WHERE chave = 'aporte:' || metas.membro_id
  ), 0) * percentual_aporte / 10000''');

const _coresTrocadas = {
  6: [
    (0xFF0F766E, 0xFF19CFA3),
    (0xFF2457C5, 0xFF3D2BFF),
    (0xFFE2753F, 0xFFFF7A4D),
  ],
  7: [
    (0xFF3D2BFF, 0xFF4B5488),
    (0xFFFF7A4D, 0xFFD19A82),
    (0xFF19CFA3, 0xFF8DB3A3),
    (0xFFFFC83A, 0xFFDDC07A),
    (0xFFF0469A, 0xFFB98FA3),
    (0xFF00A8E8, 0xFF8FA9C4),
  ],
  9: [
    (0xFF8DB3A3, 0xFFC6F36B),
    (0xFF4B5488, 0xFF6BD3F3),
    (0xFFD19A82, 0xFFF38B6B),
    (0xFFDDC07A, 0xFFF3C96B),
  ],
};

/// Antes do esquema 8 o pago da fatura estava no "Resto" ou nos itens do
/// cartão; passa para a própria fatura.
Future<void> marcarFaturasPagas(DatabaseExecutor db) async {
  await db.execute(
    '''
    UPDATE faturas SET paga = 1 WHERE EXISTS (
      SELECT 1 FROM itens i WHERE i.pago = 1
      AND i.id = 'resto-' || faturas.cartao_id || '-' || faturas.competencia)''',
  );
  await db.execute('''
    INSERT OR IGNORE INTO faturas (competencia, cartao_id, total, paga)
    SELECT competencia, cartao_id, NULL, 1 FROM itens
    WHERE cartao_id IS NOT NULL AND excluido = 0
      AND cartao_id IN (SELECT id FROM cartoes)
    GROUP BY competencia, cartao_id HAVING MIN(pago) = 1''');
}

/// O "Resto da fatura" virou a própria fatura na lista do mês.
Future<void> tirarRestosDeFatura(DatabaseExecutor db) =>
    db.delete('itens', where: "id LIKE 'resto-%'");

/// Leva as cores padrão do design anterior para as da [versao].
Future<void> trocarCoresPadrao(DatabaseExecutor db, int versao) async {
  for (final (antiga, nova) in _coresTrocadas[versao]!) {
    await db.update(
      'membros',
      {'cor': nova},
      where: 'cor = ?',
      whereArgs: [antiga],
    );
  }
}

/// Tipos da aba Configurações da planilha.
const categoriasIniciais = [
  'Casa',
  'Pessoal',
  'Qualidade',
  'Família',
  'Viagem',
  'Investimento',
  'Empresa',
];
