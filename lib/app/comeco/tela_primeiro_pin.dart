import 'package:flutter/material.dart';

import '../seguranca/cadeado.dart';
import '../seguranca/tela_pin.dart';
import 'passo.dart';

/// Último passo do primeiro uso: PIN e biometria.
class TelaPrimeiroPin extends StatefulWidget {
  const TelaPrimeiroPin({super.key, required this.cadeado});

  final Cadeado cadeado;

  @override
  State<TelaPrimeiroPin> createState() => _TelaPrimeiroPinState();
}

class _TelaPrimeiroPinState extends State<TelaPrimeiroPin> {
  bool _temBiometria = false;
  bool _usar = false;

  @override
  void initState() {
    super.initState();
    widget.cadeado.biometria.disponivel().then((d) {
      if (mounted) setState(() => _temBiometria = _usar = d);
    });
  }

  @override
  Widget build(BuildContext context) => Passo(
    numero: totalDePassos,
    titulo: 'Proteja o acesso',
    botoes: const [],
    filhos: [
      const SizedBox(height: 16),
      CriarPin(
        aoCriar: (pin) async {
          await widget.cadeado.ligarBiometria(_usar);
          await widget.cadeado.criarPin(pin);
        },
      ),
      if (_temBiometria)
        CheckboxListTile(
          title: const Text('Usar biometria'),
          value: _usar,
          onChanged: (v) => setState(() => _usar = v ?? false),
        ),
    ],
  );
}
