import 'package:flutter/material.dart';

import '../../domain/modelos.dart';
import '../estado.dart';
import '../circulo_check.dart';
import '../formato.dart';
import '../tema.dart';
import 'folha_item.dart';

/// O fim da lista do mês: os aportes previstos das metas e dos planos,
/// opcionais. Marcar soma na meta; pular tira do mês.
List<Widget> secaoDeAportes(AppEstado e, List<Item> aportes) {
  if (aportes.isEmpty) return const [];
  final total = aportes.fold<int>(0, (s, i) => s + e.valorNaAba(i));
  final contam = aportes
      .where((i) => i.aporte != EstadoAporte.ignorado)
      .fold<int>(0, (s, i) => s + e.valorNaAba(i));
  return [
    _Titulo(contam: contam, total: total),
    for (final i in aportes)
      LinhaAporte(key: ValueKey('aporte-${i.id}'), item: i),
  ];
}

class _Titulo extends StatelessWidget {
  const _Titulo({required this.contam, required this.total});

  final int contam;
  final int total;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 24, 20, 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Aportes previstos',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
            ),
            Text(
              contam == total
                  ? reais(total)
                  : '${curtoComSimbolo(contam)} de ${curtoComSimbolo(total)}',
              style: context.pequeno.copyWith(fontWeight: FontWeight.w600),
            ),
          ],
        ),
        Text(
          'Opcionais. Marque quando aportar; pule o que não der este mês.',
          style: context.pequeno,
        ),
      ],
    ),
  );
}

/// Um aporte previsto: o círculo confirma, Pular tira do mês e Desfazer
/// volta. Pulado fica cinza e riscado.
class LinhaAporte extends StatelessWidget {
  const LinhaAporte({super.key, required this.item});

  final Item item;

  @override
  Widget build(BuildContext context) {
    final e = Escopo.de(context);
    final p = context.paleta;
    final meta = e.meta(item.metaId)!;
    final pulado = item.aporte == EstadoAporte.ignorado;
    final somado = item.aporte == EstadoAporte.somado;
    final pode = e.podeResponderAporte(item);
    final origem = switch (e.linhaPlano(item.linhaPlanoId)) {
      final l? => 'Plano ${e.plano(l.planoId)?.nome ?? ''}'.trim(),
      null => 'Meta · aporte do mês',
    };
    final riscado = TextStyle(
      decoration: TextDecoration.lineThrough,
      decorationColor: p.contorno,
      color: p.contorno,
    );
    return InkWell(
      key: ValueKey('abrir-${item.id}'),
      onTap: eAporteDoMes(item)
          ? null
          : () => abrirFolhaItem(context, item: item),
      child: Container(
        constraints: const BoxConstraints(minHeight: 62),
        decoration: BoxDecoration(
          color: pulado ? p.fundo : p.superficie,
          border: Border(
            left: BorderSide(color: e.corDaMeta(meta), width: 4),
            bottom: BorderSide(color: p.suave),
          ),
        ),
        padding: const EdgeInsets.only(left: 4, right: 8),
        child: Row(
          children: [
            CirculoDeCheck(
              key: ValueKey('confirmar-${item.id}'),
              value: somado,
              cor: e.corDaMeta(meta),
              tracejado: pulado,
              rotulo: meta.nome,
              onChanged: !pode || pulado
                  ? null
                  : somado
                  ? () => e.desfazerAporte(meta, item)
                  : () => e.responderAportes(meta, somar: [item]),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: 2,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          meta.nome,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ).merge(pulado ? riscado : null),
                        ),
                      ),
                      if (pulado)
                        Container(
                          margin: const EdgeInsets.only(left: 6),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: p.campo,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            'pulado',
                            style: context.pequeno.copyWith(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                    ],
                  ),
                  Text(
                    pulado
                        ? '$origem · fora deste mês'
                        : somado
                        ? '$origem · somado na meta'
                        : pode
                        ? origem
                        : '$origem · previsto',
                    style: context.pequeno,
                  ),
                ],
              ),
            ),
            Text(
              reais(e.valorNaAba(item)),
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ).merge(pulado ? riscado : null),
            ),
            if (pode && !somado)
              TextButton(
                key: ValueKey(
                  pulado ? 'desfazer-${item.id}' : 'pular-${item.id}',
                ),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                onPressed: () => pulado
                    ? e.desfazerAporte(meta, item)
                    : e.pularAporte(meta, item),
                child: Text(pulado ? 'Desfazer' : 'Pular'),
              )
            else
              const SizedBox(width: 12),
          ],
        ),
      ),
    );
  }
}
