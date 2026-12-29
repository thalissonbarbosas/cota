import 'dart:typed_data';

import 'package:cota/app/estado.dart';
import 'package:cota/app/mais/backup_diario.dart';
import 'package:cota/data/backup.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'apoio.dart';

void main() {
  late AppEstado e;
  late PastaFalsa pasta;
  late CofreFalso cofre;
  var agora = DateTime(2027, 1, 5, 9);

  Future<void> iniciar() async {
    pasta = PastaFalsa();
    cofre = CofreFalso();
    agora = DateTime(2027, 1, 5, 9);
    e = await novoEstado(agora: () => agora, pasta: pasta, cofre: cofre);
  }

  group('estado', () {
    test('desligado não grava nada', () async {
      await iniciar();
      expect(await e.fazerBackupDiario(forcar: true), isFalse);
      expect(pasta.arquivos, isEmpty);
      expect(e.backupDiario, isNull);
    });

    test('ligar grava o de hoje, que abre com a senha', () async {
      await iniciar();
      await e.ligarBackupDiario(pasta.escolhida!, 'senha-forte');
      final bytes = pasta.arquivos['cota-auto-2027-01-05.finbackup']!;
      await restaurarBackup(e.db, bytes, 'senha-forte');
      expect(e.backupDiario?.pasta, 'Backups');
      expect(e.backupDiario?.ultimo, agora);
      expect(e.backupDiario?.erro, isNull);
    });

    test('um por dia e só os 7 mais novos ficam', () async {
      await iniciar();
      await e.ligarBackupDiario(pasta.escolhida!, 'senha-forte');
      agora = DateTime(2027, 1, 5, 20);
      expect(await e.fazerBackupDiario(), isFalse);
      for (var d = 6; d <= 13; d++) {
        agora = DateTime(2027, 1, d, 8);
        expect(await e.fazerBackupDiario(), isTrue);
      }
      expect(pasta.arquivos.keys.toList()..sort(), [
        for (var d = 7; d <= 13; d++)
          'cota-auto-2027-01-${d.toString().padLeft(2, '0')}.finbackup',
      ]);
    });

    test(
      'arquivos com o mesmo nome criados por outro app não apagam os backups',
      () async {
        await iniciar();
        await e.ligarBackupDiario(pasta.escolhida!, 'senha-forte');
        for (var d = 6; d <= 8; d++) {
          agora = DateTime(2027, 1, d, 8);
          expect(await e.fazerBackupDiario(), isTrue);
        }
        for (var d = 9; d <= 16; d++) {
          pasta.arquivos['cota-auto-2027-01-$d.finbackup'] = Uint8List(1);
        }
        agora = DateTime(2027, 1, 17, 8);
        expect(await e.fazerBackupDiario(), isTrue);
        for (final d in ['05', '06', '07', '08', '17']) {
          expect(pasta.arquivos, contains('cota-auto-2027-01-$d.finbackup'));
        }
      },
    );

    test('pasta sem acesso mostra o erro e tenta de novo', () async {
      await iniciar();
      await e.ligarBackupDiario(pasta.escolhida!, 'senha-forte');
      pasta.falha = true;
      agora = DateTime(2027, 1, 6, 8);
      expect(await e.fazerBackupDiario(), isFalse);
      expect(e.backupDiario?.erro, contains('Escolha a pasta de novo'));
      pasta.falha = false;
      expect(await e.fazerBackupDiario(), isTrue);
      expect(e.backupDiario?.erro, isNull);
    });

    test('trocar a pasta devolve o acesso à antiga', () async {
      await iniciar();
      await e.ligarBackupDiario(pasta.escolhida!, 'senha-forte');
      await e.ligarBackupDiario((uri: 'content://outra', nome: 'Drive'), 's2');
      expect(pasta.liberadas, ['content://pasta']);
      expect(e.backupDiario?.pasta, 'Drive');
    });

    test('dois ao mesmo tempo gravam uma vez; forçar espera', () async {
      await iniciar();
      await e.ligarBackupDiario(pasta.escolhida!, 'senha-forte');
      agora = DateTime(2027, 1, 6, 8);
      final r = await Future.wait([
        e.fazerBackupDiario(),
        e.fazerBackupDiario(),
        e.fazerBackupDiario(forcar: true),
      ]);
      expect(r, [true, false, true]);
    });

    test('desligar apaga a senha e para os backups', () async {
      await iniciar();
      await e.ligarBackupDiario(pasta.escolhida!, 'senha-forte');
      await e.desligarBackupDiario();
      expect(cofre.dados['backup.senha'], '');
      expect(pasta.liberadas, ['content://pasta']);
      expect(e.backupDiario, isNull);
      agora = DateTime(2027, 1, 6, 8);
      expect(await e.fazerBackupDiario(), isFalse);
    });
  });

  testWidgets('ligar no primeiro uso e seguir', (t) async {
    await t.runAsync(() async {
      pasta = PastaFalsa();
      e = await estadoVazio(pasta: pasta);
    });
    await abrir(t, e);
    await tocar(t, find.byKey(const ValueKey('comecar')));
    await tocar(t, find.byKey(const ValueKey('backup-agora')));
    await t.enterText(find.byKey(const ValueKey('senha')), 'senha-forte');
    await t.enterText(
      find.byKey(const ValueKey('senha-repetida')),
      'senha-forte',
    );
    await t.pump();
    await tocar(t, find.text('Continuar'));
    for (var i = 0; i < 50 && e.backupDiario == null; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
    }
    await assentar(t);
    expect(e.backupDiario, isNotNull);
    expect(find.text('Como você vai usar?'), findsOneWidget);
  });

  testWidgets('ligar pelo Mais', (t) async {
    await t.runAsync(() async {
      pasta = PastaFalsa();
      e = await novoEstado(pasta: pasta);
    });
    await abrir(t, e);
    await tocar(t, find.text('Mais').last);
    await t.scrollUntilVisible(
      find.text('Backup automático'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await t.drag(find.byType(Scrollable).first, const Offset(0, -200));
    await t.pumpAndSettle();
    expect(find.textContaining('Desligado'), findsOneWidget);
    await tocar(t, find.text('Backup automático'));
    await t.enterText(find.byKey(const ValueKey('senha')), 'senha-forte');
    await t.enterText(
      find.byKey(const ValueKey('senha-repetida')),
      'senha-forte',
    );
    await t.pump();
    await tocar(t, find.text('Continuar'));
    for (var i = 0; i < 50 && e.backupDiario == null; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
    }
    await assentar(t);
    expect(pasta.arquivos.keys, ['cota-auto-2027-01-05.finbackup']);
    expect(find.textContaining('Todo dia em Backups'), findsOneWidget);
  });

  test('quando foi e resumo com erro', () async {
    await iniciar();
    expect(quandoFoi(DateTime(2027, 1, 5, 7, 3), agora), 'hoje às 07:03');
    expect(quandoFoi(DateTime(2027, 1, 4, 22), agora), '04/01 às 22:00');
    expect(resumoDoBackupDiario(e), contains('Desligado'));
    await e.ligarBackupDiario(pasta.escolhida!, 'senha-forte');
    expect(
      resumoDoBackupDiario(e),
      'Todo dia em Backups · último hoje às 09:00',
    );
    pasta.falha = true;
    await e.fazerBackupDiario(forcar: true);
    expect(resumoDoBackupDiario(e), contains('Escolha a pasta de novo'));
  });

  testWidgets('falha mostra a faixa no Mês e desligar pela folha', (t) async {
    await t.runAsync(() async {
      pasta = PastaFalsa()..falha = true;
      cofre = CofreFalso();
      e = await novoEstado(pasta: pasta, cofre: cofre);
      await e.ligarBackupDiario(pasta.escolhida!, 'senha-forte');
    });
    await abrir(t, e);
    expect(find.byKey(const ValueKey('aviso-backup')), findsOneWidget);
    await tocar(t, find.text('Ver'));
    await tocar(t, find.byKey(const ValueKey('backup-diario-desligar')));
    for (var i = 0; i < 50 && e.backupDiario != null; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
    }
    await assentar(t);
    expect(e.backupDiario, isNull);
    expect(find.byKey(const ValueKey('aviso-backup')), findsNothing);
  });

  testWidgets('cancelar a pasta não liga nada', (t) async {
    await t.runAsync(() async {
      pasta = PastaFalsa()..escolhida = null;
      e = await novoEstado(pasta: pasta);
    });
    await abrir(t, e);
    await tocar(t, find.text('Mais').last);
    await t.scrollUntilVisible(
      find.text('Backup automático'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await t.drag(find.byType(Scrollable).first, const Offset(0, -200));
    await t.pumpAndSettle();
    await tocar(t, find.text('Backup automático'));
    expect(find.text('Senha do backup'), findsNothing);
    expect(e.backupDiario, isNull);
  });
}
