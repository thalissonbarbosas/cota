import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../domain/calculos.dart';
import '../../domain/dinheiro.dart';
import '../../domain/modelos.dart';
import '../estado.dart';
import '../formato.dart';
import '../tema.dart';
import 'bancos.dart';

/// O cartão desenhado como na carteira: compacto mostra só nome e fatura;
/// completo mostra a fatura grande, o limite e os dias.
class CartaoVisual extends StatelessWidget {
  const CartaoVisual({
    super.key,
    required this.cartao,
    this.completo = true,
    this.valor,
    this.rotulo,
    this.aoTocar,
  });

  final Cartao cartao;
  final bool completo;

  /// O valor da fatura; null usa a fatura do mês aberto.
  final Centavos? valor;
  final String? rotulo;
  final VoidCallback? aoTocar;

  @override
  Widget build(BuildContext context) {
    final e = Escopo.de(context);
    final c = cartao;
    final banco = estiloDoBanco(c.banco);
    final degrade = c.degrade && degradeGeral;
    final cor = e.corDoCartao(c);
    final tinta = sobre(cor);
    final fatura = valor ?? e.faturaDe(c.id)?.valor;
    final secundario = TextStyle(color: tinta.withValues(alpha: .75));
    final titular = e.membro(c.titularId ?? '')?.nome;
    final detalhe = [if (banco == null) ?c.banco, ?titular].join(' · ');
    final cabeca = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (banco == null)
                Text(
                  c.nome,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                )
              else
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: banco.marca,
                        style: display(20, cor: tinta),
                      ),
                      if (!_mesmoNome(c.nome, [banco.marca, ?c.banco]))
                        TextSpan(
                          text: ' · ${c.nome}',
                          style: secundario.copyWith(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              if (detalhe.isNotEmpty)
                Text(
                  detalhe,
                  overflow: TextOverflow.ellipsis,
                  style: secundario,
                ),
            ],
          ),
        ),
        if (!completo && fatura != null)
          Text(
            curtoComSimbolo(fatura),
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          )
        else if (completo)
          Icon(
            Icons.contactless_outlined,
            size: 22,
            color: tinta.withValues(alpha: .85),
          ),
      ],
    );
    final dias = [
      if (c.fechamentoDia != null) 'fecha ${c.fechamentoDia}',
      if (c.vencimentoDia != null) 'vence ${c.vencimentoDia}',
    ].join(' · ');
    final limite = c.limite;
    const raio = BorderRadius.all(Radius.circular(raioCartao));
    return DecoratedBox(
      decoration: const BoxDecoration(
        borderRadius: raio,
        boxShadow: [
          BoxShadow(
            color: Color(0x3310121A),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        shape: const RoundedRectangleBorder(borderRadius: raio),
        clipBehavior: Clip.antiAlias,
        textStyle: Theme.of(
          context,
        ).textTheme.bodyMedium!.copyWith(color: tinta, fontSize: 13),
        child: Ink(
          decoration: BoxDecoration(
            color: cor,
            gradient: !degrade
                ? null
                : LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors:
                        (c.corDoBanco ? banco?.fundo : null) ??
                        [clarear(cor, .08), cor, clarear(cor, -.14)],
                  ),
          ),
          child: Stack(
            children: [
              if (degrade)
                const Positioned.fill(child: IgnorePointer(child: _Brilho())),
              if (completo)
                Positioned(
                  left: 20,
                  top: 72,
                  child: IgnorePointer(child: _Chip()),
                ),
              InkWell(
                onTap: aoTocar,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(20, 16, 20, completo ? 20 : 28),
                  child: !completo
                      ? cabeca
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            cabeca,
                            const SizedBox(height: 64),
                            Text(
                              rotulo ?? rotuloDaFatura(e.mes),
                              style: secundario,
                            ),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                fatura == null
                                    ? 'sem fatura'
                                    : curtoComSimbolo(fatura),
                                style: display(28, cor: tinta),
                              ),
                            ),
                            if (limite != null && limite > 0) ...[
                              const SizedBox(height: 8),
                              Barra(
                                valor: ocultarValores
                                    ? 0
                                    : usoDoLimite(fatura ?? 0, limite),
                                altura: 6,
                                cor: tinta.computeLuminance() > .5
                                    ? Cores.lima
                                    : tinta,
                                trilho: tinta.withValues(alpha: .15),
                              ),
                            ],
                            if (limite != null || dias.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Wrap(
                                alignment: WrapAlignment.spaceBetween,
                                spacing: 12,
                                children: [
                                  if (limite != null)
                                    Text(
                                      ocultarValores
                                          ? 'limite de ${curtoComSimbolo(limite)}'
                                          : '${percentual(fatura ?? 0, limite)}% do limite de ${curtoComSimbolo(limite)} · livre ${curtoComSimbolo(limiteLivre(fatura ?? 0, limite))}',
                                      style: secundario,
                                    ),
                                  if (dias.isNotEmpty)
                                    Text(dias, style: secundario),
                                ],
                              ),
                            ],
                          ],
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// O reflexo de luz no canto e na diagonal, como num cartão de verdade.
class _Brilho extends StatelessWidget {
  const _Brilho();

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(
      gradient: RadialGradient(
        center: Alignment(1.1, -1.3),
        radius: 1.1,
        colors: [Color(0x47FFFFFF), Color(0x00FFFFFF)],
      ),
    ),
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment(.1, .3),
          colors: [Color(0x26FFFFFF), Color(0x00FFFFFF)],
        ),
      ),
    ),
  );
}

