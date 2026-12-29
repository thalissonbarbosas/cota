import 'package:flutter/material.dart';

import '../ajuda.dart';
import '../../domain/calculos.dart';
import '../../domain/dinheiro.dart';
import '../../domain/modelos.dart';
import '../estado.dart';
import '../formato.dart';
import '../graficos.dart';
import '../tema.dart';
import '../planos/aportes.dart';
import '../planos/form_plano.dart';
import '../planos/tela_planos.dart';
import 'form_meta.dart';
import 'icones_meta.dart';
import 'tela_meta.dart';

/// O vão entre os cartões de meta; a largura de cada um desconta ele.
const _vao = 12.0;

/// Metas e Planos na mesma aba do menu.
class TelaMetas extends StatefulWidget {
  const TelaMetas({super.key});

  @override
  State<TelaMetas> createState() => _TelaMetasState();
}

class _TelaMetasState extends State<TelaMetas> {
  bool _planos = false;

  Widget _alternar(BuildContext context) => SegmentedButton<bool>(
    key: const ValueKey('metas-ou-planos'),
    showSelectedIcon: false,
    style: const ButtonStyle(visualDensity: VisualDensity.compact),
    segments: const [
      ButtonSegment(value: false, label: Text('Metas')),
      ButtonSegment(value: true, label: Text('Planos')),
    ],
    selected: {_planos},
    onSelectionChanged: (s) => setState(() => _planos = s.single),
  );

