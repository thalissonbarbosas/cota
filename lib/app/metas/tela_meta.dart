import 'package:flutter/material.dart';

import '../../domain/calculos.dart';
import '../../domain/dinheiro.dart';
import '../../domain/modelos.dart';
import '../campos.dart';
import '../estado.dart';
import '../formato.dart';
import '../seletor_mes.dart';
import '../tema.dart';
import '../planos/aportes.dart';
import 'fases_meta.dart';
import 'form_meta.dart';
import 'icones_meta.dart';

/// A página de uma meta: quanto terá na data escolhida e o aporte ideal.
class TelaMeta extends StatelessWidget {
  const TelaMeta({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context) {
    final e = Escopo.de(context);
    final meta = e.metas.where((m) => m.id == id).firstOrNull;
    if (meta == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) Navigator.maybePop(context);
      });
      return const Scaffold();
    }
    final p = context.paleta;
    final comFases = meta.fases.isNotEmpty;
    final aporte = comFases ? e.aporteDaMeta(meta) : meta.aporte;
    final recomendado = comFases ? null : e.recomendadoDaMeta(meta);
    final hoje = e.mesDeHoje;
    // Com fases, a conta começa no primeiro mês sem resposta, como nas fases.
    final contaDe = comFases ? e.inicioDaPrevisao(meta).anterior() : hoje;
    final prazo = meta.prazo;
    final atingida = meta.atual >= meta.alvo;
    return Scaffold(
      appBar: AppBar(
        title: Text(meta.nome),
        actions: [
          if (!e.deUmPlano(meta))
            IconButton(
              key: const ValueKey('pausar-meta'),
              tooltip: meta.pausada ? 'Retomar meta' : 'Pausar meta',
              onPressed: () => e.pausarMeta(meta, !meta.pausada),
              icon: Icon(
                meta.pausada
                    ? Icons.play_circle_outline
                    : Icons.pause_circle_outline,
              ),
            ),
          IconButton(
            tooltip: 'Editar meta',
            onPressed: () => abrirFormMeta(context, meta: meta),
            icon: const Icon(Icons.edit_outlined),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Container(
            color: p.campo,
            padding: const EdgeInsets.all(20),
            child: Row(
              spacing: 16,
              children: [
                Icon(iconeDaMeta(meta), size: 44, color: p.texto),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 4,
                    children: [
                      Text(
                        '${curtoComSimbolo(meta.atual)} de '
                        '${curtoComSimbolo(meta.alvo)}',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Barra(
                        valor: ocultarValores
                            ? 0
                            : progressoDaMeta(meta.atual, meta.alvo),
                        cor: p.texto,
                        trilho: p.trilho,
                        altura: 4,
                      ),
                      Text(
                        ocultarValores
                            ? ''
                            : '${percentual(meta.atual, meta.alvo)}% guardado',
                        style: TextStyle(fontSize: 13, color: p.secundario),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          AportesAConfirmar(meta: meta),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: const ValueKey('adicionar-na-meta'),
            icon: const Icon(Icons.add),
            label: const Text('Adicionar valor avulso'),
            onPressed: () => adicionarAvulso(context, e, meta),
          ),
          ListTile(
            key: const ValueKey('meta-prazo'),
            contentPadding: EdgeInsets.zero,
            title: const Text('Data da meta'),
            subtitle: Text(
              'Aportes a partir de ${nomeDoMes(contaDe.proxima())}',
            ),
            trailing: Text(
              prazo == null ? 'Escolher' : nomeDoMes(prazo),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            onTap: () async {
              final escolhido = await escolherMes(
                context,
                marcado: prazo ?? hoje.somar(12),
                minimo: hoje.proxima(),
              );
              if (escolhido != null) {
                await e.salvarMeta(meta.comPrazo(escolhido));
              }
            },
          ),
          const Divider(height: 1),
          const SizedBox(height: 16),
          if (!meta.pausada && !atingida) ...[
            FasesDaMeta(meta: meta),
            const Divider(height: 1),
            const SizedBox(height: 16),
          ],
          if (prazo != null)
            ..._projecao(context, meta, aporte, contaDe, prazo, atingida)
          else
            Text(
              atingida
                  ? 'Meta atingida.'
                  : aporte <= 0
                  ? 'Escolha a data da meta para ver quanto aportar por mês.'
                  : 'Com ${curtoComSimbolo(aporte)} por mês, chega em '
                        '${nomeDoMes(mesPrevistoDaMeta(meta, aporte, e.inicioDaPrevisao(meta))!)}. '
                        'Escolha uma data para ver o aporte ideal.',
              style: TextStyle(color: p.secundario),
            ),
          const SizedBox(height: 20),
          Text(
            meta.pausada
                ? 'Meta pausada: sem aporte a confirmar nem previsto no mês. '
                      'Toque em retomar para voltar.'
                : aporte > 0
                ? 'Aporte atual de ${curtoComSimbolo(aporte)} por mês: é o '
                      'valor do aporte a confirmar'
                      '${recomendado != null && recomendado > aporte ? '; para chegar no prazo, o recomendado é '
                                '${curtoComSimbolo(recomendado)} por mês' : ''}.'
                : 'Sem aporte: nada a confirmar nem previsto no mês. Edite a '
                      'meta para definir quanto guardar por mês.',
            style: TextStyle(fontSize: 13, color: p.secundario),
          ),
        ],
      ),
    );
  }

  List<Widget> _projecao(
    BuildContext context,
    Meta meta,
    Centavos aporte,
    Competencia hoje,
    Competencia prazo,
    bool atingida,
  ) {
    final p = context.paleta;
    final proj = projecaoDaMeta(meta, aporte, hoje, prazo);
    final sobra = proj.naData - meta.alvo;
    return [
      Text(
        'Em ${nomeDoMes(prazo)} você terá',
        style: TextStyle(color: p.secundario),
      ),
      Text(
        curtoComSimbolo(proj.naData),
        key: const ValueKey('meta-na-data'),
        style: display(34),
      ),
      const SizedBox(height: 4),
      Text(
        atingida
            ? 'Meta já atingida.'
            : sobra >= 0
            ? 'Chega na meta e sobram ${curtoComSimbolo(sobra)}.'
            : 'Faltam ${curtoComSimbolo(-sobra)} na data.',
        key: const ValueKey('meta-situacao'),
        style: TextStyle(
          fontWeight: FontWeight.w600,
          color: sobra >= 0 ? p.positivo : p.alerta,
        ),
      ),
      const SizedBox(height: 16),
      Row(
        spacing: 12,
        children: [
          Expanded(
            child: _Numero(
              chave: 'meta-ideal',
              rotulo: 'Aporte ideal por mês',
              valor: atingida ? '—' : curtoComSimbolo(proj.ideal),
            ),
          ),
          Expanded(
            child: _Numero(
              chave: 'meta-aporte',
              rotulo: 'Aporte atual',
              valor: curtoComSimbolo(aporte),
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      _Numero(
        chave: 'meta-meses',
        rotulo: 'Meses de aporte até a data',
        valor: '${proj.meses}',
      ),
      if (proj.meses > 0 && !ocultarValores) ...[
        const SizedBox(height: 20),
        _Grafico(meta: meta, aporte: aporte, hoje: hoje, meses: proj.meses),
      ],
    ];
  }
}

class _Numero extends StatelessWidget {
  const _Numero({
    required this.chave,
    required this.rotulo,
    required this.valor,
  });

  final String chave;
  final String rotulo;
  final String valor;

  @override
  Widget build(BuildContext context) {
    final p = context.paleta;
    return Container(
      color: p.campo,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 2,
        children: [
          Text(rotulo, style: TextStyle(fontSize: 13, color: p.secundario)),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              valor,
              key: ValueKey(chave),
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

/// Saldo previsto mês a mês, com a linha do alvo.
class _Grafico extends StatelessWidget {
  const _Grafico({
    required this.meta,
    required this.aporte,
    required this.hoje,
    required this.meses,
  });

  final Meta meta;
  final Centavos aporte;
  final Competencia hoje;
  final int meses;

  @override
  Widget build(BuildContext context) {
    final p = context.paleta;
    final passo = (meses / 12).ceil();
    final pontos = [
      for (var k = passo; k <= meses; k += passo) k,
      if (meses % passo != 0) meses,
    ];
    final fim = guardadoEm(meta, aporte, hoje, meses);
    final maior = [meta.alvo, fim, 1].reduce((a, b) => a > b ? a : b) * 1.1;
    const altura = 140.0;
    return Semantics(
      label:
          'Saldo previsto até ${curtoComSimbolo(fim)}, alvo '
          '${curtoComSimbolo(meta.alvo)}',
      child: Column(
        children: [
          SizedBox(
            height: altura,
            child: Stack(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  spacing: 4,
                  children: [
                    for (final k in pontos)
                      Expanded(
                        child: Container(
                          height:
                              altura *
                              guardadoEm(meta, aporte, hoje, k) /
                              maior,
                          color: k == meses ? p.texto : p.contorno,
                        ),
                      ),
                  ],
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: altura * meta.alvo / maior,
                  child: Container(height: 2, color: p.alerta),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Row(
            spacing: 4,
            children: [
              for (final k in pontos)
                Expanded(
                  child: Text(
                    mesCurto(hoje.somar(k)).substring(0, 3),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.clip,
                    style: TextStyle(fontSize: 11, color: p.secundario),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Pede um valor e soma no guardado da meta.
Future<void> adicionarAvulso(BuildContext context, AppEstado e, Meta m) async {
  final controle = TextEditingController();
  final valor = await showDialog<int>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, mudar) {
        final v = valorOuZero(controle.text) ?? 0;
        return AlertDialog(
          title: Text('Adicionar em ${m.nome}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CampoValor(
                key: const ValueKey('valor-avulso'),
                controle: controle,
                rotulo: 'Valor',
                aoMudar: () => mudar(() {}),
              ),
              const Text('Soma no guardado, sem mexer no aporte do mês.'),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              key: const ValueKey('confirmar-avulso'),
              onPressed: v > 0 ? () => Navigator.pop(c, v) : null,
              child: const Text('Adicionar'),
            ),
          ],
        );
      },
    ),
  );
  if (valor != null) await e.adicionarNaMeta(m, valor);
}
