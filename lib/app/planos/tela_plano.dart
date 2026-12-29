import 'dart:math';

import 'package:flutter/material.dart';

import '../ajuda.dart';
import '../../domain/calculos.dart';
import '../../domain/modelos.dart';
import '../../domain/planos.dart';
import '../estado.dart';
import '../formato.dart';
import '../metas/tela_meta.dart';
import '../tema.dart';
import 'aportes.dart';
import 'form_linha.dart';
import 'form_plano.dart';
import 'tela_planos.dart';

/// A página do plano: resumo, os próximos 12 meses, cada linha e os marcos.
class TelaPlano extends StatelessWidget {
  const TelaPlano({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context) {
    final e = Escopo.de(context);
    final plano = e.plano(id);
    if (plano == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) Navigator.maybePop(context);
      });
      return const Scaffold();
    }
    final p = context.paleta;
    final hoje = e.mesInicial;
    final linhas = e.linhasDo(id);
    final r = resumoDoPlano(linhas, e.itensDosPlanos, hoje, meta: e.meta);
    final eventos = proximosEventos(
      linhas,
      e.itensDosPlanos,
      hoje,
      meta: e.meta,
    ).take(5);
    return Scaffold(
      appBar: AppBar(
        title: Text(plano.nome),
        actions: [
          const BotaoAjuda(Ajuda.planos),
          IconButton(
            tooltip: 'Editar plano',
            onPressed: () => abrirFormPlano(context, plano: plano),
            icon: const Icon(Icons.edit_outlined),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Container(
            key: const ValueKey('plano-resumo'),
            color: p.campo,
            padding: const EdgeInsets.all(20),
            child: Row(
              spacing: 16,
              children: [
                Icon(iconeDoPlano(plano), size: 44, color: p.texto),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 4,
                    children: [
                      Text(
                        '${curtoComSimbolo(r.esteMes)} em ${nomeDoMes(hoje)}',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        [
                          'Pago ${curtoComSimbolo(r.pago)}',
                          if (r.guardado > 0)
                            'guardado ${curtoComSimbolo(r.guardado)}',
                        ].join(' · '),
                        style: context.pequeno,
                      ),
                      Text(
                        r.falta == null
                            ? 'Tem linha sem fim'
                            : 'Falta ${curtoComSimbolo(r.falta!)}',
                        style: context.pequeno,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text('Próximos 12 meses', style: display(18)),
          const SizedBox(height: 12),
          _Linha12Meses(linhas: linhas, estado: e, de: hoje),
          const SizedBox(height: 24),
          Text('Linhas', style: display(18)),
          for (final (i, l) in linhas.indexed)
            _BlocoLinha(linha: l, cor: corDaLinha(i), estado: e),
          if (eventos.isNotEmpty) ...[
            const SizedBox(height: 24),
            Text('Próximos marcos', style: display(18)),
            const SizedBox(height: 4),
            for (final ev in eventos)
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: SizedBox(
                  width: 96,
                  child: Text(
                    mesCurto(ev.mes),
                    maxLines: 1,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                title: Text(ev.nome),
                trailing: ev.valor == null
                    ? null
                    : Text(curtoComSimbolo(ev.valor!)),
              ),
          ],
        ],
      ),
    );
  }
}

/// Barras empilhadas por linha nos próximos 12 meses.
class _Linha12Meses extends StatelessWidget {
  const _Linha12Meses({
    required this.linhas,
    required this.estado,
    required this.de,
  });

  final List<LinhaPlano> linhas;
  final AppEstado estado;
  final Competencia de;

  @override
  Widget build(BuildContext context) {
    final p = context.paleta;
    final meses = previstoPorMes(linhas, de, 12, meta: estado.metaDaLinha);
    final totais = [
      for (final m in meses) m.values.fold<int>(0, (a, b) => a + b),
    ];
    final maior = totais.fold<int>(1, max);
    const altura = 96.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        SizedBox(
          height: altura + 24,
          child: Row(
            key: const ValueKey('plano-12-meses'),
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: 4,
            children: [
              for (final (k, m) in meses.indexed)
                Expanded(
                  child: Semantics(
                    label:
                        '${nomeDoMes(de.somar(k))}: '
                        '${curtoComSimbolo(totais[k])}',
                    child: Column(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (maior - totais[k] > 0)
                                Spacer(flex: maior - totais[k]),
                              for (final (i, l)
                                  in linhas.indexed.toList().reversed)
                                if (m[l.id] case final v? when v > 0)
                                  Expanded(
                                    flex: v,
                                    child: ColoredBox(color: corDaLinha(i)),
                                  ),
                            ],
                          ),
                        ),
                        if (m.isEmpty) Container(height: 2, color: p.trilho),
                        const SizedBox(height: 4),
                        Text(
                          mesCurto(de.somar(k)).substring(0, 3),
                          style: TextStyle(fontSize: 10, color: p.secundario),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        Wrap(
          spacing: 12,
          runSpacing: 4,
          children: [
            for (final (i, l) in linhas.indexed)
              Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 6,
                children: [
                  Marca(corDaLinha(i), lado: 10),
                  Text(l.nome, style: context.pequeno),
                ],
              ),
          ],
        ),
      ],
    );
  }
}

class _BlocoLinha extends StatelessWidget {
  const _BlocoLinha({
    required this.linha,
    required this.cor,
    required this.estado,
  });

  final LinhaPlano linha;
  final Color cor;
  final AppEstado estado;

  @override
  Widget build(BuildContext context) {
    final p = context.paleta;
    final hoje = estado.mesInicial;
    final a = andamentoDaLinha(linha, estado.itensDosPlanos, hoje);
    final meta = estado.meta(linha.metaId);
    final situacao = situacaoNoMes(
      linha,
      estado.itensDosPlanos,
      hoje,
      meta: estado.metaDaLinha(linha),
    );
    final List<String> detalhes = switch (linha.tipo) {
      TipoLinha.mensal => [
        if (a.total != null)
          '${a.pagas} de ${a.total} pagas'
        else
          '${a.pagas} pagas · sem fim',
        'pago ${curtoComSimbolo(a.pago)}',
        if (a.falta != null) 'falta ${curtoComSimbolo(a.falta!)}',
        if (linha.fim != null) 'termina ${mesCurto(linha.fim!)}',
        if (situacao != SituacaoNoMes.semPedido)
          '${mesCurto(hoje)}: ${switch (situacao) {
            SituacaoNoMes.naoLancado => 'não lançado',
            SituacaoNoMes.pago => 'pago',
            _ => 'a pagar',
          }}',
      ],
      TipoLinha.datas => [
        '${a.pagas} de ${a.total} pagas',
        'falta ${curtoComSimbolo(a.falta ?? 0)}',
        if (a.proxima != null) 'próxima ${mesCurto(a.proxima!)}',
      ],
      TipoLinha.juntar => [
        if (meta == null)
          'meta excluída'
        else ...[
          '${curtoComSimbolo(meta.atual)} de ${curtoComSimbolo(meta.alvo)}',
          if (meta.prazo != null) 'até ${mesCurto(meta.prazo!)}',
          if (linha.valor > 0) 'guardando ${curtoComSimbolo(linha.valor)}/mês',
        ],
      ],
    };
    final progresso = switch (linha.tipo) {
      TipoLinha.juntar when meta != null => progressoDaMeta(
        meta.atual,
        meta.alvo,
      ),
      _ when (a.total ?? 0) > 0 => a.pagas / a.total!,
      _ => null,
    };
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Material(
        color: p.superficie,
        shape: Border.all(color: p.trilho),
        child: InkWell(
          key: ValueKey('linha-${linha.id}'),
          onTap: meta == null
              ? null
              : () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => TelaMeta(id: meta.id),
                  ),
                ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 6,
              children: [
                Row(
                  spacing: 8,
                  children: [
                    Marca(cor, lado: 10),
                    Expanded(
                      child: Text(
                        linha.nome,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(nomesDoTipo[linha.tipo]!, style: context.pequeno),
                  ],
                ),
                if (progresso != null)
                  Barra(
                    valor: ocultarValores ? 0 : progresso.clamp(0, 1),
                    cor: p.texto,
                    trilho: p.trilho,
                    altura: 4,
                  ),
                Text(detalhes.join(' · '), style: context.pequeno),
                if (linha.tipo == TipoLinha.datas)
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      for (final (m, v) in linha.datas)
                        Chip(
                          visualDensity: VisualDensity.compact,
                          label: Text('${mesCurto(m)} ${curto(v)}'),
                          avatar: Icon(
                            _pagoEm(m) ? Icons.check : Icons.schedule,
                            size: 16,
                          ),
                        ),
                    ],
                  ),
                if (meta != null) AportesAConfirmar(meta: meta),
              ],
            ),
          ),
        ),
      ),
    );
  }

  bool _pagoEm(Competencia m) =>
      itemDaLinhaNoMes(linha.id, estado.itensDosPlanos, m)?.pago ?? false;
}
