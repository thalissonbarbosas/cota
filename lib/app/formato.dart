import '../domain/dinheiro.dart';
import '../domain/modelos.dart';

const _meses = [
  'Janeiro', 'Fevereiro', 'Março', 'Abril', 'Maio', 'Junho', //
  'Julho', 'Agosto', 'Setembro', 'Outubro', 'Novembro', 'Dezembro',
];

String nomeDoMes(Competencia c) => '${_meses[c.mes - 1]} ${c.ano}';

/// "set/2027".
String mesCurto(Competencia c) =>
    '${_meses[c.mes - 1].substring(0, 3).toLowerCase()}/${c.ano}';

/// Valor denso das listas: sem R$ e sem os centavos quando são zero.
/// O olho: esconde todos os valores até tocar de novo.
bool ocultarValores = false;

String curto(Centavos valor) {
  if (ocultarValores) return '••••';
  final texto = formatarReais(valor, comSimbolo: false);
  return texto.endsWith(',00') ? texto.substring(0, texto.length - 3) : texto;
}

String curtoComSimbolo(Centavos valor) => 'R\$ ${curto(valor)}';

/// Valor de coluna: sempre com centavos, para os números alinharem.
String reais(Centavos valor) =>
    ocultarValores ? 'R\$ ••••' : formatarReais(valor);

/// Pontos-base como percentual: 1250 vira "12,5".
String curtoPercentual(int pontosBase) => formatarReais(
  pontosBase,
  comSimbolo: false,
).replaceFirst(RegExp(r',00$|0$'), '');

/// "fatura de janeiro", sem o ano.
String rotuloDaFatura(Competencia c) =>
    'fatura de ${nomeDoMes(c).toLowerCase().split(' ').first}';
