import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

class AcaoDeslize {
  const AcaoDeslize(this.nome, this.cor, this.aoTocar, {this.icone});

  final String nome;
  final IconData? icone;
  final Color cor;
  final VoidCallback aoTocar;
}

/// Linha que desliza para a esquerda e mostra as ações.
class Deslizavel extends StatefulWidget {
  const Deslizavel({super.key, required this.acoes, required this.child});

  final List<AcaoDeslize> acoes;
  final Widget child;

  @override
  State<Deslizavel> createState() => _DeslizavelState();
}

class _DeslizavelState extends State<Deslizavel> {
  static const _largura = 72.0;
  double _deslocado = 0;

  double get _maximo => widget.acoes.length * _largura;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      customSemanticsActions: {
        for (final a in widget.acoes)
          CustomSemanticsAction(label: a.nome): a.aoTocar,
      },
      child: Stack(
        children: [
          if (_deslocado > 0)
            Positioned.fill(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  for (final a in widget.acoes)
                    SizedBox(
                      width: _largura,
                      height: double.infinity,
                      child: TextButton(
                        style: TextButton.styleFrom(
                          backgroundColor: a.cor,
                          foregroundColor: Colors.white,
                          padding: EdgeInsets.zero,
                          shape: const RoundedRectangleBorder(),
                        ),
                        onPressed: () {
                          setState(() => _deslocado = 0);
                          a.aoTocar();
                        },
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          spacing: 2,
                          children: [
                            if (a.icone case final i?) Icon(i, size: 20),
                            Text(a.nome, style: const TextStyle(fontSize: 12)),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          RawGestureDetector(
            gestures: {
              _ArrastoParaEsquerda:
                  GestureRecognizerFactoryWithHandlers<_ArrastoParaEsquerda>(
                    () => _ArrastoParaEsquerda(),
                    (r) {
                      r.aberto = () => _deslocado > 0;
                      r.onUpdate = (d) => setState(
                        () => _deslocado = (_deslocado - d.delta.dx)
                            .clamp(0, _maximo)
                            .toDouble(),
                      );
                      r.onEnd = (_) => setState(
                        () =>
                            _deslocado = _deslocado > _maximo / 3 ? _maximo : 0,
                      );
                    },
                  ),
            },
            child: Transform.translate(
              offset: Offset(-_deslocado, 0),
              child: widget.child,
            ),
          ),
        ],
      ),
    );
  }
}

/// Só abre arrastando para a esquerda; para a direita, as abas do mês passam.
class _ArrastoParaEsquerda extends HorizontalDragGestureRecognizer {
  bool Function() aberto = () => false;
  bool _decidido = false;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    _decidido = false;
    super.addAllowedPointer(event);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (!_decidido && event is PointerMoveEvent && event.delta.dx != 0) {
      _decidido = true;
      if (event.delta.dx > 0 && !aberto()) {
        resolve(GestureDisposition.rejected);
        stopTrackingPointer(event.pointer);
        return;
      }
    }
    super.handleEvent(event);
  }
}
