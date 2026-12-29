import 'package:flutter/material.dart';

import '../../domain/calculos.dart';
import '../../domain/dinheiro.dart';
import '../../domain/modelos.dart';
import '../formato.dart';

/// Proporção de um item dividido, com atalhos e porcentagens livres.
class EditorDivisao extends StatefulWidget {
  const EditorDivisao({
    super.key,
    required this.pessoas,
    required this.valor,
    required this.divisao,
    required this.aoMudar,
  });

  final List<Membro> pessoas;
  final Centavos valor;
  final Map<String, int> divisao;
  final void Function(Map<String, int> divisao, bool valida) aoMudar;

  @override
  State<EditorDivisao> createState() => _EditorDivisaoState();
}

class _EditorDivisaoState extends State<EditorDivisao> {
  late final Map<String, TextEditingController> _campos = {
    for (final p in widget.pessoas)
      p.id: TextEditingController(
        text: '${percentual(widget.divisao[p.id] ?? 0, _soma)}',
      ),
  };
  late bool _livre = _atalhoAtual == null;

  int get _soma => widget.divisao.values.fold(0, (s, v) => s + v);

  List<(String, List<int>)> get _atalhos => [
    if (widget.pessoas.length == 2) ...const [
      ('50 / 50', [5000, 5000]),
      ('60 / 40', [6000, 4000]),
      ('70 / 30', [7000, 3000]),
    ] else
      ('Igual', divisaoIgual(widget.pessoas.map((p) => p.id)).values.toList()),
  ];

  String? get _atalhoAtual {
    for (final (nome, pesos) in _atalhos) {
      if (widget.pessoas.indexed.every(
        (p) => widget.divisao[p.$2.id] == pesos[p.$1],
      )) {
        return nome;
      }
    }
    return null;
  }

  @override
  void dispose() {
    for (final c in _campos.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _aplicarCampos() {
    final pesos = {
      for (final c in _campos.entries)
        c.key: (int.tryParse(c.value.text) ?? -1) * 100,
    };
    final valida =
        pesos.values.every((p) => p >= 0) &&
        pesos.values.fold(0, (s, p) => s + p) == 10000;
    widget.aoMudar(pesos, valida);
  }

  @override
  Widget build(BuildContext context) {
    final partes = dividir(widget.valor, widget.divisao);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final (nome, pesos) in _atalhos)
              ChoiceChip(
                label: Text(nome),
                selected: !_livre && _atalhoAtual == nome,
                onSelected: (_) {
                  setState(() => _livre = false);
                  for (final (i, p) in widget.pessoas.indexed) {
                    _campos[p.id]!.text = '${percentual(pesos[i], 10000)}';
                  }
                  widget.aoMudar({
                    for (final (i, p) in widget.pessoas.indexed) p.id: pesos[i],
                  }, true);
                },
              ),
            ChoiceChip(
              label: const Text('Outro'),
              selected: _livre,
              onSelected: (_) => setState(() => _livre = true),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_livre)
          Row(
            spacing: 8,
            children: [
              for (final p in widget.pessoas)
                Expanded(
                  child: TextField(
                    key: ValueKey('pct-${p.id}'),
                    controller: _campos[p.id],
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: p.nome,
                      suffixText: '%',
                    ),
                    onChanged: (_) => _aplicarCampos(),
                  ),
                ),
            ],
          ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 16,
          children: [
            for (final p in widget.pessoas)
              Text('${p.nome} ${curto(partes[p.id] ?? 0)}'),
          ],
        ),
      ],
    );
  }
}
