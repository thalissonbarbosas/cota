import 'package:flutter/material.dart';

import '../../domain/calculos.dart';
import '../../domain/modelos.dart';
import '../campos.dart';
import '../estado.dart';
import '../formato.dart';
import '../seletor_mes.dart';
import '../tema.dart';

/// As fases do aporte da meta: meses com valor fixo e, depois, o calculado
/// até a data (ou o aporte da meta, sem data).
class FasesDaMeta extends StatelessWidget {
  const FasesDaMeta({super.key, required this.meta});

  final Meta meta;

  @override
  Widget build(BuildContext context) {
    final e = Escopo.de(context);
    final p = context.paleta;
    final fases = [...meta.fases]..sort((a, b) => a.inicio.compareTo(b.inicio));
    final prazo = meta.prazo;
    final desde = e.inicioDaPrevisao(meta);
    final fora = foraDasFases(meta, desde);
    final fim = fimDasFases(meta);
    // O automático começa depois da última fase; antes dela, mês sem fase
    // pede o aporte da meta.
    final livres = prazo == null || fim == null
        ? null
        : [
            for (
              var m = fim.proxima();
              m.compareTo(prazo) <= 0;
              m = m.proxima()
            )
              m,
          ];
    final semFase = fim == null
        ? const <Competencia>[]
        : [
            for (var m = desde; m.compareTo(fim) <= 0; m = m.proxima())
              if (!fases.any((f) => f.contem(m))) m,
          ];
    return Column(
      key: const ValueKey('fases-meta'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Fases do aporte',
          style: TextStyle(fontSize: 13, color: p.secundario),
        ),
        if (prazo != null && fases.isNotEmpty) ...[
          const SizedBox(height: 8),
          _Linha(desde: desde, prazo: prazo, fases: fases),
        ],
        for (final f in fases)
          ListTile(
            key: ValueKey('fase-${f.inicio.chave}'),
            contentPadding: EdgeInsets.zero,
            title: Text(_trecho(f.inicio, f.fim)),
            subtitle: Text(
              '${f.meses} ${f.meses == 1 ? 'mês' : 'meses'} · fixo',
            ),
            trailing: Text(
              reais(f.valor),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            onTap: () => _abrir(context, e, fase: f),
          ),
        if (semFase.isNotEmpty)
          ListTile(
            key: const ValueKey('fase-sem'),
            contentPadding: EdgeInsets.zero,
            title: Text(
              semFase.length == 1
                  ? mesCurto(semFase.single)
                  : '${semFase.length} meses sem fase',
            ),
            subtitle: const Text('aporte atual da meta'),
            trailing: Text(
              reais(meta.aporte),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        if (fases.isNotEmpty)
          ListTile(
            key: const ValueKey('fase-depois'),
            contentPadding: EdgeInsets.zero,
            title: Text(
              livres == null
                  ? 'Fora das fases'
                  : livres.isEmpty
                  ? 'Sem meses fora das fases'
                  : _trecho(livres.first, livres.last),
            ),
            subtitle: Text(
              prazo == null
                  ? 'aporte da meta'
                  : 'calculado para chegar em ${nomeDoMes(prazo)}',
            ),
            trailing: Text(
              livres?.isEmpty ?? false ? '—' : reais(fora),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        TextButton.icon(
          key: const ValueKey('adicionar-fase'),
          icon: const Icon(Icons.add),
          label: const Text('Adicionar fase'),
          onPressed: () => _abrir(context, e),
        ),
        if (fases.isEmpty)
          Text(
            'Sem fases, o aporte é o mesmo todo mês. Use uma fase para '
            'aportar menos (ou mais) por um tempo; o app calcula o resto.',
            style: TextStyle(fontSize: 13, color: p.secundario),
          ),
      ],
    );
  }

  String _trecho(Competencia de, Competencia ate) =>
      de == ate ? mesCurto(de) : '${mesCurto(de)} a ${mesCurto(ate)}';

  Future<void> _abrir(BuildContext context, AppEstado e, {FaseAporte? fase}) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => _FormFase(meta: meta, fase: fase, estado: e),
      );
}

/// A barra do tempo: as fases em cinza e os meses calculados em cor.
class _Linha extends StatelessWidget {
  const _Linha({required this.desde, required this.prazo, required this.fases});

  final Competencia desde;
  final Competencia prazo;
  final List<FaseAporte> fases;

  @override
  Widget build(BuildContext context) {
    final p = context.paleta;
    final meses = [
      for (var m = desde; m.compareTo(prazo) <= 0; m = m.proxima()) m,
    ];
    if (meses.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 4,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: SizedBox(
            height: 12,
            child: Row(
              children: [
                for (final m in meses)
                  Expanded(
                    child: Container(
                      color: fases.any((f) => f.contem(m))
                          ? p.contorno
                          : m.compareTo(fases.last.fim) <= 0
                          ? p.trilho
                          : p.positivo,
                    ),
                  ),
              ],
            ),
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              mesCurto(desde),
              style: TextStyle(fontSize: 11, color: p.secundario),
            ),
            Text(
              mesCurto(prazo),
              style: TextStyle(fontSize: 11, color: p.secundario),
            ),
          ],
        ),
      ],
    );
  }
}

