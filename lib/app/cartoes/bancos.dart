import 'package:flutter/material.dart';

/// Visual de um banco conhecido: o nome como aparece no cartão e o fundo.
typedef EstiloDeBanco = ({String marca, List<Color> fundo});

const _bancos = <(List<String>, EstiloDeBanco)>[
  (
    ['nubank', 'nu'],
    (
      marca: 'nubank',
      fundo: [Color(0xFF9B4DFF), Color(0xFF820AD1), Color(0xFF5B0A9A)],
    ),
  ),
  (
    ['itau', 'personnalite'],
    (
      marca: 'Itaú',
      fundo: [Color(0xFFFF8A1F), Color(0xFFEC7000), Color(0xFFB85400)],
    ),
  ),
  (
    ['inter', 'banco inter'],
    (
      marca: 'inter',
      fundo: [Color(0xFFFF9A3D), Color(0xFFFF7A00), Color(0xFFD95A00)],
    ),
  ),
  (
    ['c6', 'c6 bank'],
    (
      marca: 'C6',
      fundo: [Color(0xFF4A4A4E), Color(0xFF1C1C1E), Color(0xFF050506)],
    ),
  ),
  (
    ['bradesco'],
    (
      marca: 'Bradesco',
      fundo: [Color(0xFFE8334F), Color(0xFFCC092F), Color(0xFF8E0621)],
    ),
  ),
  (
    ['santander'],
    (
      marca: 'Santander',
      fundo: [Color(0xFFFF4136), Color(0xFFEC0000), Color(0xFFA80000)],
    ),
  ),
  (
    ['bb', 'banco do brasil'],
    (
      marca: 'Banco do Brasil',
      fundo: [Color(0xFFFFF35C), Color(0xFFFCE300), Color(0xFFDDBF00)],
    ),
  ),
  (
    ['caixa', 'cef'],
    (
      marca: 'CAIXA',
      fundo: [Color(0xFF2582D6), Color(0xFF005CA9), Color(0xFF003A70)],
    ),
  ),
  (
    ['xp'],
    (
      marca: 'XP',
      fundo: [Color(0xFF3A3A3A), Color(0xFF151515), Color(0xFF000000)],
    ),
  ),
  (
    ['btg', 'btg pactual'],
    (
      marca: 'BTG Pactual',
      fundo: [Color(0xFF1546A8), Color(0xFF001E62), Color(0xFF00113A)],
    ),
  ),
  (
    ['mercado pago', 'mercadopago'],
    (
      marca: 'Mercado Pago',
      fundo: [Color(0xFF3DCBF7), Color(0xFF00B1EA), Color(0xFF0083B8)],
    ),
  ),
  (
    ['picpay'],
    (
      marca: 'PicPay',
      fundo: [Color(0xFF52DB86), Color(0xFF21C25E), Color(0xFF0F8F3D)],
    ),
  ),
];

const _acentos = {
  'á': 'a',
  'à': 'a',
  'â': 'a',
  'ã': 'a',
  'é': 'e',
  'ê': 'e',
  'í': 'i',
  'ó': 'o',
  'ô': 'o',
  'õ': 'o',
  'ú': 'u',
  'ç': 'c',
};

String _normal(String s) => s
    .toLowerCase()
    .split('')
    .map((c) => _acentos[c] ?? c)
    .join()
    .replaceAll(RegExp('[^a-z0-9]+'), ' ')
    .trim();

/// O banco reconhecido pelo nome digitado, palavra inteira; null se nenhum.
EstiloDeBanco? estiloDoBanco(String? banco) {
  if (banco == null) return null;
  final n = ' ${_normal(banco)} ';
  for (final (nomes, estilo) in _bancos) {
    if (nomes.any((x) => n.contains(' $x '))) return estilo;
  }
  return null;
}
