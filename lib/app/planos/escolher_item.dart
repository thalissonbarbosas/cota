import 'package:flutter/material.dart';

import '../../domain/dinheiro.dart';
import '../../domain/modelos.dart';
import '../estado.dart';
import '../tema.dart';

/// Escolhe um item do mês aberto, fora de plano, para virar linha.
/// [usadas] são as séries já escolhidas neste plano.
Future<Item?> escolherItemDoMes(
  BuildContext context, {
  required Set<String> usadas,
}) {
  final e = Escopo.ler(context);
  final itens = [
    for (final i in e.itens)
      if (i.linhaPlanoId == null && !i.excluido && !usadas.contains(i.serieId))
        i,
  ]..sort((a, b) => a.descricao.compareTo(b.descricao));
  return showModalBottomSheet<Item>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => FolhaDeBaixo(
      titulo: 'Usar item do mês',
      filhos: [
        Text(
          itens.isEmpty
              ? 'Nenhum item do mês fora de plano.'
              : 'O item e os meses dele (anteriores e próximos) passam a '
                    'fazer parte do plano.',
          style: context.pequeno,
        ),
        for (final i in itens)
          ListTile(
            key: ValueKey('usar-item-${i.id}'),
            contentPadding: EdgeInsets.zero,
            title: Text(i.descricao),
            subtitle: Text(
              [
                e.membro(i.membroId)?.nome ?? 'Casa',
                if (i.parcela case final p?)
                  'parcela ${p.atual}/${p.total}'
                else if (i.recorrente)
                  'todo mês'
                else
                  'só este mês',
              ].join(' · '),
            ),
            trailing: Text(formatarReais(i.valor)),
            onTap: () => Navigator.pop(context, i),
          ),
      ],
    ),
  );
}
