import 'dart:convert';
import 'dart:developer';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

/// Arquivo que não é uma planilha que o app sabe ler.
class PlanilhaInvalida implements Exception {
  const PlanilhaInvalida(this.motivo);

  final String motivo;

  @override
  String toString() => motivo;
}

/// Uma aba do xlsx: valores por endereço ("B5") e células com fórmula.
class Aba {
  const Aba(this._valores, this._formulas);

  final Map<String, String> _valores;
  final Set<String> _formulas;

  String texto(String coluna, int linha) =>
      (_valores['$coluna$linha'] ?? '').trim();

  double? numero(String coluna, int linha) =>
      double.tryParse(texto(coluna, linha));

  bool temFormula(String coluna, int linha) =>
      _formulas.contains('$coluna$linha');
}

/// Lê só o que o importador precisa de um .xlsx.
Map<String, Aba> lerPlanilha(List<int> bytes) {
  try {
    if (bytes.length > _maximoArquivo) {
      throw const PlanilhaInvalida('Arquivo grande demais.');
    }
    final zip = ZipDecoder().decodeBytes(bytes);
    if (zip.files.any((f) => f.size > _maximoInterno)) {
      throw const PlanilhaInvalida('Arquivo grande demais.');
    }
    XmlDocument? xml(String nome) {
      final f = zip.findFile(nome);
      return f == null ? null : XmlDocument.parse(utf8.decode(f.readBytes()!));
    }

    final textos = [
      for (final si
          in xml('xl/sharedStrings.xml')?.findAllElements('si') ??
              const <XmlElement>[])
        si.findAllElements('t').map((t) => t.innerText).join(),
    ];
    final alvos = {
      for (final r in xml(
        'xl/_rels/workbook.xml.rels',
      )!.findAllElements('Relationship'))
        r.getAttribute('Id')!: r.getAttribute('Target')!,
    };
    return {
      for (final s in xml('xl/workbook.xml')!.findAllElements('sheet'))
        s.getAttribute('name')!: _aba(
          xml(_caminho(alvos[s.getAttribute('r:id')]!))!,
          textos,
        ),
    };
  } on PlanilhaInvalida {
    rethrow;
  } catch (e) {
    log('Planilha ilegível: ${e.runtimeType}');
    throw const PlanilhaInvalida('Não consegui ler este arquivo .xlsx.');
  }
}

const _maximoArquivo = 10 << 20;
const _maximoInterno = 50 << 20;

String _caminho(String alvo) =>
    alvo.startsWith('/') ? alvo.substring(1) : 'xl/$alvo';

Aba _aba(XmlDocument doc, List<String> textos) {
  final valores = <String, String>{};
  final formulas = <String>{};
  for (final c in doc.findAllElements('c')) {
    final endereco = c.getAttribute('r')!;
    if (c.getElement('f') != null) formulas.add(endereco);
    final v = c.getElement('v')?.innerText;
    if (c.getAttribute('t') == 'inlineStr') {
      valores[endereco] = c.getElement('is')?.innerText ?? '';
    } else if (v != null) {
      valores[endereco] = c.getAttribute('t') == 's' ? textos[int.parse(v)] : v;
    }
  }
  return Aba(valores, formulas);
}
