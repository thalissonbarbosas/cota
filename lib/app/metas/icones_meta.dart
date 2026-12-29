import 'package:flutter/material.dart';

import '../../domain/modelos.dart';

/// Ícones de capa das metas, pela chave gravada no banco.
const iconesDeMeta = <String, (IconData, String)>{
  'viagem': (Icons.flight_outlined, 'Viagem'),
  'reserva': (Icons.shield_outlined, 'Reserva'),
  'carro': (Icons.directions_car_outlined, 'Carro'),
  'eletronico': (Icons.laptop_outlined, 'Eletrônico'),
  'casa': (Icons.home_outlined, 'Casa'),
  'estudo': (Icons.school_outlined, 'Estudo'),
  'saude': (Icons.favorite_border, 'Saúde'),
  'presente': (Icons.card_giftcard_outlined, 'Presente'),
  'ferias': (Icons.beach_access_outlined, 'Férias'),
  'bebe': (Icons.child_friendly_outlined, 'Bebê'),
  'reforma': (Icons.handyman_outlined, 'Reforma'),
  'outro': (Icons.savings_outlined, 'Outro'),
};

const _palpites = {
  'viag': 'viagem', 'reserv': 'reserva', 'emerg': 'reserva', //
  'carro': 'carro', 'moto': 'carro', 'note': 'eletronico',
  'comput': 'eletronico', 'celular': 'eletronico', 'casa': 'casa',
  'apart': 'casa', 'curso': 'estudo', 'estud': 'estudo', 'facul': 'estudo',
  'saúde': 'saude', 'saude': 'saude', 'presen': 'presente', 'natal': 'presente',
  'férias': 'ferias', 'ferias': 'ferias', 'bebê': 'bebe', 'bebe': 'bebe',
  'reform': 'reforma',
};

/// A chave escolhida, ou um palpite pelo nome da meta.
String chaveDoIcone(Meta m) {
  if (iconesDeMeta.containsKey(m.icone)) return m.icone!;
  final nome = m.nome.toLowerCase();
  for (final MapEntry(:key, :value) in _palpites.entries) {
    if (nome.contains(key)) return value;
  }
  return 'outro';
}

IconData iconeDaMeta(Meta m) => iconesDeMeta[chaveDoIcone(m)]!.$1;