  @override
  Widget build(BuildContext context) {
    final e = Escopo.de(context);
    if (_planos) {
      return Scaffold(
        appBar: AppBar(
          titleSpacing: 20,
          title: _alternar(context),
          actions: [
            const BotaoAjuda(Ajuda.planos),
            OutlinedButton(
              key: const ValueKey('novo-plano'),
              onPressed: () => abrirFormPlano(context),
              child: const Text('Novo plano'),
            ),
            const SizedBox(width: 20),
          ],
        ),
        body: const ListaDePlanos(),
      );
    }
    return DefaultTabController(
      key: ValueKey(e.abas.map((m) => m.id).join()),
      length: e.abas.length,
      child: Builder(
        builder: (context) => Scaffold(
          appBar: AppBar(
            titleSpacing: 20,
            title: _alternar(context),
            actions: [
              const BotaoAjuda(Ajuda.metas),
              OutlinedButton(
                onPressed: () => abrirFormMeta(
                  context,
                  donoId: e.abas[DefaultTabController.of(context).index].id,
                ),
                child: const Text('Nova meta'),
              ),
              const SizedBox(width: 20),
            ],
            bottom: e.abas.length < 2
                ? null
                : TabBar(
                    isScrollable: true,
                    tabAlignment: TabAlignment.start,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    labelColor: context.paleta.fundo,
                    unselectedLabelColor: context.paleta.texto,
                    labelStyle: const TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                    indicator: BoxDecoration(
                      color: context.paleta.texto,
                      borderRadius: BorderRadius.circular(raioLeve),
                    ),
                    indicatorSize: TabBarIndicatorSize.tab,
                    indicatorPadding: const EdgeInsets.symmetric(vertical: 6),
                    labelPadding: const EdgeInsets.symmetric(horizontal: 16),
                    splashFactory: NoSplash.splashFactory,
                    dividerColor: Colors.transparent,
                    tabs: [
                      for (final m in e.abas)
                        Tab(
                          child: Row(
                            spacing: 8,
                            children: [Marca(Color(m.cor)), Text(m.nome)],
                          ),
                        ),
                    ],
                  ),
          ),
          body: TabBarView(
            children: [
              for (final m in e.abas)
                ListView(
                  key: PageStorageKey('metas-${m.id}'),
                  padding: const EdgeInsets.only(top: 8, bottom: folgaDaBarra),
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: _Resumo(estado: e, membro: m),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: LayoutBuilder(
                        builder: (context, limites) => Wrap(
                          spacing: _vao,
                          runSpacing: _vao,
                          children: [
                            for (final meta in e.metas)
                              if (meta.membroId == m.id)
                                _Arrastavel(
                                  meta: meta,
                                  largura: (limites.maxWidth - _vao) / 2,
                                  aoSoltar: (de) => e.moverMeta(de, meta),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    spacing: 6,
                                    children: [
                                      _BlocoMeta(
                                        meta: meta,
                                        estado: e,
                                        cor: e.corDaMeta(meta),
                                      ),
                                      AportesAConfirmar(
                                        meta: meta,
                                        compacto: true,
                                      ),
                                    ],
                                  ),
                                ),
                          ],
                        ),
                      ),
                    ),
                    if (e.metas.where((x) => x.membroId == m.id).length > 1)
                      Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: Text(
                          'Segure uma meta e arraste para mudar a ordem',
                          textAlign: TextAlign.center,
                          style: context.pequeno,
                        ),
                      ),
                    if (!e.metas.any((x) => x.membroId == m.id))
                      Padding(
                        padding: const EdgeInsets.all(32),
                        child: Column(
                          spacing: 12,
                          children: [
                            Icon(
                              Icons.savings_outlined,
                              size: 40,
                              color: context.paleta.contorno,
                            ),
                            Text('${m.nome} ainda não tem metas.'),
                            OutlinedButton(
                              onPressed: () =>
                                  abrirFormMeta(context, donoId: m.id),
                              child: const Text('Nova meta'),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BlocoMeta extends StatelessWidget {
  const _BlocoMeta({
    required this.meta,
    required this.estado,
    required this.cor,
  });

  final Color cor;
  final Meta meta;
  final AppEstado estado;

  @override
  Widget build(BuildContext context) {
    final aporte = estado.aporteDaMeta(meta);
    final inicio = estado.inicioDaPrevisao(meta);
    final fase = meta.pausada
        ? null
        : meta.fases.where((f) => f.contem(inicio)).firstOrNull;
    final recomendado =
        meta.atual >= meta.alvo || meta.pausada || meta.fases.isNotEmpty
        ? null
        : estado.recomendadoDaMeta(meta);
    // Pausada: capa cinza, sem degradê.
    final cor = meta.pausada ? context.paleta.contorno : this.cor;
    final previsto = mesPrevistoDaMeta(
      meta,
      aporte,
      estado.inicioDaPrevisao(meta),
    );
    final quando = meta.atual >= meta.alvo
        ? 'meta atingida'
        : meta.pausada
        ? 'pausada'
        : meta.prazo != null
        ? 'até ${mesCurto(meta.prazo!)}'
        : previsto == null
        ? 'sem aporte'
        : 'previsto ${mesCurto(previsto)}';
    final p = context.paleta;
    final frente = sobre(cor);
    return Caixa(
      key: ValueKey('meta-${meta.id}'),
      padding: EdgeInsets.zero,
      aoTocar: () => Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => TelaMeta(id: meta.id))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 84,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              gradient: gradienteDe(cor, ligado: meta.degrade && !meta.pausada),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: frente.withValues(alpha: .2),
                    borderRadius: BorderRadius.circular(raioLeve),
                  ),
                  child: Icon(iconeDaMeta(meta), size: 22, color: frente),
                ),
                Expanded(
                  child: Align(
                    alignment: Alignment.topRight,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: meta.prazo == null
                          ? null
                          : Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: frente.withValues(alpha: .2),
                                borderRadius: BorderRadius.circular(raioLeve),
                              ),
                              child: Text(
                                mesCurto(meta.prazo!),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: frente,
                                ),
                              ),
                            ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 6,
              children: [
                Text(
                  meta.nome,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Barra(
                  valor: ocultarValores
                      ? 0
                      : progressoDaMeta(meta.atual, meta.alvo),
                  cor: cor,
                  trilho: p.trilho,
                  altura: 6,
                ),
                Text(
                  '${curto(meta.atual)} de ${curto(meta.alvo)}'
                  '${ocultarValores ? '' : ' · ${percentual(meta.atual, meta.alvo)}%'}\n'
                  '${fase != null
                      ? 'agora ${curto(aporte)}/mês até ${mesCurto(fase.fim)}\n'
                            'depois ${curto(aporteDoMes(meta, fase.fim.proxima(), desde: inicio))}/mês · '
                      : meta.pausada
                      ? ''
                      : 'atual ${curto(aporte)}/mês · '}$quando'
                  '${recomendado == null ? '' : '\nrecomendado ${curto(recomendado)}/mês'}',
                  style: TextStyle(fontSize: 12, color: p.secundario),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Quanto o membro já guardou nas metas e o aporte do mês.
class _Resumo extends StatelessWidget {
  const _Resumo({required this.estado, required this.membro});

  final AppEstado estado;
  final Membro membro;

  @override
  Widget build(BuildContext context) {
    final p = context.paleta;
    final metas = [
      for (final m in estado.metas)
        if (m.membroId == membro.id) m,
    ];
    final guardado = metas.fold<Centavos>(0, (s, m) => s + m.atual);
    final alvo = metas.fold<Centavos>(0, (s, m) => s + m.alvo);
    return Caixa(
      key: const ValueKey('resumo-metas'),
      child: Row(
        spacing: 12,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text('Guardado em metas', style: context.pequeno),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(curtoComSimbolo(guardado), style: display(24)),
                ),
                Text(
                  [
                    if (alvo > 0) 'de ${curto(alvo)}',
                    'aporte ${curto(metas.fold<Centavos>(0, (s, m) => s + estado.aporteDaMeta(m)))}/mês',
                  ].join(' · '),
                  style: context.pequeno,
                ),
              ],
            ),
          ),
          if (alvo > 0)
            Aneis(
              valores: [
                (
                  ocultarValores ? 0 : progressoDaMeta(guardado, alvo),
                  Color(membro.cor),
                ),
              ],
              trilho: p.trilho,
              tamanho: 64,
              espessura: 7,
              child: Text(
                ocultarValores ? '••' : '${percentual(guardado, alvo)}%',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Uma meta da grade que dá para segurar e soltar sobre outra para trocar
/// de lugar.
class _Arrastavel extends StatelessWidget {
  const _Arrastavel({
    required this.meta,
    required this.largura,
    required this.aoSoltar,
    required this.child,
  });

  final Meta meta;
  final double largura;
  final ValueChanged<Meta> aoSoltar;
  final Widget child;

  @override
  Widget build(BuildContext context) => DragTarget<Meta>(
    onWillAcceptWithDetails: (d) => d.data.id != meta.id,
    onAcceptWithDetails: (d) => aoSoltar(d.data),
    builder: (context, chegando, _) => LongPressDraggable<Meta>(
      key: ValueKey('arrastar-${meta.id}'),
      data: meta,
      hapticFeedbackOnStart: true,
      feedback: Material(
        color: Colors.transparent,
        child: Transform.rotate(
          angle: -.03,
          child: Opacity(
            opacity: .92,
            child: SizedBox(width: largura, child: child),
          ),
        ),
      ),
      childWhenDragging: SizedBox(
        width: largura,
        child: Opacity(opacity: .25, child: child),
      ),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: largura,
        foregroundDecoration: chegando.isEmpty
            ? null
            : BoxDecoration(
                borderRadius: BorderRadius.circular(raioCartao),
                border: Border.all(color: context.paleta.texto, width: 2),
              ),
        child: child,
      ),
    ),
  );
}
