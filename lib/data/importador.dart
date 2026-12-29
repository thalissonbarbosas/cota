import '../domain/dinheiro.dart';
import '../domain/modelos.dart';
import 'planilha.dart';

/// Uma linha da planilha que segue para janeiro.
class ItemImportado {
  const ItemImportado({
    required this.bloco,
    required this.descricao,
    required this.categoria,
    required this.valor,
    this.forma,
    this.parcela,
    this.dividido = false,
    this.meta,
  });

  /// Nome do bloco ("ANA") ou null para a Casa.
  final String? bloco;
  final String descricao;
  final String categoria;
  final Centavos valor;
  final String? forma;
  final Parcela? parcela;
  final bool dividido;
  final Centavos? meta;
}

class MetaImportada {
  const MetaImportada(
    this.bloco,
    this.nome,
    this.alvo,
    this.atual,
    this.percentual,
  );

  final String? bloco;
  final String nome;
  final Centavos alvo;
  final Centavos atual;

  /// Em pontos-base.
  final int percentual;
}

class CartaoImportado {
  const CartaoImportado(this.nome, this.banco, this.limite);

  final String nome;
  final String? banco;
  final Centavos? limite;
}

class Importacao {
  const Importacao({
    required this.blocos,
    required this.itens,
    required this.cartoes,
    required this.metas,
    required this.aportes,
  });

  final List<String> blocos;
  final List<ItemImportado> itens;
  final List<CartaoImportado> cartoes;
  final List<MetaImportada> metas;

  /// Aporte mensal por bloco (null = Casa).
  final Map<String?, Centavos> aportes;

  int get recorrentes => itens.where((i) => i.parcela == null).length;
  int get parcelas => itens.length - recorrentes;
}

/// Lê a planilha e monta o que entra no primeiro mês do app.
///
/// Parcela aberta em dezembro vira a próxima; item sem parcela só entra se
/// aparece também em novembro. Linhas de fatura de cartão ficam de fora,
/// porque no app a fatura é a soma dos itens do cartão ou o total digitado.
Importacao importar(List<int> bytes) {
  final abas = lerPlanilha(bytes);
  final dez = abas['Dezembro'];
  if (dez == null) {
    throw const PlanilhaInvalida('A planilha não tem a aba Dezembro.');
  }
  final nov = abas['Novembro'];
  final antes = {
    if (nov != null)
      for (final i in _linhas(nov)) _chave(i),
  };
  final itens = <ItemImportado>[];
  for (final i in _linhas(dez)) {
    if (i.parcela != null) {
      final proxima = i.parcela!.proxima();
      if (proxima != null) itens.add(_comParcela(i, proxima));
    } else if (antes.contains(_chave(i))) {
      itens.add(i);
    }
  }
  final (metas, aportes) = _metas(abas['Reserva de Investimentos']);
  return Importacao(
    blocos: [for (final (nome, _) in _blocos(dez)) nome],
    itens: itens,
    cartoes: _cartoes(abas['Cartões']),
    metas: metas,
    aportes: aportes,
  );
}

const _colunas = ['B', 'H'];
const _ultimaLinha = 35;

List<(String, String)> _blocos(Aba aba) => [
  for (final c in _colunas)
    if (aba.texto(c, 1).isNotEmpty) (aba.texto(c, 1), c),
];

String _chave(ItemImportado i) =>
    '${i.bloco}|${i.dividido}|${i.descricao.toLowerCase()}';

ItemImportado _comParcela(ItemImportado i, Parcela p) => ItemImportado(
  bloco: i.bloco,
  descricao: i.descricao,
  categoria: i.categoria,
  valor: i.valor,
  forma: i.forma,
  parcela: p,
  dividido: i.dividido,
  meta: i.meta,
);

Iterable<ItemImportado> _linhas(Aba aba) sync* {
  for (final (nome, coluna) in _blocos(aba)) {
    yield* _linhasDoMembro(aba, nome, coluna);
  }
  yield* _linhasDaCasa(aba);
}