class _FormFase extends StatefulWidget {
  const _FormFase({required this.meta, required this.estado, this.fase});

  final Meta meta;
  final AppEstado estado;
  final FaseAporte? fase;

  @override
  State<_FormFase> createState() => _FormFaseState();
}

class _FormFaseState extends State<_FormFase> {
  late Competencia _inicio = widget.fase?.inicio ?? _depoisDasFases();
  late int _meses = widget.fase?.meses ?? 1;
  late final _valor = TextEditingController(
    text: textoValor(widget.fase?.valor),
  );
  String? _erro;

  /// A fase nova começa depois da última (ou no primeiro mês sem resposta).
  Competencia _depoisDasFases() {
    final desde = widget.estado.inicioDaPrevisao(widget.meta);
    final depois = fimDasFases(widget.meta)?.proxima();
    return depois == null || depois.compareTo(desde) < 0 ? desde : depois;
  }

  @override
  void dispose() {
    _valor.dispose();
    super.dispose();
  }

  FaseAporte get _fase => FaseAporte(
    inicio: _inicio,
    meses: _meses,
    valor: valorOuZero(_valor.text) ?? 0,
  );

  List<FaseAporte> get _outras => [
    for (final f in widget.meta.fases)
      if (f != widget.fase) f,
  ];

  Future<void> _salvar() async {
    final valor = valorOuZero(_valor.text);
    final erro = valor == null
        ? 'Valor inválido.'
        : problemaDaFase(widget.meta, _fase, antes: widget.fase);
    if (erro != null) return setState(() => _erro = erro);
    await widget.estado.salvarMeta(widget.meta.comFases([..._outras, _fase]));
    if (mounted) Navigator.pop(context);
  }

  Future<void> _remover() async {
    await widget.estado.salvarMeta(widget.meta.comFases(_outras));
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.paleta;
    final depois = widget.meta.comFases([..._outras, _fase]);
    final prazo = widget.meta.prazo;
    final ok =
        valorOuZero(_valor.text) != null &&
        problemaDaFase(widget.meta, _fase, antes: widget.fase) == null;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Text(
            widget.fase == null ? 'Nova fase' : 'Fase',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          ),
          ListTile(
            key: const ValueKey('fase-inicio'),
            contentPadding: EdgeInsets.zero,
            title: const Text('Começa em'),
            trailing: Text(
              nomeDoMes(_inicio),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            onTap: () async {
              final m = await escolherMes(
                context,
                marcado: _inicio,
                minimo: widget.estado.mesDeHoje,
              );
              if (m != null) setState(() => _inicio = m);
            },
          ),
          Row(
            children: [
              const Expanded(child: Text('Por quantos meses')),
              IconButton(
                key: const ValueKey('fase-menos'),
                tooltip: 'Menos um mês',
                onPressed: _meses > 1 ? () => setState(() => _meses--) : null,
                icon: const Icon(Icons.remove),
              ),
              Text(
                '$_meses',
                key: const ValueKey('fase-meses'),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              IconButton(
                key: const ValueKey('fase-mais'),
                tooltip: 'Mais um mês',
                onPressed: () => setState(() => _meses++),
                icon: const Icon(Icons.add),
              ),
            ],
          ),
          CampoValor(
            key: const ValueKey('fase-valor'),
            controle: _valor,
            rotulo: 'Aporte por mês',
            aoMudar: () => setState(() {}),
          ),
          Text(
            _erro ??
                (ok && prazo != null
                    ? 'Até ${nomeDoMes(_fase.fim)}. Fora das fases, a meta '
                          'pede ${curtoComSimbolo(foraDasFases(depois, widget.estado.inicioDaPrevisao(widget.meta)))} '
                          'por mês para chegar em ${nomeDoMes(prazo)}.'
                    : 'Até ${nomeDoMes(_fase.fim)}.'),
            key: const ValueKey('fase-aviso'),
            style: TextStyle(
              fontSize: 13,
              color: _erro == null
                  ? p.secundario
                  : Theme.of(context).colorScheme.error,
            ),
          ),
          FilledButton(
            key: const ValueKey('fase-salvar'),
            onPressed: _salvar,
            child: const Text('Salvar fase'),
          ),
          if (widget.fase != null)
            TextButton(
              key: const ValueKey('fase-remover'),
              onPressed: _remover,
              child: const Text('Remover fase'),
            ),
        ],
      ),
    );
  }
}
