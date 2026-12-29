import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../ajuda.dart';
import '../../domain/calculos.dart';
import '../../domain/dinheiro.dart';
import '../../domain/modelos.dart';
import '../busca/tela_busca.dart';
import '../casa/resumo_casa.dart';
import '../casa/tela_cotas.dart';
import '../estado.dart';
import '../formato.dart';
import '../graficos.dart';
import '../mais/backup_diario.dart';
import '../mais/tela_atualizacao.dart';
import '../seletor_mes.dart';
import '../tema.dart';
import 'folha_item.dart';
import 'aportes_previstos.dart';
import 'linha_item.dart';
import 'parcelas_futuras.dart';

class TelaMes extends StatelessWidget {
  const TelaMes({super.key});

  @override
  Widget build(BuildContext context) {
    final e = Escopo.de(context);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _CabecalhoMes(estado: e),
            _Abas(estado: e),
            Expanded(child: _ListaDoMes(key: ValueKey('${e.aba.id}-${e.mes}'))),
          ],
        ),
      ),
    );
  }
}

const _tudo = 'Tudo';
const _cartoes = 'Cartões';

/// Lista do mês em abas: Tudo, Cartões e cada categoria com itens.
class _ListaDoMes extends StatefulWidget {
  const _ListaDoMes({super.key});

  @override
  State<_ListaDoMes> createState() => _ListaDoMesState();
}