Iterable<ItemImportado> _linhasDoMembro(
  Aba aba,
  String bloco,
  String descricao,
) sync* {
  final tipo = _proxima(descricao);
  final valor = _proxima(tipo);
  final forma = _proxima(valor);
  final parcela = _proxima(forma);
  for (var l = 5; l <= _ultimaLinha; l++) {
    final nome = aba.texto(descricao, l);
    final v = _centavos(aba.numero(valor, l));
    final ehFatura = aba.numero(forma, l) != null || aba.temFormula(valor, l);
    if (nome.isEmpty || v == null || v <= 0 || ehFatura) continue;
    yield ItemImportado(
      bloco: bloco,
      descricao: nome,
      categoria: _categoria(aba.texto(tipo, l)),
      valor: v,
      forma: _ouNull(aba.texto(forma, l)),
      parcela: _parcela(aba.texto(parcela, l), exata: true),
    );
  }
}

Iterable<ItemImportado> _linhasDaCasa(Aba aba) sync* {
  var inicio = 0;
  for (var l = 5; l <= 10; l++) {
    if (aba.texto('N', l) == 'Descrição') inicio = l;
  }
  if (inicio == 0) return;
  final temMeta = aba.texto('R', inicio) == 'Meta';
  for (var l = inicio + 1; l <= _ultimaLinha; l++) {
    final nome = aba.texto('N', l);
    final dividido = aba.texto('Q', l) == '/';
    final v = _centavos(aba.numero(dividido ? 'R' : 'Q', l));
    final ehFatura = !dividido && _semAcento(nome).startsWith('cartao');
    if (nome.isEmpty || v == null || v <= 0 || ehFatura) continue;
    final forma = aba.texto('S', l);
    yield ItemImportado(
      bloco: null,
      descricao: nome,
      categoria: _categoria(aba.texto('P', l)),
      valor: v,
      forma: _ouNull(
        forma.replaceAll(_padraoParcela, '').replaceAll('()', '').trim(),
      ),
      parcela: _parcela(forma),
      dividido: dividido,
      meta: temMeta && !dividido ? _centavos(aba.numero('R', l)) : null,
    );
  }
}

(List<MetaImportada>, Map<String?, Centavos>) _metas(Aba? aba) {
  final metas = <MetaImportada>[];
  final aportes = <String?, Centavos>{};
  if (aba == null) return (metas, aportes);
  String? bloco;
  for (var l = 1; l <= 60; l++) {
    final a = aba.texto('A', l);
    final titulo = RegExp(r'^RESERVA \((.+)\)$').firstMatch(a);
    if (titulo != null) {
      final nome = titulo.group(1)!;
      bloco = nome.toUpperCase() == 'CASA' ? null : nome;
      final aporte = _centavos(aba.numero('K', l + 2));
      if (aporte != null && aporte > 0) aportes[bloco] = aporte;
      continue;
    }
    final nome = aba.texto('B', l);
    final alvo = _centavos(aba.numero('D', l)) ?? 0;
    if (a.isEmpty || nome.isEmpty || alvo <= 0) continue;
    metas.add(
      MetaImportada(
        bloco,
        nome,
        alvo,
        _centavos(aba.numero('C', l)) ?? 0,
        ((aba.numero('G', l) ?? 0) * 100).round(),
      ),
    );
  }
  return (metas, aportes);
}

List<CartaoImportado> _cartoes(Aba? aba) => [
  if (aba != null)
    for (var l = 2; l <= 60; l++)
      if (aba.texto('A', l).isNotEmpty)
        CartaoImportado(
          aba.texto('A', l),
          _ouNull(aba.texto('B', l)),
          _centavos(aba.numero('C', l)),
        ),
];

String _proxima(String coluna) => String.fromCharCode(coluna.codeUnitAt(0) + 1);

Centavos? _centavos(double? v) => v == null ? null : (v * 100).round();

String? _ouNull(String t) => t.isEmpty ? null : t;

String _categoria(String tipo) {
  if (tipo.isEmpty || tipo == '-') return 'Casa';
  return tipo == 'Familia' ? 'Família' : tipo;
}

String _semAcento(String t) => t.toLowerCase().replaceAll('ã', 'a');

final _padraoParcela = RegExp(r'(\d{1,2})/(\d{1,2})');

Parcela? _parcela(String texto, {bool exata = false}) {
  final m = _padraoParcela.firstMatch(texto);
  if (m == null || (exata && m.group(0) != texto)) return null;
  final atual = int.parse(m.group(1)!);
  final total = int.parse(m.group(2)!);
  return atual < 1 || atual > total ? null : Parcela(atual, total);
}
