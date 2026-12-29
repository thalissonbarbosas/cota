/// Valores em centavos inteiros, para nunca haver erro de arredondamento.
///
/// R$ 1.234,56 é guardado como 123456.
typedef Centavos = int;

/// Formata centavos como real brasileiro: `R$ 1.234,56`, `-R$ 30,00`.
String formatarReais(Centavos valor, {bool comSimbolo = true}) {
  final negativo = valor < 0;
  final abs = valor.abs();
  final reais = abs ~/ 100;
  final cents = abs % 100;
  final digitos = reais.toString();
  final grupos = <String>[];
  for (var fim = digitos.length; fim > 0; fim -= 3) {
    final inicio = fim - 3 < 0 ? 0 : fim - 3;
    grupos.insert(0, digitos.substring(inicio, fim));
  }
  final texto = '${grupos.join('.')},${cents.toString().padLeft(2, '0')}';
  final comPrefixo = comSimbolo ? 'R\$ $texto' : texto;
  return negativo ? '-$comPrefixo' : comPrefixo;
}

/// Lê um valor digitado em formato brasileiro e devolve centavos.
///
/// Aceita `1.234,56`, `1234,5`, `R$ 30`, `-12,00`. Devolve null se não der
/// para ler.
Centavos? lerReais(String texto) {
  var limpo = texto.replaceAll('R\$', '').replaceAll(' ', '').trim();
  if (limpo.isEmpty) return null;
  final negativo = limpo.startsWith('-');
  if (negativo) limpo = limpo.substring(1);
  if (limpo.isEmpty) return null;
  final pontoDecimal = RegExp(r'^\d+\.\d{1,2}$');
  limpo = pontoDecimal.hasMatch(limpo)
      ? limpo.replaceAll('.', ',')
      : limpo.replaceAll('.', '');
  if (!RegExp(r'^\d*(,\d*)?$').hasMatch(limpo)) return null;
  final partes = limpo.split(',');
  if (partes.length > 2) return null;
  final reais = int.tryParse(partes[0].isEmpty ? '0' : partes[0]);
  if (reais == null) return null;
  var cents = 0;
  if (partes.length == 2) {
    final c = partes[1];
    if (c.isEmpty || c.length > 2 || int.tryParse(c) == null) return null;
    cents = int.parse(c.padRight(2, '0'));
  }
  final total = reais * 100 + cents;
  return negativo ? -total : total;
}
