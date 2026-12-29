import 'package:flutter/material.dart';

import '../../domain/modelos.dart';
import '../seletor_cor.dart';

const coresDeMembro = [
  0xFFC6F36B, 0xFF6BD3F3, 0xFFF38B6B, 0xFFF3C96B, //
  0xFFA99CF5, 0xFFF38BC8, 0xFF6BF3B5, 0xFF7FB4F7, //
  0xFFE0E36B, 0xFFF3A36B, 0xFF8BD9C8, 0xFFD6A6F3, //
  0xFFB8C4D6, 0xFFE8B4A0, 0xFF9FE08B, //
];

/// Nome e cor de um membro. Devolve null se cancelou.
Future<Membro?> abrirFormMembro(
  BuildContext context, {
  Membro? membro,
  required int proximaCor,
  required String Function() novoId,
}) => showDialog<Membro>(
  context: context,
  builder: (_) => _FormMembro(
    membro: membro,
    cor: membro?.cor ?? proximaCor,
    novoId: novoId,
  ),
);

class _FormMembro extends StatefulWidget {
  const _FormMembro({this.membro, required this.cor, required this.novoId});

  final Membro? membro;
  final int cor;
  final String Function() novoId;

  @override
  State<_FormMembro> createState() => _FormMembroState();
}

class _FormMembroState extends State<_FormMembro> {
  late final _nome = TextEditingController(text: widget.membro?.nome);
  late int _cor = widget.cor;

  @override
  void dispose() {
    _nome.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.membro == null ? 'Novo membro' : 'Editar membro'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          key: const ValueKey('membro-nome'),
          controller: _nome,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Nome'),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 16),
        SeletorDeCor(cor: _cor, aoEscolher: (c) => setState(() => _cor = c)),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      FilledButton(
        onPressed: _nome.text.trim().isEmpty
            ? null
            : () => Navigator.pop(
                context,
                Membro(
                  id: widget.membro?.id ?? widget.novoId(),
                  nome: _nome.text.trim(),
                  cor: _cor,
                  tipo: widget.membro?.tipo ?? TipoMembro.pessoa,
                ),
              ),
        child: const Text('Salvar'),
      ),
    ],
  );
}
