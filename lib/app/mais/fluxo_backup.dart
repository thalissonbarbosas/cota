import 'package:flutter/material.dart';

import '../../data/backup.dart';
import '../estado.dart';

const tamanhoMinimoDaSenha = 8;

/// Pede a senha; com [confirmarSenha], pede duas vezes.
Future<String?> pedirSenha(
  BuildContext context, {
  required bool confirmarSenha,
}) => showDialog<String>(
  context: context,
  builder: (_) => _DialogoSenha(confirmarSenha: confirmarSenha),
);

class _DialogoSenha extends StatefulWidget {
  const _DialogoSenha({required this.confirmarSenha});

  final bool confirmarSenha;

  @override
  State<_DialogoSenha> createState() => _DialogoSenhaState();
}

class _DialogoSenhaState extends State<_DialogoSenha> {
  final _senha = TextEditingController();
  final _repetida = TextEditingController();

  @override
  void dispose() {
    _senha.dispose();
    _repetida.dispose();
    super.dispose();
  }

  bool get _valida => widget.confirmarSenha
      ? _senha.text.length >= tamanhoMinimoDaSenha &&
            _senha.text == _repetida.text
      : _senha.text.isNotEmpty;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Senha do backup'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 12,
      children: [
        TextField(
          key: const ValueKey('senha'),
          controller: _senha,
          obscureText: true,
          decoration: InputDecoration(
            labelText: 'Senha',
            helperText: widget.confirmarSenha
                ? 'Mínimo de $tamanhoMinimoDaSenha caracteres. '
                      'Sem ela o arquivo não abre.'
                : null,
            helperMaxLines: 2,
          ),
          onChanged: (_) => setState(() {}),
        ),
        if (widget.confirmarSenha)
          TextField(
            key: const ValueKey('senha-repetida'),
            controller: _repetida,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'Repita a senha'),
            onChanged: (_) => setState(() {}),
          ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      FilledButton(
        onPressed: _valida ? () => Navigator.pop(context, _senha.text) : null,
        child: const Text('Continuar'),
      ),
    ],
  );
}

Future<void> exportarBackup(BuildContext context, AppEstado e) async {
  final senha = await pedirSenha(context, confirmarSenha: true);
  if (senha == null) return;
  final bytes = await criarBackup(e.db, senha);
  final hoje = e.agora().toIso8601String().substring(0, 10);
  await e.arquivos.compartilhar('cota-$hoje.finbackup', bytes);
}

/// Devolve true se restaurou. Lança [BackupInvalido] quando não dá.
Future<bool> restaurarComSenha(BuildContext context, AppEstado e) async {
  final bytes = await e.arquivos.escolher();
  if (bytes == null || !context.mounted) return false;
  final senha = await pedirSenha(context, confirmarSenha: false);
  if (senha == null) return false;
  await restaurarBackup(e.db, bytes, senha);
  await e.recarregar();
  return true;
}
