/// Quantos backups automáticos ficam na pasta.
const backupsGuardados = 7;

final _nomeDoDiario = RegExp(r'^cota-auto-\d{4}-\d{2}-\d{2}\.finbackup$');

/// O arquivo do backup automático de [dia].
String nomeDoBackupDiario(DateTime dia) =>
    'cota-auto-${dia.toIso8601String().substring(0, 10)}.finbackup';

/// Faz o backup do dia quando o último não foi hoje (ou o relógio voltou).
bool precisaDoBackupDiario(DateTime? ultimo, DateTime agora) =>
    ultimo == null ||
    agora.isBefore(ultimo) ||
    DateTime(agora.year, agora.month, agora.day) !=
        DateTime(ultimo.year, ultimo.month, ultimo.day);

/// Os backups automáticos além dos [manter] mais novos até [hoje]. O de
/// hoje nunca sai; datas depois de hoje (relógio adiantado) não contam nem
/// saem; outros arquivos da pasta nunca entram.
List<String> backupsParaApagar(
  Iterable<String> nomes,
  DateTime hoje, {
  int manter = backupsGuardados,
}) {
  final limite = nomeDoBackupDiario(hoje);
  final diarios =
      nomes
          .where((n) => _nomeDoDiario.hasMatch(n) && n.compareTo(limite) <= 0)
          .toSet()
          .toList()
        ..sort((a, b) => b.compareTo(a));
  return diarios.skip(manter).where((n) => n != limite).toList();
}

/// Nome que pode ser gravado ou apagado na pasta.
bool eBackupDiario(String nome) => _nomeDoDiario.hasMatch(nome);
