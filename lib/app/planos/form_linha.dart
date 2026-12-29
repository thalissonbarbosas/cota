import 'package:flutter/material.dart';

import '../../domain/calculos.dart';
import '../../domain/dinheiro.dart';
import '../../domain/modelos.dart';
import '../../domain/planos.dart';
import '../campos.dart';
import '../estado.dart';
import '../formato.dart';
import '../seletor_mes.dart';
import '../tema.dart';

/// Uma linha editada e, numa linha de juntar com meta nova, a meta.
typedef LinhaEditada = ({LinhaPlano linha, Meta? metaNova});

Future<LinhaEditada?> abrirFormLinha(
  BuildContext context, {
  required String planoId,
  LinhaPlano? linha,
  Meta? metaPendente,
  bool nova = false,
}) => showModalBottomSheet<LinhaEditada>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => FormLinha(
    planoId: planoId,
    linha: linha,
    metaPendente: metaPendente,
    nova: nova,
  ),
);

const nomesDoTipo = {
  TipoLinha.mensal: 'Todo mês',
  TipoLinha.datas: 'Em datas',
  TipoLinha.juntar: 'Juntar',
};

class FormLinha extends StatefulWidget {
  const FormLinha({
    super.key,
    required this.planoId,
    this.linha,
    this.metaPendente,
    this.nova = false,
  });

  final String planoId;
  final LinhaPlano? linha;

  /// Linha ainda não gravada, preenchida de um item do mês.
  final bool nova;

  bool get _nova => nova || linha == null;

  /// Meta nova de uma linha ainda não gravada.
  final Meta? metaPendente;

  @override
  State<FormLinha> createState() => _FormLinhaState();
}

class _FormLinhaState extends State<FormLinha> {
  late final AppEstado e = Escopo.ler(context);
  late final LinhaPlano? l = widget.linha;
  late TipoLinha _tipo = l?.tipo ?? TipoLinha.mensal;
  late final _nome = TextEditingController(text: l?.nome);
  late final _valor = TextEditingController(text: textoValor(l?.valor));
  late final _meses = TextEditingController(
    text: l?.meses == null ? '' : '${l!.meses}',
  );
  late final _pagasAntes = TextEditingController(
    text: (l?.pagasAntes ?? 0) == 0 ? '' : '${l!.pagasAntes}',
  );
  late String _membro =
      l?.membroId ??
      (e.abas.any((m) => m.id == idCasa) ? idCasa : e.abas.first.id);
  late String _categoria =
      l?.categoria ?? e.categorias.firstOrNull ?? categoriaInvestimento;
  late String? _cartao = l?.cartaoId;
  late Competencia _inicio = l?.inicio ?? e.mesInicial;
  late final List<(Competencia, TextEditingController)> _datas = [
    for (final (m, v) in l?.datas ?? const <(Competencia, Centavos)>[])
      (m, TextEditingController(text: textoValor(v))),
  ];

  /// Meta escolhida; null com [_metaNova] cria uma.
  late String? _metaId = widget.metaPendente == null ? l?.metaId : null;
  late final Meta? _pendente = widget.metaPendente;
  late bool _metaNova = _pendente != null || (l == null && e.metas.isEmpty);
  late final _alvo = TextEditingController(text: textoValor(_pendente?.alvo));
  late final _guardado = TextEditingController(
    text: textoValor(_pendente?.atual),
  );
  late Competencia? _prazo = _pendente?.prazo;
  String? _erro;

