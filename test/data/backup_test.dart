import 'package:cota/data/backup.dart';
import 'package:cota/data/banco.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../app/apoio.dart';

void main() {
  Future<Map<String, Object>> foto(Database db) async => {
    for (final t in tabelasDoBackup) t: await db.query(t),
  };

  Future<Database> cheio() async {
    final e = await novoEstado();
    await e.db.insert('cartoes', {'id': 'c', 'nome': 'Azul'});
    await e.itensRepo.salvarTodos([
      item('x', 101, cartao: 'c', divisao: {'a': 5000, 'b': 5000}),
    ]);
    await e.db.insert('faturas', {
      'competencia': '2027-01',
      'cartao_id': 'c',
      'total': 9,
    });
    await e.db.insert('metas', {
      'id': 'm',
      'nome': 'M',
      'alvo': 10,
      'membro_id': 'a',
    });
    return e.db;
  }

  test('o backup cobre todas as tabelas do banco', () async {
    final db = await cheio();
    final tabelas = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' "
      "AND name NOT LIKE 'sqlite_%' AND name != 'android_metadata'",
    );
    expect(tabelas.map((t) => t['name']).toSet(), tabelasDoBackup.toSet());
  });

  test('backup de antes dos planos volta sem planos', () async {
    final db = await cheio();
    final bytes = await criarBackup(
      db,
      'senha forte',
      versao: 11,
      tabelas: [
        for (final t in tabelasDoBackup)
          if (t != 'planos' && t != 'linhas_plano') t,
      ],
    );
    await db.insert('planos', {'id': 'p', 'nome': 'Velho'});
    await restaurarBackup(db, bytes, 'senha forte');
    expect(await db.query('planos'), isEmpty);
    expect(await db.query('itens'), hasLength(1));
  });

  test('backup de antes do aporte fixo converte a porcentagem', () async {
    final db = await cheio();
    await db.insert('membros', {
      'id': 'zz',
      'nome': 'Zé',
      'cor': 1,
      'tipo': 'pessoa',
    });
    await db.insert('config', {'chave': 'aporte:zz', 'valor': '200000'});
    for (final (id, dono) in [('m1', 'zz'), ('m2', null)]) {
      await db.insert('metas', {
        'id': id,
        'nome': id,
        'alvo': 1,
        'atual': 0,
        'percentual_aporte': 2000,
        'membro_id': dono,
      });
    }
    final bytes = await criarBackup(
      db,
      'senha forte',
      versao: 12,
      tabelas: [
        for (final t in tabelasDoBackup)
          if (t != 'aportes_metas') t,
      ],
    );
    await restaurarBackup(db, bytes, 'senha forte');
    final aportes = {
      for (final l in await db.query('metas')) l['id']: l['aporte'],
    };
    expect([aportes['m1'], aportes['m2']], [40000, 0]);
    expect(await db.query('aportes_metas'), isEmpty);
  });

  test('backup novo sem uma tabela não é aceito', () async {
    final db = await cheio();
    final bytes = await criarBackup(
      db,
      'senha forte',
      tabelas: [
        for (final t in tabelasDoBackup)
          if (t != 'itens') t,
      ],
    );
    await expectLater(
      restaurarBackup(db, bytes, 'senha forte'),
      throwsA(isA<BackupInvalido>()),
    );
    expect(await db.query('itens'), hasLength(1));
  });

  test('restaurar devolve os mesmos dados em outro banco', () async {
    final db = await cheio();
    final bytes = await criarBackup(db, 'senha forte');
    final outro = await abrirBanco(
      inMemoryDatabasePath,
      fabrica: databaseFactoryFfi,
    );
    await restaurarBackup(outro, bytes, 'senha forte');
    expect(await foto(outro), await foto(db));
  });

  test(
    'senha errada, arquivo alterado ou estranho não mexem nos dados',
    () async {
      final db = await cheio();
      final antes = await foto(db);
      final bytes = await criarBackup(db, 'senha forte');
      await expectLater(
        restaurarBackup(db, bytes, 'outra'),
        throwsA(isA<BackupInvalido>()),
      );
      bytes[bytes.length - 20] ^= 1;
      await expectLater(
        restaurarBackup(db, bytes, 'senha forte'),
        throwsA(isA<BackupInvalido>()),
      );
      await expectLater(
        restaurarBackup(db, [1, 2, 3], 'senha forte'),
        throwsA(isA<BackupInvalido>()),
      );
      expect(await foto(db), antes);
    },
  );

  test('backup com conteúdo inválido não mexe nos dados', () async {
    final ruim = await cheio();
    await ruim.insert('config', {'chave': 'aporte:a', 'valor': 'x'});
    final bytes = await criarBackup(ruim, 'senha forte');
    final db = await cheio();
    final antes = await foto(db);
    await expectLater(
      restaurarBackup(db, bytes, 'senha forte'),
      throwsA(isA<BackupInvalido>()),
    );
    expect(await foto(db), antes);
  });

  for (final (nome, estragar) in <(String, Future<void> Function(Database))>[
    (
      'peso acima de 100%',
      (d) => d.update('itens', {
        'divisao': '{"a":9223372036854775807,"b":9223372036854775807}',
      }),
    ),
    ('mês 13 num item', (d) => d.update('itens', {'competencia': '2027-13'})),
  ]) {
    test('backup com $nome não entra', () async {
      final ruim = await cheio();
      await estragar(ruim);
      final bytes = await criarBackup(ruim, 'senha forte');
      final db = await cheio();
      final antes = await foto(db);
      await expectLater(
        restaurarBackup(db, bytes, 'senha forte'),
        throwsA(isA<BackupInvalido>()),
      );
      expect(await foto(db), antes);
    });
  }

  test('o arquivo não traz texto aberto e muda a cada backup', () async {
    final db = await cheio();
    final a = await criarBackup(db, 'senha forte');
    final b = await criarBackup(db, 'senha forte');
    expect(a, isNot(b));
    expect(String.fromCharCodes(a), isNot(contains('Azul')));
  });

  for (final (versao, antiga) in [(5, 0xFF2457C5), (6, 0xFF3D2BFF)]) {
    test('backup do esquema $versao volta com as cores atuais', () async {
      final db = await cheio();
      await db.update(
        'membros',
        {'cor': antiga},
        where: 'id = ?',
        whereArgs: ['a'],
      );
      final bytes = await criarBackup(db, 'senha forte', versao: versao);
      await restaurarBackup(db, bytes, 'senha forte');
      final l = await db.query('membros', where: 'id = ?', whereArgs: ['a']);
      expect(l.single['cor'], 0xFF6BD3F3);
    });
  }
}
