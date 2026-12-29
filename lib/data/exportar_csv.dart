import 'dart:convert';
import 'dart:typed_data';

import '../domain/dinheiro.dart';
import '../domain/modelos.dart';

const _colunas = [
  'Mês', 'Membro', 'Descrição', 'Categoria', 'Valor', 'Pago', //
  'Pagamento', 'Parcela', 'Recorrente', 'Divisão', 'Observação', 'Plano',
];

/// Os itens em CSV com ";" e vírgula decimal, como o Excel em pt-BR abre.
/// [nomes] traz o nome de membros, cartões e linhas de plano pelo id.
Uint8List csvDosItens(Iterable<Item> itens, Map<String, String> nomes) {
  String campo(Object? v) {
    var t = '${v ?? ''}';
    if (t.startsWith(RegExp('[=+@\t\r-]')) &&
        !RegExp(r'^-\d+,\d\d$').hasMatch(t)) {
      t = "'$t";
    }
    return t.contains(RegExp('[;"\n\r]')) ? '"${t.replaceAll('"', '""')}"' : t;
  }

  String valor(Centavos c) =>
      '${c < 0 ? '-' : ''}${c.abs() ~/ 100},${(c.abs() % 100).toString().padLeft(2, '0')}';

  final linhas = [
    _colunas.join(';'),
    for (final i in itens)
      if (!i.excluido)
        [
          i.competencia.chave,
          nomes[i.membroId] ?? i.membroId,
          i.descricao,
          i.categoria,
          valor(i.valor),
          i.pago ? 'sim' : 'não',
          i.cartaoId == null
              ? i.formaPagamento
              : nomes[i.cartaoId] ?? i.cartaoId,
          i.parcela?.toString(),
          i.recorrente ? 'sim' : 'não',
          i.dividido
              ? [
                  for (final MapEntry(key: id, value: peso)
                      in i.divisao!.entries)
                    '${nomes[id] ?? id} ${valor(peso).replaceFirst(',00', '')}%',
                ].join(' · ')
              : null,
          i.observacao,
          if (i.linhaPlanoId case final l?) nomes[l] ?? l else null,
        ].map(campo).join(';'),
  ];
  return Uint8List.fromList([
    0xEF,
    0xBB,
    0xBF,
    ...utf8.encode('${linhas.join('\r\n')}\r\n'),
  ]);
}
