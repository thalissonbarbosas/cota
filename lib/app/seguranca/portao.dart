import 'package:flutter/material.dart';

import 'cadeado.dart';
import 'tela_pin.dart';

/// Cobre o app inteiro, rotas e folhas abertas, enquanto estiver bloqueado.
class Portao extends StatefulWidget {
  const Portao({super.key, required this.cadeado, required this.child});

  final Cadeado cadeado;
  final Widget child;

  @override
  State<Portao> createState() => _PortaoState();
}

class _PortaoState extends State<Portao> {
  late final AppLifecycleListener _ciclo;
  late bool _jaAbriu = !widget.cadeado.bloqueado;

  @override
  void initState() {
    super.initState();
    _ciclo = AppLifecycleListener(
      onHide: widget.cadeado.saiu,
      onPause: widget.cadeado.saiu,
      onShow: widget.cadeado.voltou,
      onResume: widget.cadeado.voltou,
    );
  }

  @override
  void dispose() {
    _ciclo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.cadeado,
    builder: (context, _) {
      final bloqueado = widget.cadeado.bloqueado;
      final escondido = bloqueado || widget.cadeado.verificando;
      if (!bloqueado) _jaAbriu = true;
      return Stack(
        children: [
          if (_jaAbriu)
            Offstage(
              offstage: escondido,
              child: ExcludeFocus(excluding: bloqueado, child: widget.child),
            ),
          if (bloqueado) TelaDesbloqueio(cadeado: widget.cadeado),
        ],
      );
    },
  );
}

/// Registrado antes do Navigator: com o app bloqueado, o "voltar" não mexe
/// nas telas de baixo.
class VoltarBloqueado extends StatefulWidget {
  const VoltarBloqueado({
    super.key,
    required this.cadeado,
    required this.child,
  });

  final Cadeado cadeado;
  final Widget child;

  @override
  State<VoltarBloqueado> createState() => _VoltarBloqueadoState();
}

class _VoltarBloqueadoState extends State<VoltarBloqueado>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Future<bool> didPopRoute() async => widget.cadeado.bloqueado;

  @override
  Widget build(BuildContext context) => widget.child;
}
