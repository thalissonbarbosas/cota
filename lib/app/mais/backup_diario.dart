import 'dart:async';

import 'package:flutter/material.dart';

import '../estado.dart';
import '../pasta_de_backup.dart';
import '../tema.dart';
import 'fluxo_backup.dart';

/// Faz o backup do dia ao abrir o app e ao voltar para ele.
class BackupAoAbrir extends StatefulWidget {
  const BackupAoAbrir({super.key, required this.estado, required this.child});

  final AppEstado estado;
  final Widget child;

  @override
  State<BackupAoAbrir> createState() => _BackupAoAbrirState();
}

class _BackupAoAbrirState extends State<BackupAoAbrir>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _fazer();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState estado) {
    if (estado == AppLifecycleState.resumed) _fazer();
  }

  void _fazer() => unawaited(widget.estado.fazerBackupDiario());

  @override
  Widget build(BuildContext context) => widget.child;
}

/// "hoje às 14:02" ou "12/12 às 09:30".
String quandoFoi(DateTime d, DateTime agora) {
  String dois(int n) => n.toString().padLeft(2, '0');
  final hora = '${dois(d.hour)}:${dois(d.minute)}';
  final mesmoDia =
      d.year == agora.year && d.month == agora.month && d.day == agora.day;
  return mesmoDia
      ? 'hoje às $hora'
      : '${dois(d.day)}/${dois(d.month)} às $hora';
}

/// O que a opção "Backup automático" mostra embaixo do título.
String resumoDoBackupDiario(AppEstado e) {
  final b = e.backupDiario;
  if (b == null) return 'Desligado. Um por dia numa pasta sua, com senha.';
  if (b.erro case final erro?) return erro;
  final ultimo = b.ultimo;
  return [
    'Todo dia em ${b.pasta}',
    if (ultimo != null) 'último ${quandoFoi(ultimo, e.agora())}',
  ].join(' · ');
}

Future<void> abrirBackupDiario(BuildContext context, AppEstado e) async {
  if (e.backupDiario == null) return _ligar(context, e);
  final escolha = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (c) => FolhaDeBaixo(
      titulo: 'Backup automático',
      filhos: [
        Text(
          'Ao abrir o app, um backup por dia vai para ${e.backupDiario!.pasta}, '
          'com a senha que você escolheu. Ficam os últimos 7. Para restaurar, '
          'use Restaurar backup e escolha um arquivo cota-auto.',
          style: c.pequeno,
        ),
        for (final (chave, icone, texto) in const [
          ('agora', Icons.backup_outlined, 'Fazer agora'),
          ('trocar', Icons.drive_file_move_outline, 'Trocar pasta ou senha'),
          ('desligar', Icons.cloud_off_outlined, 'Desligar'),
        ])
          ListTile(
            key: ValueKey('backup-diario-$chave'),
            contentPadding: EdgeInsets.zero,
            leading: Icon(icone),
            title: Text(texto),
            onTap: () => Navigator.pop(c, chave),
          ),
      ],
    ),
  );
  if (!context.mounted) return;
  switch (escolha) {
    case 'agora':
      final ok = await e.fazerBackupDiario(forcar: true);
      if (context.mounted) _avisar(context, ok ? 'Backup feito.' : null);
    case 'trocar':
      await _ligar(context, e);
    case 'desligar':
      await e.desligarBackupDiario();
  }
}

Future<void> _ligar(BuildContext context, AppEstado e) async {
  final Pasta? p;
  try {
    p = await e.pasta.escolher();
  } on Exception catch (erro) {
    debugPrint('Escolher pasta: ${erro.runtimeType}');
    if (context.mounted) _avisar(context, null);
    return;
  }
  if (p == null || !context.mounted) return;
  final senha = await pedirSenha(context, confirmarSenha: true);
  if (senha == null) return;
  await e.ligarBackupDiario(p, senha);
  if (context.mounted) {
    _avisar(
      context,
      e.backupDiario?.erro == null ? 'Backup automático ligado.' : null,
    );
  }
}

void _avisar(BuildContext context, String? texto) =>
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          texto ?? 'Não consegui gravar na pasta. Escolha de novo.',
        ),
      ),
    );

/// Faixa no Mês quando o backup automático falhou.
class AvisoDeBackup extends StatelessWidget {
  const AvisoDeBackup({super.key});

  @override
  Widget build(BuildContext context) {
    final e = Escopo.de(context);
    final p = context.paleta;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Material(
        key: const ValueKey('aviso-backup'),
        color: p.suave,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
          child: Row(
            spacing: 8,
            children: [
              Icon(Icons.cloud_off_outlined, color: p.sobreSuave),
              Expanded(
                child: Text(
                  'O backup automático falhou',
                  style: TextStyle(
                    color: p.sobreSuave,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              TextButton(
                onPressed: () => abrirBackupDiario(context, e),
                child: const Text('Ver'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
