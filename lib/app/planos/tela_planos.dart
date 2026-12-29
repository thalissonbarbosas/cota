import 'package:flutter/material.dart';

import '../../domain/calculos.dart';
import '../../domain/planos.dart';
import '../estado.dart';
import '../formato.dart';
import '../mais/form_membro.dart';
import '../metas/icones_meta.dart';
import '../tema.dart';
import 'form_plano.dart';
import 'tela_plano.dart';

IconData iconeDoPlano(Plano p) =>
    (iconesDeMeta[p.icone] ?? iconesDeMeta['casa']!).$1;

Color corDaLinha(int i) => Color(coresDeMembro[i % coresDeMembro.length]);

/// Os planos, um cartão por plano.
class ListaDePlanos extends StatelessWidget {
  const ListaDePlanos({super.key});

  @override
  Widget build(BuildContext context) {
    final e = Escopo.de(context);
    final p = context.paleta;
    if (e.planos.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(32),
        children: [
          Icon(Icons.map_outlined, size: 40, color: p.contorno),
          const SizedBox(height: 12),
          const Text(
            'Junte num plano o que você paga todo mês, os pagamentos em '
            'datas e o que precisa juntar, como um terreno ou um '
            'apartamento. Os itens continuam no mês como sempre.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          Center(
            child: OutlinedButton(
              onPressed: () => abrirFormPlano(context),
              child: const Text('Novo plano'),
            ),
          ),
        ],
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, folgaDaBarra),
      children: [
        for (final plano in e.planos)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _CartaoPlano(plano: plano, estado: e),
          ),
      ],
    );
  }
}

class _CartaoPlano extends StatelessWidget {
  const _CartaoPlano({required this.plano, required this.estado});

  final Plano plano;
  final AppEstado estado;

  @override
  Widget build(BuildContext context) {
    final hoje = estado.mesInicial;
    final r = resumoDoPlano(
      estado.linhasDo(plano.id),
      estado.itensDosPlanos,
      hoje,
      meta: estado.meta,
    );
    final pendentes = estado.aportesDoPlano(plano.id).length;
    final cor = estado.corDoPlano(plano);
    final frente = sobre(cor);
    final apagado = frente.withValues(alpha: .8);
    final vidro = frente.withValues(alpha: .2);
    final total = r.falta == null ? null : r.pago + r.guardado + r.falta!;
    Widget etiqueta(String texto) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: vidro,
        borderRadius: BorderRadius.circular(raioLeve),
      ),
      child: Text(
        texto,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: frente,
        ),
      ),
    );
    return Caixa(
      key: ValueKey('plano-${plano.id}'),
      padding: const EdgeInsets.all(16),
      decoracao: BoxDecoration(
        gradient: gradienteDe(cor, ligado: plano.degrade),
      ),
      aoTocar: () => Navigator.push(
        context,
        MaterialPageRoute<void>(builder: (_) => TelaPlano(id: plano.id)),
      ),
      child: DefaultTextStyle.merge(
        style: TextStyle(color: frente),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: vidro,
                    borderRadius: BorderRadius.circular(raioLeve),
                  ),
                  child: Icon(iconeDoPlano(plano), size: 24, color: frente),
                ),
                const Spacer(),
                if (pendentes > 0)
                  etiqueta(
                    '$pendentes ${pendentes == 1 ? 'aporte' : 'aportes'} '
                    'a confirmar',
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(plano.nome, style: display(20, cor: frente)),
            Text(
              '${curtoComSimbolo(r.esteMes)} em ${mesCurto(hoje)}',
              style: TextStyle(fontSize: 13, color: apagado),
            ),
            if (total != null && total > 0) ...[
              const SizedBox(height: 6),
              Barra(
                valor: ocultarValores ? 0 : (r.pago + r.guardado) / total,
                cor: frente,
                trilho: vidro,
                altura: 6,
              ),
            ],
            const SizedBox(height: 2),
            Text(
              total == null || total <= 0
                  ? [
                      'pago ${curto(r.pago)}',
                      if (r.guardado > 0) 'guardado ${curto(r.guardado)}',
                    ].join(' · ')
                  : '${curto(r.pago + r.guardado)} de ${curto(total)}'
                        '${ocultarValores ? '' : ' · ${percentual(r.pago + r.guardado, total)}%'}',
              style: TextStyle(fontSize: 13, color: apagado),
            ),
          ],
        ),
      ),
    );
  }
}
