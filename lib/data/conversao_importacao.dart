import 'importador.dart';
import '../domain/calculos.dart';
import '../domain/modelos.dart';

/// O que a importação grava, já com os ids do app.
class DadosImportados {
  const DadosImportados(this.itens, this.cartoes, this.metas, this.aportes);

  final List<Item> itens;
  final List<Cartao> cartoes;
  final List<Meta> metas;
  final Map<String, int> aportes;
}

/// Liga os blocos da planilha aos membros pelo nome e, no que sobrar, pela
/// ordem. No modo pessoal só entra o bloco do membro e a parte dele nos
/// divididos.
DadosImportados converterImportacao(
  Importacao imp, {
  required List<Membro> pessoas,
  required bool familiar,
  required Competencia mes,
  required String Function() novoId,
}) {
  final donos = _donos(imp.blocos, familiar ? pessoas : [pessoas.first]);
  String? dono(String? bloco) =>
      bloco == null ? (familiar ? idCasa : null) : donos[bloco.toLowerCase()];

  final cartoes = [
    for (final c in imp.cartoes)
      Cartao(id: novoId(), nome: c.nome, banco: c.banco, limite: c.limite),
  ];
  final divisao = divisaoIgual(
    familiar ? donos.values : imp.blocos.map((b) => b.toLowerCase()),
  );
  final itens = <Item>[];
  for (final i in imp.itens) {
    final membro = i.dividido && !familiar ? pessoas.first.id : dono(i.bloco);
    if (membro == null || (i.dividido && divisao.isEmpty)) continue;
    final rateia = i.dividido && familiar && divisao.length > 1;
    final cartao = _cartaoDa(i.forma, cartoes);
    itens.add(
      Item(
        id: novoId(),
        competencia: mes,
        membroId: membro,
        descricao: i.descricao,
        categoria: i.categoria,
        valor: i.dividido && !familiar
            ? dividir(i.valor, divisao)[_blocoDe(donos, pessoas.first.id)] ??
                  dividir(i.valor, divisao).values.first
            : i.valor,
        formaPagamento: cartao == null ? i.forma : null,
        cartaoId: cartao?.id,
        parcela: i.parcela,
        recorrente: i.parcela == null,
        divisao: rateia ? divisao : null,
        meta: i.meta,
      ),
    );
  }
  return DadosImportados(
    itens,
    cartoes,
    [
      for (final m in imp.metas)
        if (dono(m.bloco) case final id?)
          Meta(
            id: novoId(),
            nome: m.nome,
            alvo: m.alvo,
            atual: m.atual,
            aporte: (imp.aportes[m.bloco] ?? 0) * m.percentual ~/ 10000,
            membroId: id,
          ),
    ],
    {
      for (final a in imp.aportes.entries)
        if (dono(a.key) case final id?) id: a.value,
    },
  );
}

Map<String, String> _donos(List<String> blocos, List<Membro> pessoas) {
  final livres = [...pessoas];
  final donos = <String, String>{};
  for (final b in blocos) {
    final i = livres.indexWhere((p) => p.nome.toLowerCase() == b.toLowerCase());
    if (i >= 0) donos[b.toLowerCase()] = livres.removeAt(i).id;
  }
  for (final b in blocos) {
    if (livres.isEmpty) break;
    donos.putIfAbsent(b.toLowerCase(), () => livres.removeAt(0).id);
  }
  return donos;
}

/// O cartão só é ligado quando o texto aponta para um único.
Cartao? _cartaoDa(String? forma, List<Cartao> cartoes) {
  if (forma == null) return null;
  final texto = _limpo(forma);
  bool casa(String? nome) => nome != null && _limpo(nome) == texto;
  final porNome = cartoes.where((c) => casa(c.nome)).toList();
  if (porNome.length == 1) return porNome.single;
  final porBanco = cartoes.where((c) => casa(c.banco)).toList();
  return porBanco.length == 1 ? porBanco.single : null;
}

String _limpo(String t) => t
    .toLowerCase()
    .replaceAll('ú', 'u')
    .replaceAll(RegExp(r'cart[aã]o'), '')
    .replaceAll(RegExp(r'\(.*\)'), '')
    .trim();

/// O bloco da planilha ligado à pessoa, em minúsculas.
String? _blocoDe(Map<String, String> donos, String pessoaId) =>
    donos.entries.where((d) => d.value == pessoaId).firstOrNull?.key;