class _ListaDoMesState extends State<_ListaDoMes>
    with TickerProviderStateMixin {
  TabController? _controle;
  List<String> _abas = const [];

  @override
  void dispose() {
    _controle?.dispose();
    super.dispose();
  }

  TabController _controleDe(List<String> abas) {
    if (_controle != null && listEquals(abas, _abas)) return _controle!;
    final aberta = _controle == null ? _tudo : _abas[_controle!.index];
    _controle?.dispose();
    _abas = abas;
    return _controle = TabController(
      length: abas.length,
      initialIndex: abas.contains(aberta) ? abas.indexOf(aberta) : 0,
      vsync: this,
    );
  }

  @override
  Widget build(BuildContext context) {
    final e = Escopo.de(context);
    final aportes = e.aportesPrevistos(e.aba);
    final deAporte = {for (final i in aportes) i.id};
    final soltos = [
      for (final i in e.itensDa(e.aba))
        if ((i.cartaoId == null || e.faturaDe(i.cartaoId) == null) &&
            !deAporte.contains(i.id))
          i,
    ]..sort((a, b) => e.valorNaAba(b).compareTo(e.valorNaAba(a)));
    final faturas = e.faturasDa(e.aba)
      ..sort((a, b) => b.valor.compareTo(a.valor));
    final noCartao = [for (final f in faturas) ...f.itens]
      ..sort((a, b) => b.valor.compareTo(a.valor));
    final presentes = {
      for (final i in [...soltos, ...noCartao]) i.categoria,
    };
    final categorias = [
      for (final c in e.categorias)
        if (presentes.contains(c)) c,
      for (final c in presentes)
        if (!e.categorias.contains(c)) c,
    ];
    final abas = [_tudo, if (faturas.isNotEmpty) _cartoes, ...categorias];
    final gastoNa = {
      for (final c in categorias)
        c: [...soltos, ...noCartao]
            .where((i) => i.categoria == c)
            .fold<int>(0, (s, i) => s + e.valorNaAba(i)),
    };
    bool passou(String c) => e.tetos[c] != null && gastoNa[c]! > e.tetos[c]!;
    final controle = _controleDe(abas);
    return NestedScrollView(
      headerSliverBuilder: (context, _) => [
        SliverToBoxAdapter(
          child: Column(
            children: [
              if (e.versaoNova case final v?) AvisoDeVersao(manifesto: v),
              if (e.backupDiario?.erro != null) const AvisoDeBackup(),
              if (!e.mesCriado) _CriarMes(estado: e),
              if (e.aba.tipo == TipoMembro.casa)
                const ResumoCasa()
              else
                ResumoMembro(membro: e.aba),
            ],
          ),
        ),
        SliverOverlapAbsorber(
          handle: NestedScrollView.sliverOverlapAbsorberHandleFor(context),
          sliver: SliverPersistentHeader(
            pinned: true,
            delegate: _CabecaDasAbas(
              cor: context.paleta.fundo,
              barra: TabBar(
                controller: controle,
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
                unselectedLabelStyle: const TextStyle(
                  fontFamily: 'Manrope',
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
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
                  for (final a in abas)
                    Tab(
                      child: Row(
                        spacing: 8,
                        children: [
                          if (a != _tudo && a != _cartoes)
                            Marca(e.corDaCategoria(a), lado: 10),
                          Text(a),
                          if (a != _tudo && a != _cartoes && passou(a))
                            Icon(
                              Icons.error_outline,
                              key: ValueKey('passou-$a'),
                              size: 16,
                              color: context.paleta.alerta,
                              semanticLabel: 'passou do teto',
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
      body: TabBarView(
        controller: controle,
        children: [
          for (final a in abas)
            _Pagina(
              key: PageStorageKey(a),
              linhas: switch (a) {
                _tudo => [
                  ..._tudoNoMes(e, soltos, faturas),
                  ...secaoDeAportes(e, aportes),
                ],
                _cartoes => [for (final f in faturas) ..._fatura(f)],
                _ => [
                  if (e.tetos[a] case final teto?)
                    _Teto(
                      key: ValueKey('teto-$a'),
                      gasto: gastoNa[a]!,
                      teto: teto,
                      cor: e.corDaCategoria(a),
                    ),
                  for (final i in soltos)
                    if (i.categoria == a)
                      LinhaItem(key: ValueKey(i.id), item: i),
                  for (final i in noCartao)
                    if (i.categoria == a)
                      LinhaItem(key: ValueKey(i.id), item: i),
                ],
              },
            ),
        ],
      ),
    );
  }

  List<Widget> _fatura(FaturaNaAba f) => [
    LinhaFatura(key: ValueKey('f-${f.cartao.id}'), fatura: f),
    for (final i in [...f.itens]..sort((a, b) => b.valor.compareTo(a.valor)))
      LinhaItem(key: ValueKey(i.id), item: i, recuado: true),
  ];

  List<Widget> _tudoNoMes(
    AppEstado e,
    List<Item> soltos,
    List<FaturaNaAba> faturas,
  ) {
    if (soltos.isEmpty && faturas.isEmpty) return const [];
    final casa = e.aba.tipo == TipoMembro.casa;
    final grupos = <String, List<Item>>{};
    for (final i in soltos) {
      final grupo = casa && i.dividido ? '÷ Divididos' : i.categoria;
      grupos.putIfAbsent(grupo, () => []).add(i);
    }
    return [
      for (final g in grupos.entries) ...[
        TituloGrupo(
          g.key,
          total: e.somaNaAba(g.value),
          cor: e.categorias.contains(g.key) ? e.corDaCategoria(g.key) : null,
        ),
        for (final i in g.value) LinhaItem(key: ValueKey(i.id), item: i),
      ],
      if (faturas.isNotEmpty) ...[
        TituloGrupo(
          _cartoes,
          total: faturas.fold<int>(0, (s, f) => s + f.valor),
        ),
        for (final f in faturas) ..._fatura(f),
      ],
    ];
  }
}

/// Quanto da categoria já foi gasto no mês contra o teto dela.
class _Teto extends StatelessWidget {
  const _Teto({
    super.key,
    required this.gasto,
    required this.teto,
    required this.cor,
  });

  final Centavos gasto;
  final Centavos teto;
  final Color cor;

  @override
  Widget build(BuildContext context) {
    final p = context.paleta;
    final passou = gasto > teto;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Caixa(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Teto do mês',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                Flexible(
                  child: Text(
                    '${curtoComSimbolo(gasto)} de ${curtoComSimbolo(teto)}',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            Barra(
              valor: ocultarValores ? 0 : gasto / teto,
              cor: passou ? p.alerta : cor,
              trilho: p.trilho,
              altura: 6,
            ),
            Text(
              passou
                  ? 'Passou ${curtoComSimbolo(gasto - teto)} do teto'
                  : 'Sobram ${curtoComSimbolo(teto - gasto)}',
              style: TextStyle(
                fontSize: 13,
                fontWeight: passou ? FontWeight.w600 : FontWeight.w400,
                color: passou ? p.alerta : p.secundario,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Pagina extends StatelessWidget {
  const _Pagina({super.key, required this.linhas});

  final List<Widget> linhas;

  @override
  Widget build(BuildContext context) => CustomScrollView(
    key: key,
    slivers: [
      SliverOverlapInjector(
        handle: NestedScrollView.sliverOverlapAbsorberHandleFor(context),
      ),
      if (linhas.isEmpty)
        const SliverToBoxAdapter(child: _MesVazio())
      else
        SliverPadding(
          padding: const EdgeInsets.only(top: 4, bottom: folgaDaBarra),
          sliver: SliverList.list(children: linhas),
        ),
    ],
  );
}

class _MesVazio extends StatelessWidget {
  const _MesVazio();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(32),
    child: Column(
      spacing: 12,
      children: [
        Icon(
          Icons.receipt_long_outlined,
          size: 40,
          color: context.paleta.contorno,
        ),
        const Text('Nenhum item neste mês.', textAlign: TextAlign.center),
        OutlinedButton(
          onPressed: () => abrirFolhaItem(context),
          child: const Text('Adicionar item'),
        ),
      ],
    ),
  );
}

class _CabecaDasAbas extends SliverPersistentHeaderDelegate {
  _CabecaDasAbas({required this.barra, required this.cor});

  final TabBar barra;
  final Color cor;

  @override
  double get minExtent => barra.preferredSize.height;

  @override
  double get maxExtent => barra.preferredSize.height;

  @override
  Widget build(BuildContext context, double desloc, bool sobreposto) =>
      ColoredBox(color: cor, child: barra);

  @override
  bool shouldRebuild(_CabecaDasAbas antigo) =>
      antigo.barra != barra || antigo.cor != cor;
}

class _CriarMes extends StatelessWidget {
  const _CriarMes({required this.estado});

  final AppEstado estado;

  @override
  Widget build(BuildContext context) {
    final e = estado;
    final anterior = nomeDoMes(e.mes.anterior());
    final falta = e.temMeses && !e.mesAnteriorCriado;
    return Card(
      margin: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              falta
                  ? 'Crie $anterior antes deste mês.'
                  : e.mesAnteriorCriado
                  ? 'Copia os recorrentes e avança as parcelas de $anterior.'
                  : 'Este mês ainda não foi criado.',
            ),
            if (!falta) ...[
              const SizedBox(height: 8),
              FilledButton(
                onPressed: e.criarMes,
                child: Text('Criar ${nomeDoMes(e.mes)}'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

Future<void> _escolherMes(BuildContext context, AppEstado e) async {
  final escolhido = await escolherMes(
    context,
    marcado: e.mes,
    minimo: e.primeiro,
  );
  if (escolhido != null) await e.irPara(escolhido);
}

class _CabecalhoMes extends StatelessWidget {
  const _CabecalhoMes({required this.estado});

  final AppEstado estado;

  @override
  Widget build(BuildContext context) {
    final partes = nomeDoMes(estado.mes).split(' ');
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Mês anterior',
            onPressed: estado.mes.compareTo(estado.primeiro) <= 0
                ? null
                : () => estado.irPara(estado.mes.anterior()),
            icon: const Icon(Icons.chevron_left),
          ),
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Semantics(
                    button: true,
                    label: 'Escolher mês',
                    child: InkWell(
                      onTap: () => _escolherMes(context, estado),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text.rich(
                            TextSpan(
                              text: partes.first,
                              style: display(26),
                              children: [
                                TextSpan(
                                  text: ' ${partes.last}',
                                  style: TextStyle(
                                    fontFamily: 'Manrope',
                                    fontSize: 15,
                                    fontWeight: FontWeight.w400,
                                    letterSpacing: 0,
                                    color: context.paleta.secundario,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Próximo mês',
                  onPressed: () => estado.irPara(estado.mes.proxima()),
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: ocultarValores ? 'Mostrar valores' : 'Ocultar valores',
            onPressed: estado.alternarOcultar,
            icon: Icon(
              ocultarValores
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
            ),
          ),
          const BotaoAjuda(Ajuda.mes),
          IconButton(
            tooltip: 'Buscar',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => const TelaBusca()),
            ),
            icon: const Icon(Icons.search),
          ),
        ],
      ),
    );
  }
}

class _Abas extends StatelessWidget {
  const _Abas({required this.estado});

  final AppEstado estado;

  @override
  Widget build(BuildContext context) {
    if (estado.abas.length < 2) return const SizedBox.shrink();
    final p = context.paleta;
    return Align(
      alignment: Alignment.centerLeft,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
        child: Row(
          spacing: 8,
          children: [
            for (final m in estado.abas)
              TextButton.icon(
                key: ValueKey('aba-${m.id}'),
                style: TextButton.styleFrom(
                  backgroundColor: m.id == estado.aba.id
                      ? p.texto
                      : p.superficie,
                  foregroundColor: m.id == estado.aba.id ? p.fundo : p.texto,
                  minimumSize: const Size(0, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                ),
                onPressed: () => estado.abrirAba(m.id),
                icon: Marca(Color(m.cor)),
                label: Text(
                  m.nome,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Painel do membro: anéis de gasto e pago, saldo e os totais do mês.
class ResumoMembro extends StatelessWidget {
  const ResumoMembro({super.key, required this.membro});

  final Membro membro;

  @override
  Widget build(BuildContext context) {
    final e = Escopo.de(context);
    final p = context.paleta;
    final t = e.totais(membro);
    final pctGasto = percentual(t.gastos + t.investimento, t.receita);
    final pctPago = percentual(t.pago, t.gastos);
    final historico = e.historico[membro.id] ?? const <int>[];
    final rotulos = [
      for (var k = historico.length - 1; k >= 0; k--)
        nomeDoMes(e.mes.somar(-k)).substring(0, 3).toLowerCase(),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(
        spacing: 12,
        children: [
          Container(
            decoration: decoracaoDoPainel(p),
            padding: const EdgeInsets.all(16),
            child: DefaultTextStyle.merge(
              style: TextStyle(color: p.painelTexto),
              child: Row(
                spacing: 16,
                children: [
                  Aneis(
                    valores: [
                      (
                        t.receita <= 0
                            ? 0
                            : (t.gastos + t.investimento) / t.receita,
                        Cores.lima,
                      ),
                      (
                        ocultarValores || t.gastos <= 0 ? 0 : t.pago / t.gastos,
                        Cores.ciano,
                      ),
                    ],
                    trilho: p.painelTrilho,
                    tamanho: 124,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          ocultarValores ? '••' : '$pctGasto%',
                          style: display(22),
                        ),
                        Text(
                          'comprometido',
                          style: TextStyle(
                            fontSize: 11,
                            color: p.painelSecundario,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 12,
                      children: [
                        Column(
                          key: const ValueKey('total-Saldo previsto'),
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 6,
                              children: [
                                Text(
                                  'Saldo previsto',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: p.painelSecundario,
                                  ),
                                ),
                                if (t.saldo < 0 && !ocultarValores)
                                  const Text(
                                    'negativo',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Cores.coral,
                                    ),
                                  ),
                              ],
                            ),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                reais(t.saldo),
                                style: display(
                                  26,
                                  cor: ocultarValores
                                      ? p.painelTexto
                                      : t.saldo < 0
                                      ? Cores.coral
                                      : Cores.lima,
                                ),
                              ),
                            ),
                          ],
                        ),
                        Row(
                          spacing: 8,
                          children: [
                            _Total(
                              'Receita',
                              reais(t.receita),
                              aoTocar: e.familiar
                                  ? null
                                  : () => Navigator.push(
                                      context,
                                      MaterialPageRoute<void>(
                                        builder: (_) => const TelaCotas(),
                                      ),
                                    ),
                            ),
                            _Total('Gastos', reais(t.gastos)),
                          ],
                        ),
                        Row(
                          spacing: 8,
                          children: [
                            _Total(
                              'Pago',
                              ocultarValores ? '••' : '$pctPago%',
                              cor: Cores.ciano,
                            ),
                            _Total('Investimento', reais(t.investimento)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (!ocultarValores && historico.any((v) => v > 0))
            Caixa(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Flexible(
                        child: Text(
                          'Últimos 6 meses',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      Text('gastos', style: context.pequeno),
                    ],
                  ),
                  Barras(
                    valores: historico,
                    rotulos: rotulos,
                    cor: p.trilho,
                    destaque: Color(membro.cor),
                    rotuloCor: p.secundario,
                    altura: 56,
                  ),
                ],
              ),
            ),
          ParcelasFuturas(membro: membro, cor: Color(membro.cor)),
        ],
      ),
    );
  }
}

class _Total extends StatelessWidget {
  const _Total(this.nome, this.valor, {this.aoTocar, this.cor});

  final String nome;
  final String valor;
  final VoidCallback? aoTocar;
  final Color? cor;

  @override
  Widget build(BuildContext context) => Expanded(
    child: InkWell(
      onTap: aoTocar,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 40),
        child: Column(
          key: ValueKey('total-$nome'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                nome,
                style: TextStyle(
                  fontSize: 12,
                  color: context.paleta.painelSecundario,
                  decoration: aoTocar == null ? null : TextDecoration.underline,
                ),
              ),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                valor,
                style: estiloValor.copyWith(fontSize: 15, color: cor),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
