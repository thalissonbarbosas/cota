import 'package:flutter/material.dart';

import '../tema.dart';

/// Quantos passos tem o primeiro uso, do backup ao PIN.
const totalDePassos = 4;

/// A moldura de um passo do primeiro uso: pontos de progresso, título,
/// conteúdo que rola e os botões presos embaixo.
class Passo extends StatelessWidget {
  const Passo({
    super.key,
    this.numero,
    this.titulo,
    this.texto,
    required this.filhos,
    required this.botoes,
    this.aoVoltar,
  });

  /// De 1 a [totalDePassos]; null na tela de boas-vindas.
  final int? numero;
  final String? titulo;
  final String? texto;
  final List<Widget> filhos;
  final List<Widget> botoes;
  final VoidCallback? aoVoltar;

  @override
  Widget build(BuildContext context) {
    final p = context.paleta;
    final n = numero;
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                children: [
                  if (n != null)
                    Row(
                      children: [
                        if (aoVoltar != null)
                          IconButton(
                            key: const ValueKey('passo-voltar'),
                            tooltip: 'Voltar',
                            visualDensity: VisualDensity.compact,
                            onPressed: aoVoltar,
                            icon: const Icon(Icons.arrow_back),
                          ),
                        PontosDoPasso(atual: n),
                        const SizedBox(width: 12),
                        Text(
                          'Passo $n de $totalDePassos',
                          style: context.pequeno,
                        ),
                      ],
                    ),
                  if (n != null) const SizedBox(height: 16),
                  if (titulo != null) Text(titulo!, style: display(28)),
                  if (texto != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        texto!,
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.45,
                          color: p.secundario,
                        ),
                      ),
                    ),
                  ...filhos,
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 8,
                children: botoes,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Os pontinhos de progresso; o passo atual é mais largo.
class PontosDoPasso extends StatelessWidget {
  const PontosDoPasso({super.key, required this.atual});

  final int atual;

  @override
  Widget build(BuildContext context) {
    final p = context.paleta;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        for (var k = 1; k <= totalDePassos; k++)
          Container(
            width: k == atual ? 18 : 6,
            height: 6,
            decoration: BoxDecoration(
              color: k == atual ? p.texto : p.trilho,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
      ],
    );
  }
}

/// Uma linha com ícone num quadrado colorido, título e explicação.
class Vantagem extends StatelessWidget {
  const Vantagem({
    super.key,
    required this.icone,
    required this.cor,
    required this.titulo,
    required this.texto,
  });

  final IconData icone;
  final Color cor;
  final String titulo;
  final String texto;

  @override
  Widget build(BuildContext context) {
    final p = context.paleta;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 16,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: Color.alphaBlend(cor.withValues(alpha: .28), p.superficie),
              borderRadius: BorderRadius.circular(raioCartao),
            ),
            child: Icon(icone, size: 20, color: p.texto),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(
                  titulo,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  texto,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: p.secundario,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
