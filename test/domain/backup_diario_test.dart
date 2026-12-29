import 'package:cota/domain/backup_diario.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('nome do arquivo leva a data', () {
    expect(
      nomeDoBackupDiario(DateTime(2027, 3, 9, 22, 15)),
      'cota-auto-2027-03-09.finbackup',
    );
  });

  test('um por dia de calendário', () {
    final ontem = DateTime(2027, 1, 4, 23, 50);
    expect(precisaDoBackupDiario(null, DateTime(2027, 1, 5)), isTrue);
    expect(precisaDoBackupDiario(ontem, DateTime(2027, 1, 5, 0, 10)), isTrue);
    expect(
      precisaDoBackupDiario(DateTime(2027, 1, 5, 8), DateTime(2027, 1, 5, 23)),
      isFalse,
    );
    expect(
      precisaDoBackupDiario(DateTime(2027, 1, 6, 8), DateTime(2027, 1, 5, 9)),
      isTrue,
    );
  });

  test('apaga só os automáticos além dos 7 mais novos', () {
    final hoje = DateTime(2027, 1, 9, 10);
    final nomes = [
      for (var d = 1; d <= 9; d++) 'cota-auto-2027-01-0$d.finbackup',
      'cota-2027-01-01.finbackup',
      'cota-auto-2027-01-09.finbackup.tmp',
      'notas.txt',
    ];
    expect(backupsParaApagar(nomes, hoje), [
      'cota-auto-2027-01-02.finbackup',
      'cota-auto-2027-01-01.finbackup',
    ]);
    expect(backupsParaApagar(nomes.take(7), hoje), isEmpty);
  });

  test('o de hoje nunca sai e datas futuras não contam', () {
    final futuros = [
      for (var d = 10; d <= 17; d++) 'cota-auto-2027-01-$d.finbackup',
    ];
    final nomes = [...futuros, 'cota-auto-2027-01-05.finbackup'];
    expect(backupsParaApagar(nomes, DateTime(2027, 1, 5)), isEmpty);
    expect(
      backupsParaApagar(
        ['cota-auto-2027-01-05.finbackup', 'cota-auto-2027-01-04.finbackup'],
        DateTime(2027, 1, 5),
        manter: 0,
      ),
      ['cota-auto-2027-01-04.finbackup'],
    );
  });

  test('só nomes de backup automático', () {
    expect(eBackupDiario('cota-auto-2027-01-05.finbackup'), isTrue);
    expect(eBackupDiario('../cota-auto-2027-01-05.finbackup'), isFalse);
    expect(eBackupDiario('cota-auto-2027-01-05.finbackup.tmp'), isFalse);
  });
}