/// O chip dourado.
class _Chip extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
    width: 36,
    height: 26,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(5),
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFF6E3A1), Color(0xFFD4B25C), Color(0xFFB8913A)],
      ),
      border: Border.all(color: const Color(0x33000000), width: .5),
    ),
  );
}

/// Os cartões empilhados: os de trás mostram só o topo, o último aparece
/// inteiro.
class PilhaDeCartoes extends StatelessWidget {
  const PilhaDeCartoes({
    super.key,
    required this.cartoes,
    required this.aoTocar,
  });

  final List<Cartao> cartoes;
  final void Function(Cartao) aoTocar;

  static const _sobre = 22.0;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (k, c) in cartoes.indexed)
        _Recolhido(
          sobra: k == cartoes.length - 1 ? 0 : _sobre,
          child: CartaoVisual(
            key: ValueKey('cartao-${c.id}'),
            cartao: c,
            completo: k == cartoes.length - 1,
            aoTocar: () => aoTocar(c),
          ),
        ),
    ],
  );
}

/// Ocupa a altura do filho menos [sobra]: o pé dele fica sob o próximo, e o
/// toque nessa faixa vai para o próximo.
class _Recolhido extends SingleChildRenderObjectWidget {
  const _Recolhido({required this.sobra, required super.child});

  final double sobra;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderRecolhido(sobra);

  @override
  void updateRenderObject(BuildContext context, _RenderRecolhido r) =>
      r.sobra = sobra;
}

class _RenderRecolhido extends RenderProxyBox {
  _RenderRecolhido(this._sobra);

  double _sobra;
  set sobra(double v) {
    if (v == _sobra) return;
    _sobra = v;
    markNeedsLayout();
  }

  BoxConstraints _doFilho(BoxConstraints c) => c.copyWith(minHeight: 0);

  Size _recolher(BoxConstraints c, Size filho) => c.constrain(
    Size(filho.width, (filho.height - _sobra).clamp(0, double.infinity)),
  );

  @override
  void performLayout() {
    final c = child!..layout(_doFilho(constraints), parentUsesSize: true);
    size = _recolher(constraints, c.size);
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      _recolher(constraints, child!.getDryLayout(_doFilho(constraints)));

  @override
  double computeMinIntrinsicHeight(double width) =>
      (super.computeMinIntrinsicHeight(width) - _sobra).clamp(
        0,
        double.infinity,
      );

  @override
  double computeMaxIntrinsicHeight(double width) =>
      (super.computeMaxIntrinsicHeight(width) - _sobra).clamp(
        0,
        double.infinity,
      );
}

bool _mesmoNome(String nome, List<String> outros) =>
    outros.any((o) => o.trim().toLowerCase() == nome.trim().toLowerCase());
