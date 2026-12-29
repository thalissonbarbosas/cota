import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

/// Monta um .xlsx mínimo com valores inventados. Texto começando com "="
/// vira fórmula, com o valor depois de "|".
Uint8List planilhaFalsa(Map<String, Map<String, Object>> abas) {
  final zip = Archive();
  void por(String nome, String texto) =>
      zip.addFile(ArchiveFile.bytes(nome, utf8.encode(texto)));
  final nomes = abas.keys.toList();
  por(
    'xl/workbook.xml',
    '<workbook xmlns:r="r"><sheets>'
        '${[for (final (i, n) in nomes.indexed) '<sheet name="$n" r:id="rId$i"/>'].join()}</sheets></workbook>',
  );
  por(
    'xl/_rels/workbook.xml.rels',
    '<Relationships>${[for (final (i, _) in nomes.indexed) '<Relationship Id="rId$i" Target="worksheets/s$i.xml"/>'].join()}</Relationships>',
  );
  for (final (i, n) in nomes.indexed) {
    final celulas = abas[n]!.entries.map((c) {
      final v = c.value;
      if (v is num) return '<c r="${c.key}"><v>$v</v></c>';
      final t = '$v';
      if (t.startsWith('=')) {
        final p = t.substring(1).split('|');
        return '<c r="${c.key}"><f>${p[0]}</f><v>${p[1]}</v></c>';
      }
      return '<c r="${c.key}" t="inlineStr"><is><t>$t</t></is></c>';
    });
    por(
      'xl/worksheets/s$i.xml',
      '<worksheet><sheetData>${celulas.join()}</sheetData></worksheet>',
    );
  }
  return ZipEncoder().encodeBytes(zip);
}

Map<String, Object> _linha(int l, String primeira, List<Object?> valores) => {
  for (final (i, v) in valores.indexed)
    if (v != null) '${String.fromCharCode(primeira.codeUnitAt(0) + i)}$l': v,
};

/// Layout novo (coluna "/"), como de agosto em diante.
Map<String, Object> mesNovo({
  required String parcelaNotebook,
  required String parcelaHotel,
  bool comAvulso = false,
}) => {
  'B1': 'ANA',
  'H1': 'BIA',
  'R2': '/',
  'N7': 'Descrição',
  'R7': 'Atual',
  ..._linha(5, 'B', ['Investimento', 'Investimento', 0]),
  ..._linha(6, 'B', ['Fatura Azul', 'Pessoal', 900, 900]),
  ..._linha(7, 'B', ['Academia', 'Qualidade', 120.5, 'Azul']),
  ..._linha(8, 'B', ['Remédio', 'Familia', 80, 'Cartão']),
  if (comAvulso) ..._linha(9, 'B', ['Presente', 'Pessoal', 60]),
  ..._linha(6, 'H', ['Cartão', 'Pessoal', '=K6-1|300', 350]),
  ..._linha(7, 'H', ['Celular', 'Qualidade', 45, 'Pix', '2/3']),
  ..._linha(8, 'N', ['Aluguel', null, 'Casa', 1700, null, 'Pix Banco']),
  ..._linha(9, 'N', ['Cartão Banco', null, 'Casa', 3100]),
  ..._linha(10, 'N', [
    'Hotel',
    null,
    'Viagem',
    '/',
    800,
    'Cartão Banco $parcelaHotel',
  ]),
  ..._linha(11, 'N', [
    'Notebook',
    null,
    'Pessoal',
    '/',
    1300,
    'Cartão Loja $parcelaNotebook',
  ]),
};

/// Layout antigo (sem "/"), como até julho.
Map<String, Object> mesAntigo() => {
  'B1': 'ANA',
  'H1': 'BIA',
  'R2': 'Saldo',
  'N6': 'Descrição',
  'R6': 'Meta',
  ..._linha(6, 'B', ['Notebook', 'Pessoal', 610, 'Loja', '5/12']),
  ..._linha(7, 'N', ['Mercado', null, 'Casa', 900, 1200, 'Cartao Banco']),
  ..._linha(8, 'N', [
    'Lavadora',
    null,
    'Casa',
    350,
    null,
    'Azul (Ana) (04/10)',
  ]),
  ..._linha(9, 'N', ['Ingressos', null, '-', '-', 2000]),
};

Map<String, Map<String, Object>> planilhaCompleta() => {
  'Novembro': mesNovo(parcelaNotebook: '9/12', parcelaHotel: '4/5'),
  'Dezembro': mesNovo(
    parcelaNotebook: '10/12',
    parcelaHotel: '5/5',
    comAvulso: true,
  ),
  'Reserva de Investimentos': {
    'A1': 'RESERVA (CASA)',
    'A2': 'Categoria',
    'K3': 2000,
    ..._linha(3, 'A', ['Reserva', 'Emergência', 0, 4200]),
    'G3': 20,
    ..._linha(4, 'A', ['Reserva', 'Vazia', 0, 0]),
    'A6': 'RESERVA (Ana)',
    'A7': 'Categoria',
    'K8': 1000,
    ..._linha(8, 'A', ['Ações', 'Viagem', 300, 400]),
    'G8': 15,
  },
  'Cartões': {
    'A1': 'Nome',
    ..._linha(2, 'A', ['Azul', 'Banco Azul', 9000]),
    ..._linha(3, 'A', ['Verde', 'Banco', 1000]),
    ..._linha(4, 'A', ['Roxo', 'Banco', 1000]),
    ..._linha(5, 'A', ['Loja', 'Loja']),
  },
};
