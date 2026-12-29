import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'tema.dart';

/// O círculo de marcar das listas: área de toque de 48 px, toque de novo
/// desmarca. Sem [onChanged], fica travado.
class CirculoDeCheck extends StatelessWidget {
  const CirculoDeCheck({
    super.key,
    required this.value,
    required this.onChanged,
    this.cor,
    this.tracejado = false,
    this.rotulo,
  });

  final bool value;
  final VoidCallback? onChanged;
  final Color? cor;

  /// Aporte pulado: contorno claro, sem marca.
  final bool tracejado;

  /// O que o leitor de tela diz: o nome do item.
  final String? rotulo;

  @override
  Widget build(BuildContext context) {
    final p = context.paleta;
    final c = cor ?? Theme.of(context).colorScheme.primary;
    final ativo = onChanged != null;
    return Semantics(
      checked: value,
      enabled: ativo,
      label: rotulo,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: ativo
            ? () {
                HapticFeedback.selectionClick();
                onChanged!();
              }
            : null,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: value ? c : Colors.transparent,
                border: Border.all(
                  color: value
                      ? c
                      : tracejado || !ativo
                      ? p.trilho
                      : p.contorno,
                  width: 2,
                ),
              ),
              child: value
                  ? Icon(Icons.check_rounded, size: 18, color: sobre(c))
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}
