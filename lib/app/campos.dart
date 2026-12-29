import 'package:flutter/material.dart';

import '../domain/dinheiro.dart';
import 'formato.dart';

String textoValor(Centavos? v) =>
    v == null || v == 0 ? '' : formatarReais(v, comSimbolo: false);

/// Vazio vale zero; texto que não é dinheiro devolve null.
Centavos? valorOuZero(String texto) =>
    texto.trim().isEmpty ? 0 : lerReais(texto);

class CampoValor extends StatelessWidget {
  const CampoValor({
    super.key,
    required this.controle,
    required this.rotulo,
    this.aoMudar,
  });

  final TextEditingController controle;
  final String rotulo;
  final VoidCallback? aoMudar;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: TextField(
      controller: controle,
      obscureText: ocultarValores,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(
        labelText: rotulo,
        prefixText: r'R$ ',
        errorText: valorOuZero(controle.text) == null ? 'Valor inválido' : null,
      ),
      onChanged: (_) => aoMudar?.call(),
    ),
  );
}

Future<bool> confirmar(
  BuildContext context,
  String pergunta, {
  String acao = 'Excluir',
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        content: Text(pergunta),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(acao),
          ),
        ],
      ),
    ) ??
    false;
