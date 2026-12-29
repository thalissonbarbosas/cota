import 'dart:math';

import 'package:flutter/material.dart';

import 'tema.dart';

/// Anéis concêntricos: o primeiro por fora.
class Aneis extends StatelessWidget {
  const Aneis({
    super.key,
    required this.valores,
    required this.trilho,
    this.tamanho = 132,
    this.espessura = 11,
    this.child,
  });

  final List<(double, Color)> valores;
  final Color trilho;
  final double tamanho;
  final double espessura;
  final Widget? child;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: tamanho,
    child: CustomPaint(
      painter: _PintaAneis(valores, trilho, espessura),
      child: Center(child: child),
    ),
  );
}

class _PintaAneis extends CustomPainter {
  _PintaAneis(this.valores, this.trilho, this.espessura);

  final List<(double, Color)> valores;
  final Color trilho;
  final double espessura;

  @override
  void paint(Canvas canvas, Size size) {
    final centro = size.center(Offset.zero);
    var raio = size.shortestSide / 2 - espessura / 2;
    for (final (valor, cor) in valores) {
      final base = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = espessura
        ..color = trilho;
      canvas.drawCircle(centro, raio, base);
      final v = valor.isNaN ? 0.0 : valor.clamp(0, 1).toDouble();
      if (v > 0) {
        canvas.drawArc(
          Rect.fromCircle(center: centro, radius: raio),
          -pi / 2,
          2 * pi * v,
          false,
          base..color = cor,
        );
      }
      raio -= espessura * 1.6;
    }
  }

  @override
  bool shouldRepaint(_PintaAneis antigo) =>
      antigo.valores != valores || antigo.trilho != trilho;
}

/// Rosca dividida em fatias proporcionais.
class Rosca extends StatelessWidget {
  const Rosca({
    super.key,
    required this.fatias,
    required this.trilho,
    this.tamanho = 150,
    this.espessura = 22,
    this.child,
  });

  final List<(int, Color)> fatias;
  final Color trilho;
  final double tamanho;
  final double espessura;
  final Widget? child;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: tamanho,
    child: CustomPaint(
      painter: _PintaRosca(fatias, trilho, espessura),
      child: Center(child: child),
    ),
  );
}

class _PintaRosca extends CustomPainter {
  _PintaRosca(this.fatias, this.trilho, this.espessura);

  final List<(int, Color)> fatias;
  final Color trilho;
  final double espessura;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: size.shortestSide / 2 - espessura / 2,
    );
    final pincel = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = espessura;
    final total = fatias.fold<int>(0, (s, f) => s + max(f.$1, 0));
    if (total <= 0) {
      canvas.drawArc(rect, 0, 2 * pi, false, pincel..color = trilho);
      return;
    }
    const vao = 0.03;
    var inicio = -pi / 2;
    for (final (valor, cor) in fatias) {
      if (valor <= 0) continue;
      final angulo = 2 * pi * valor / total;
      canvas.drawArc(
        rect,
        inicio + vao / 2,
        max(angulo - vao, 0.01),
        false,
        pincel..color = cor,
      );
      inicio += angulo;
    }
  }

  @override
  bool shouldRepaint(_PintaRosca antigo) =>
      antigo.fatias != fatias || antigo.trilho != trilho;
}

/// Barras verticais simples; a última em destaque.
class Barras extends StatelessWidget {
  const Barras({
    super.key,
    required this.valores,
    required this.rotulos,
    required this.cor,
    required this.destaque,
    required this.rotuloCor,
    this.altura = 64,
    this.destacado,
  });

  final List<int> valores;
  final List<String> rotulos;
  final Color cor;
  final Color destaque;
  final Color rotuloCor;
  final double altura;

  /// A barra com [destaque]; sem ele, a última.
  final int? destacado;

  @override
  Widget build(BuildContext context) {
    final maior = valores.fold<int>(1, max);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      spacing: 8,
      children: [
        for (final (i, v) in valores.indexed)
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              spacing: 4,
              children: [
                Container(
                  height: max(2, altura * max(v, 0) / maior),
                  decoration: BoxDecoration(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(4),
                    ),
                    gradient: _brilho(
                      i == (destacado ?? valores.length - 1) ? destaque : cor,
                    ),
                  ),
                ),
                Text(
                  rotulos[i],
                  style: TextStyle(fontSize: 10, color: rotuloCor),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

LinearGradient _brilho(Color cor) => LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [degradeGeral ? clarear(cor, .1) : cor, cor],
);
