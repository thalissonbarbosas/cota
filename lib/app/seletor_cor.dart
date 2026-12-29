import 'package:flutter/material.dart';

import 'mais/form_membro.dart';
import 'tema.dart';

/// A cor ARGB como "#RRGGBB".
String hexDaCor(int cor) =>
    '#${(cor & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

/// Grade de cores para escolher, mais uma livre no seletor de cor; a
/// escolhida leva um visto. [cor] null deixa nenhuma marcada.
class SeletorDeCor extends StatelessWidget {
  const SeletorDeCor({super.key, required this.cor, required this.aoEscolher});

  final int? cor;
  final ValueChanged<int> aoEscolher;

  Widget _quadrado({
    required Color fundo,
    required Widget? filho,
    required VoidCallback aoTocar,
    Key? chave,
    BoxBorder? borda,
    String? rotulo,
  }) => Semantics(
    label: rotulo,
    button: rotulo != null,
    child: Material(
      key: chave,
      color: fundo,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(raioLeve),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: aoTocar,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            border: borda,
            borderRadius: BorderRadius.circular(raioLeve),
          ),
          alignment: Alignment.center,
          child: filho,
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final p = context.paleta;
    final atual = cor;
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final (i, c) in {...coresDeMembro, ?atual}.indexed)
          Semantics(
            label: 'Cor ${i + 1}',
            selected: c == cor,
            button: true,
            child: _quadrado(
              fundo: Color(c),
              aoTocar: () => aoEscolher(c),
              filho: c == cor
                  ? Icon(Icons.check, color: sobre(Color(c)), size: 22)
                  : null,
            ),
          ),
        Tooltip(
          message: 'Outra cor',
          excludeFromSemantics: true,
          child: _quadrado(
            chave: const ValueKey('cor-livre'),
            rotulo: 'Escolher outra cor',
            fundo: p.campo,
            borda: Border.all(color: p.trilho),
            aoTocar: () async {
              final escolhida = await escolherCorLivre(context, cor);
              if (escolhida != null) aoEscolher(escolhida);
            },
            filho: Container(
              width: 24,
              height: 24,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: SweepGradient(colors: _arcoIris),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

const _arcoIris = [
  Color(0xFFFF0000),
  Color(0xFFFFFF00),
  Color(0xFF00FF00),
  Color(0xFF00FFFF),
  Color(0xFF0000FF),
  Color(0xFFFF00FF),
  Color(0xFFFF0000),
];

/// Abre o seletor livre (tom, saturação e brilho) e devolve a cor ARGB, ou
/// null se cancelar.
Future<int?> escolherCorLivre(BuildContext context, int? atual) =>
    showDialog<int>(
      context: context,
      builder: (_) => _DialogoCor(inicial: Color(atual ?? 0xFF6BD3F3)),
    );

class _DialogoCor extends StatefulWidget {
  const _DialogoCor({required this.inicial});

  final Color inicial;

  @override
  State<_DialogoCor> createState() => _DialogoCorState();
}

class _DialogoCorState extends State<_DialogoCor> {
  late HSVColor _hsv = HSVColor.fromColor(widget.inicial);

  void _noQuadro(Offset ponto, Size tamanho) => setState(() {
    _hsv = _hsv
        .withSaturation((ponto.dx / tamanho.width).clamp(0, 1))
        .withValue(1 - (ponto.dy / tamanho.height).clamp(0, 1));
  });

  void _naBarra(Offset ponto, double largura) => setState(() {
    _hsv = _hsv.withHue((ponto.dx / largura).clamp(0, 1) * 359.9);
  });

  @override
  Widget build(BuildContext context) {
    final p = context.paleta;
    final cor = _hsv.toColor();
    final puro = HSVColor.fromAHSV(1, _hsv.hue, 1, 1).toColor();
    return AlertDialog(
      title: const Text('Escolher cor'),
      content: SizedBox(
        width: 280,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 16,
          children: [
            AspectRatio(
              aspectRatio: 1.4,
              child: LayoutBuilder(
                builder: (_, l) {
                  final t = Size(l.maxWidth, l.maxHeight);
                  return GestureDetector(
                    key: const ValueKey('quadro-cor'),
                    behavior: HitTestBehavior.opaque,
                    onPanDown: (d) => _noQuadro(d.localPosition, t),
                    onTapDown: (d) => _noQuadro(d.localPosition, t),
                    onPanUpdate: (d) => _noQuadro(d.localPosition, t),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned.fill(
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(raioCartao),
                              gradient: LinearGradient(
                                colors: [Colors.white, puro],
                              ),
                            ),
                            foregroundDecoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(raioCartao),
                              gradient: const LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [Colors.transparent, Colors.black],
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          left: _hsv.saturation * t.width - 11,
                          top: (1 - _hsv.value) * t.height - 11,
                          child: _Marcador(cor: cor),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            SizedBox(
              height: 24,
              child: LayoutBuilder(
                builder: (_, l) => GestureDetector(
                  key: const ValueKey('barra-tom'),
                  behavior: HitTestBehavior.opaque,
                  onPanDown: (d) => _naBarra(d.localPosition, l.maxWidth),
                  onTapDown: (d) => _naBarra(d.localPosition, l.maxWidth),
                  onPanUpdate: (d) => _naBarra(d.localPosition, l.maxWidth),
                  child: Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.centerLeft,
                    children: [
                      Container(
                        height: 14,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(7),
                          gradient: const LinearGradient(colors: _arcoIris),
                        ),
                      ),
                      Positioned(
                        left: _hsv.hue / 360 * l.maxWidth - 11,
                        child: _Marcador(cor: puro),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Row(
              spacing: 12,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: cor,
                    borderRadius: BorderRadius.circular(raioLeve),
                    border: Border.all(color: p.trilho),
                  ),
                ),
                Text(
                  hexDaCor(cor.toARGB32()),
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: p.secundario,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          key: const ValueKey('usar-cor'),
          onPressed: () => Navigator.pop(context, cor.toARGB32()),
          child: const Text('Usar'),
        ),
      ],
    );
  }
}

/// A bolinha de borda branca que marca o ponto escolhido.
class _Marcador extends StatelessWidget {
  const _Marcador({required this.cor});

  final Color cor;

  @override
  Widget build(BuildContext context) => Container(
    width: 22,
    height: 22,
    decoration: BoxDecoration(
      color: cor,
      shape: BoxShape.circle,
      border: Border.all(color: Colors.white, width: 3),
      boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 4)],
    ),
  );
}

/// Liga ou desliga o degradê de um item (meta, plano ou cartão).
class ChaveDoDegrade extends StatelessWidget {
  const ChaveDoDegrade({
    super.key,
    required this.ligado,
    required this.aoMudar,
  });

  final bool ligado;
  final ValueChanged<bool> aoMudar;

  @override
  Widget build(BuildContext context) => SwitchListTile(
    key: const ValueKey('degrade'),
    contentPadding: EdgeInsets.zero,
    title: const Text('Efeito degradê'),
    subtitle: degradeGeral
        ? null
        : Text(
            'Desligado para todo o app em Mais → Aparência',
            style: context.pequeno,
          ),
    value: ligado,
    onChanged: aoMudar,
  );
}
