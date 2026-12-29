import 'package:flutter/material.dart';

import '../tema.dart';
import 'cadeado.dart';

/// Teclado próprio: funciona acima do Navigator, sem Overlay.
class TecladoPin extends StatelessWidget {
  const TecladoPin({super.key, required this.pin, required this.aoMudar});

  final String pin;
  final ValueChanged<String>? aoMudar;

  static const maximo = 8;

  @override
  Widget build(BuildContext context) {
    final mudar = aoMudar;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          pin.isEmpty ? '····' : '●' * pin.length,
          semanticsLabel: '${pin.length} dígitos',
          style: const TextStyle(fontSize: 28, letterSpacing: 6),
        ),
        const SizedBox(height: 16),
        for (final linha in const [
          ['1', '2', '3'],
          ['4', '5', '6'],
          ['7', '8', '9'],
          ['', '0', '⌫'],
        ])
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final t in linha)
                SizedBox(
                  width: 88,
                  height: 64,
                  child: t.isEmpty
                      ? null
                      : TextButton(
                          key: ValueKey('tecla-$t'),
                          onPressed: mudar == null
                              ? null
                              : () => _tocar(t, mudar),
                          child: Text(
                            t,
                            semanticsLabel: t == '⌫' ? 'Apagar' : t,
                            style: const TextStyle(fontSize: 24),
                          ),
                        ),
                ),
            ],
          ),
      ],
    );
  }

  void _tocar(String t, ValueChanged<String> mudar) {
    if (t == '⌫') {
      if (pin.isNotEmpty) mudar(pin.substring(0, pin.length - 1));
    } else if (pin.length < maximo) {
      mudar(pin + t);
    }
  }
}

class TelaDesbloqueio extends StatefulWidget {
  const TelaDesbloqueio({super.key, required this.cadeado});

  final Cadeado cadeado;

  @override
  State<TelaDesbloqueio> createState() => _TelaDesbloqueioState();
}

class _TelaDesbloqueioState extends State<TelaDesbloqueio> {
  String _pin = '';
  String _aviso = '';
  bool _ocupado = false;

  @override
  void initState() {
    super.initState();
    widget.cadeado.abrirComBiometria();
  }

  Future<void> _entrar() async {
    setState(() => _ocupado = true);
    var abriu = false;
    var aviso = 'Não consegui conferir o PIN. Tente de novo.';
    try {
      abriu = await widget.cadeado.abrirComPin(_pin);
      aviso = await widget.cadeado.avisoDeErro();
    } on Exception catch (e) {
      debugPrint('PIN não conferido: ${e.runtimeType}');
    }
    if (!mounted || abriu) return;
    setState(() {
      _ocupado = false;
      _pin = '';
      _aviso = aviso;
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          child: Column(
            children: [
              Text('Cota', style: display(32)),
              const Text('Digite seu PIN'),
              const SizedBox(height: 16),
              TecladoPin(
                pin: _pin,
                aoMudar: _ocupado
                    ? null
                    : (p) => setState(() {
                        _pin = p;
                        _aviso = '';
                      }),
              ),
              Text(_aviso, style: TextStyle(color: context.paleta.alerta)),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: _pin.length >= 4 && !_ocupado ? _entrar : null,
                child: const Text('Entrar'),
              ),
              if (widget.cadeado.biometriaLigada)
                TextButton(
                  onPressed: widget.cadeado.abrirComBiometria,
                  child: const Text('Usar biometria'),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Pede o PIN novo duas vezes e chama [aoCriar].
class CriarPin extends StatefulWidget {
  const CriarPin({super.key, required this.aoCriar});

  final Future<void> Function(String pin) aoCriar;

  @override
  State<CriarPin> createState() => _CriarPinState();
}

class _CriarPinState extends State<CriarPin> {
  String _pin = '';
  String? _primeiro;
  String _aviso = '';
  bool _ocupado = false;

  Future<void> _continuar() async {
    if (_primeiro == null) {
      setState(() {
        _primeiro = _pin;
        _pin = '';
      });
    } else if (_primeiro != _pin) {
      setState(() {
        _primeiro = null;
        _pin = '';
        _aviso = 'Os PINs não são iguais. Comece de novo.';
      });
    } else {
      setState(() => _ocupado = true);
      try {
        await widget.aoCriar(_pin);
      } finally {
        if (mounted) setState(() => _ocupado = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(_primeiro == null ? 'Crie um PIN de 4 a 8 dígitos' : 'Repita o PIN'),
      const SizedBox(height: 16),
      TecladoPin(
        pin: _pin,
        aoMudar: _ocupado
            ? null
            : (p) => setState(() {
                _pin = p;
                _aviso = '';
              }),
      ),
      Text(_aviso, style: TextStyle(color: context.paleta.alerta)),
      const SizedBox(height: 8),
      FilledButton(
        onPressed: _pin.length >= 4 && !_ocupado ? _continuar : null,
        child: const Text('Continuar'),
      ),
    ],
  );
}