  @override
  void dispose() {
    for (final c in [
      _nome, _valor, _meses, _pagasAntes, _alvo, _guardado, //
      for (final (_, c) in _datas) c,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<Competencia?> _mes(Competencia marcado) => escolherMes(
    context,
    marcado: marcado,
    minimo: const Competencia(2000, 1),
  );

  LinhaEditada? _montar() {
    final nome = _nome.text.trim();
    final valor = valorOuZero(_valor.text);
    final meses = _meses.text.trim().isEmpty ? null : int.tryParse(_meses.text);
    final pagasAntes = _pagasAntes.text.trim().isEmpty
        ? 0
        : int.tryParse(_pagasAntes.text);
    _erro = null;
    if (nome.isEmpty) {
      _erro = 'Digite o nome.';
    } else if (valor == null) {
      _erro = 'Valor inválido.';
    }
    final datas = <(Competencia, Centavos)>[];
    switch (_tipo) {
      case TipoLinha.mensal:
        if (valor == 0) _erro ??= 'Digite o valor de cada mês.';
        if (_meses.text.trim().isNotEmpty && (meses == null || meses < 1)) {
          _erro ??= 'Número de meses inválido.';
        }
        if (pagasAntes == null ||
            pagasAntes < 0 ||
            (meses != null && pagasAntes > meses)) {
          _erro ??= 'Parcelas pagas inválidas.';
        }
      case TipoLinha.datas:
        for (final (m, c) in _datas) {
          final v = valorOuZero(c.text);
          if (v == null || v <= 0) {
            _erro ??= 'Digite o valor de ${nomeDoMes(m)}.';
          } else {
            datas.add((m, v));
          }
        }
        if (_datas.isEmpty) _erro ??= 'Adicione ao menos uma data.';
        datas.sort((a, b) => a.$1.compareTo(b.$1));
      case TipoLinha.juntar:
        final alvo = valorOuZero(_alvo.text);
        final guardado = valorOuZero(_guardado.text);
        if (_metaNova && (alvo == null || alvo <= 0)) {
          _erro ??= 'Digite quanto quer juntar.';
        } else if (_metaNova && guardado == null) {
          _erro ??= 'Valor guardado inválido.';
        } else if (!_metaNova && _metaId == null && valor == 0) {
          _erro ??= 'Digite quanto guardar por mês.';
        }
    }
    if (_erro != null) return null;
    final metaNova = _tipo == TipoLinha.juntar && _metaNova
        ? Meta(
            id: _pendente?.id ?? e.novoId(),
            nome: nome,
            alvo: valorOuZero(_alvo.text)!,
            atual: valorOuZero(_guardado.text)!,
            aporte: valor ?? 0,
            membroId: _membro,
            icone: _pendente?.icone,
            prazo: _prazo,
          )
        : null;
    final juntar = _tipo == TipoLinha.juntar;
    return (
      linha: LinhaPlano(
        id: l?.id ?? e.novoId(),
        planoId: widget.planoId,
        tipo: _tipo,
        nome: nome,
        membroId: _membro,
        categoria: juntar ? categoriaInvestimento : _categoria,
        // Linha com meta segue o aporte da meta; o valor só vale sem meta.
        valor:
            _tipo == TipoLinha.datas ||
                (juntar && !_metaNova && _metaId != null)
            ? 0
            : valor!,
        inicio: _tipo == TipoLinha.datas ? null : _inicio,
        meses: _tipo == TipoLinha.mensal ? meses : null,
        datas: datas,
        metaId: juntar ? (metaNova?.id ?? _metaId) : null,
        cartaoId: juntar ? null : _cartao,
        pagasAntes: _tipo == TipoLinha.mensal ? pagasAntes! : 0,
      ),
      metaNova: metaNova,
    );
  }

  void _salvar() {
    final r = _montar();
    if (r == null) {
      setState(() {});
      return;
    }
    Navigator.pop(context, r);
  }

  Widget _botaoMes(
    String rotulo,
    String texto,
    VoidCallback aoTocar, {
    Key? key,
  }) => InkWell(
    key: key,
    onTap: aoTocar,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(rotulo, style: context.pequeno),
          Text(
            texto,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    void mudou() => setState(() {});
    final juntar = _tipo == TipoLinha.juntar;
    return FolhaDeBaixo(
      titulo: widget._nova ? 'Nova linha' : 'Editar linha',
      filhos: [
        if (widget._nova)
          Wrap(
            spacing: 8,
            children: [
              for (final t in TipoLinha.values)
                ChoiceChip(
                  key: ValueKey('linha-tipo-${t.name}'),
                  label: Text(nomesDoTipo[t]!),
                  selected: _tipo == t,
                  onSelected: (_) => setState(() => _tipo = t),
                ),
            ],
          ),
        Text(switch (_tipo) {
          TipoLinha.mensal => 'Um valor todo mês, como a mensalidade.',
          TipoLinha.datas => 'Valores em meses marcados, como o cartório.',
          TipoLinha.juntar =>
            'Juntar até uma data, numa meta. Cada aporte só soma '
                'na meta quando você confirmar.',
        }, style: context.pequeno),
        TextField(
          key: const ValueKey('linha-nome'),
          controller: _nome,
          decoration: InputDecoration(
            labelText: 'Nome',
            hintText: switch (_tipo) {
              TipoLinha.mensal => 'Mensalidade',
              TipoLinha.datas => 'Cartório',
              TipoLinha.juntar => 'Chaves',
            },
          ),
        ),
        if (e.abas.length > 1) ...[
          Text('De quem', style: context.pequeno),
          Wrap(
            spacing: 8,
            children: [
              for (final m in e.abas)
                ChoiceChip(
                  avatar: Marca(Color(m.cor)),
                  label: Text(m.nome),
                  selected: _membro == m.id,
                  onSelected: (_) => setState(() => _membro = m.id),
                ),
            ],
          ),
        ],
        if (!juntar) ...[
          Text('Tipo', style: context.pequeno),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final c in e.categorias)
                ChoiceChip(
                  avatar: Marca(e.corDaCategoria(c)),
                  label: Text(c),
                  selected: _categoria == c,
                  onSelected: (_) => setState(() => _categoria = c),
                ),
            ],
          ),
          if (e.cartoes.isNotEmpty) ...[
            Text('Cartão', style: context.pequeno),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('Sem cartão'),
                  selected: _cartao == null,
                  onSelected: (_) => setState(() => _cartao = null),
                ),
                for (final c in e.cartoes)
                  ChoiceChip(
                    avatar: Marca(e.corDoCartao(c)),
                    label: Text(c.nome),
                    selected: _cartao == c.id,
                    onSelected: (_) => setState(() => _cartao = c.id),
                  ),
              ],
            ),
          ],
        ],
        ...switch (_tipo) {
          TipoLinha.mensal => [
            CampoValor(
              key: const ValueKey('linha-valor'),
              controle: _valor,
              rotulo: 'Valor por mês',
              aoMudar: mudou,
            ),
            _botaoMes(
              'Primeiro mês',
              nomeDoMes(_inicio),
              key: const ValueKey('linha-inicio'),
              () async {
                final m = await _mes(_inicio);
                if (m != null) setState(() => _inicio = m);
              },
            ),
            Row(
              spacing: 12,
              children: [
                Expanded(
                  child: TextField(
                    key: const ValueKey('linha-meses'),
                    controller: _meses,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Quantos meses',
                      hintText: 'sem fim',
                    ),
                  ),
                ),
                Expanded(
                  child: TextField(
                    key: const ValueKey('linha-pagas-antes'),
                    controller: _pagasAntes,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Já pagas antes',
                      hintText: '0',
                    ),
                  ),
                ),
              ],
            ),
          ],
          TipoLinha.datas => [
            for (final (i, (m, c)) in _datas.indexed)
              Row(
                spacing: 8,
                children: [
                  Expanded(
                    child: _botaoMes('Mês', nomeDoMes(m), () async {
                      final novo = await _mes(m);
                      if (novo != null) setState(() => _datas[i] = (novo, c));
                    }),
                  ),
                  Expanded(
                    child: CampoValor(
                      key: ValueKey('linha-data-$i'),
                      controle: c,
                      rotulo: 'Valor',
                      aoMudar: mudou,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Tirar ${nomeDoMes(m)}',
                    onPressed: () =>
                        setState(() => _datas.removeAt(i).$2.dispose()),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            OutlinedButton.icon(
              key: const ValueKey('linha-nova-data'),
              onPressed: () async {
                final ultimo = _datas.isEmpty ? e.mesInicial : _datas.last.$1;
                final m = await _mes(ultimo.proxima());
                if (m != null) {
                  setState(() => _datas.add((m, TextEditingController())));
                }
              },
              icon: const Icon(Icons.add),
              label: const Text('Adicionar data'),
            ),
          ],
          TipoLinha.juntar => [
            if (e.metas.isNotEmpty || _pendente != null)
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  ChoiceChip(
                    key: const ValueKey('linha-sem-meta'),
                    label: const Text('Sem meta'),
                    selected: !_metaNova && _metaId == null,
                    onSelected: (_) => setState(() {
                      _metaNova = false;
                      _metaId = null;
                    }),
                  ),
                  ChoiceChip(
                    key: const ValueKey('linha-meta-nova'),
                    label: const Text('Meta nova'),
                    selected: _metaNova,
                    onSelected: (_) => setState(() => _metaNova = true),
                  ),
                  for (final m in e.metas)
                    ChoiceChip(
                      key: ValueKey('linha-meta-${m.id}'),
                      avatar: Marca(e.corDaMeta(m)),
                      label: Text(m.nome),
                      selected: !_metaNova && _metaId == m.id,
                      onSelected: (_) => setState(() {
                        _metaNova = false;
                        _metaId = m.id;
                      }),
                    ),
                ],
              ),
            if (_metaNova) ...[
              CampoValor(
                key: const ValueKey('linha-alvo'),
                controle: _alvo,
                rotulo: 'Quanto juntar',
                aoMudar: mudou,
              ),
              CampoValor(
                controle: _guardado,
                rotulo: 'Já guardado',
                aoMudar: mudou,
              ),
              _botaoMes(
                'Até',
                _prazo == null ? 'Sem data' : nomeDoMes(_prazo!),
                key: const ValueKey('linha-prazo'),
                () async {
                  final m = await _mes(_prazo ?? e.mesInicial.somar(12));
                  if (m != null) setState(() => _prazo = m);
                },
              ),
            ],
            if (e.meta(_metaNova ? null : _metaId) case final m?)
              Text(
                'Segue a meta: ${curtoComSimbolo(e.aporteDaMeta(m))} por mês'
                '${m.fases.isEmpty ? '' : ', nas fases da meta'}. Para mudar, '
                'edite a meta.',
                key: const ValueKey('linha-segue-meta'),
                style: TextStyle(color: context.paleta.secundario),
              )
            else
              CampoValor(
                key: const ValueKey('linha-valor'),
                controle: _valor,
                rotulo: _metaNova
                    ? 'Guardar por mês (opcional)'
                    : 'Guardar por mês',
                aoMudar: mudou,
              ),
            _botaoMes('A partir de', nomeDoMes(_inicio), () async {
              final m = await _mes(_inicio);
              if (m != null) setState(() => _inicio = m);
            }),
          ],
        },
        if (_erro != null)
          Text(
            _erro!,
            key: const ValueKey('linha-erro'),
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        const SizedBox(height: 8),
        FilledButton(
          key: const ValueKey('linha-salvar'),
          onPressed: _salvar,
          child: const Text('Pronto'),
        ),
      ],
    );
  }
}
