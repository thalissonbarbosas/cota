import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../domain/calculos.dart';
import '../../domain/dinheiro.dart';
import '../../domain/modelos.dart';
import '../../domain/planos.dart';
import '../estado.dart';
import '../formato.dart';
import '../tema.dart';
import 'acoes_item.dart';
import 'editor_divisao.dart';

const formasSemCartao = ['Pix', 'Débito', 'Boleto', 'Dinheiro'];

Future<void> abrirFolhaItem(BuildContext context, {Item? item}) =>
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => FolhaItem(item: item),
      ),
    );

class FolhaItem extends StatefulWidget {
  const FolhaItem({super.key, this.item});

  final Item? item;

  @override
  State<FolhaItem> createState() => _FolhaItemState();
}

class _FolhaItemState extends State<FolhaItem> {
  final _valor = TextEditingController();
  final _descricao = TextEditingController();
  final _parcelaAtual = TextEditingController(text: '1');
  final _parcelaTotal = TextEditingController();
  final _meta = TextEditingController();
  final _observacao = TextEditingController();
  late final AppEstado e = Escopo.ler(context);
  late String _membroId;
  late String _categoria;
  String? _cartaoId;
  String? _forma;
  Map<String, int>? _divisao;
  bool _divisaoValida = true;
  bool _recorrente = false;
  bool _pago = false;
  String? _linha;
  String? _metaId;
  List<Item> _sugestoes = [];
  String? _erro;
  bool _ocupado = false;
  bool _pronto = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_pronto) return;
    _pronto = true;
    _membroId = e.aba.id;
    _categoria = e.categorias.firstOrNull ?? 'Casa';
    final i = widget.item;
    if (i != null) {
      _preencher(i);
      _membroId = i.membroId;
      _pago = i.pago;
      _meta.text = _texto(i.meta);
      _observacao.text = i.observacao ?? '';
    }
  }

  String _texto(Centavos? v) =>
      v == null ? '' : formatarReais(v, comSimbolo: false);

  void _preencher(Item i) {
    _valor.text = _texto(i.valor);
    _descricao.text = i.descricao;
    _categoria = i.categoria;
    _cartaoId = i.cartaoId;
    _forma = i.formaPagamento;
    _divisao = i.divisao;
    _recorrente = i.recorrente;
    _linha = e.linhaPlano(i.linhaPlanoId)?.id;
    _metaId = e.meta(i.metaId)?.id;
    _parcelaAtual.text = '${i.parcela?.atual ?? 1}';
    _parcelaTotal.text = i.parcela == null ? '' : '${i.parcela!.total}';
  }

  void _usarSugestao(Item s) => setState(() {
    final valor = _valor.text;
    _preencher(s);
    _parcelaAtual.text = '1';
    if (valor.trim().isNotEmpty) _valor.text = valor;
    _sugestoes = [];
  });

  Future<void> _sugerir(String texto) async {
    final s = await e.sugestoes(texto);
    if (mounted && texto == _descricao.text) setState(() => _sugestoes = s);
  }

  @override
  void dispose() {
    for (final c in [
      _valor, _descricao, _parcelaAtual, _parcelaTotal, _meta, _observacao, //
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  /// A fatura que trava o item; só a do mês na tela, onde ela é conhecida.
  FaturaDoMes? get _faturaDoItem => _competencia == e.mes
      ? e.faturaDe(_cartaoId)
      : null;

  /// Onde um item novo entra: no cartão com fechamento, lançado no mês de
  /// hoje, vai para o mês da fatura em que a compra cai.
  Competencia get _competencia {
    if (widget.item case final i?) return i.competencia;
    final c = e.cartao(_cartaoId);
    if (c?.fechamentoDia == null || e.mes != e.mesInicial) return e.mes;
    return mesDaFatura(e.agora(), c!);
  }

  /// Monta o item, ou devolve null deixando o motivo em [_erro].
  Item? _montar() {
    final valor = lerReais(_valor.text);
    final descricao = _descricao.text.trim();
    final total = int.tryParse(_parcelaTotal.text);
    final atual = int.tryParse(_parcelaAtual.text);
    final semParcela = _parcelaTotal.text.trim().isEmpty;
    final meta = lerReais(_meta.text);
    if (valor == null) {
      _erro = 'Digite o valor.';
    } else if (descricao.isEmpty) {
      _erro = 'Digite a descrição.';
    } else if (!semParcela &&
        (total == null || atual == null || atual < 1 || total < atual)) {
      _erro = 'Parcela inválida.';
    } else if (_meta.text.trim().isNotEmpty && (meta == null || meta <= 0)) {
      _erro = 'Meta inválida.';
    } else if (!_divisaoValida) {
      _erro = 'A divisão precisa somar 100%.';
    } else {
      _erro = null;
      final i = widget.item;
      return Item(
        id: i?.id ?? e.novoId(),
        competencia: _competencia,
        membroId: _membroId,
        descricao: descricao,
        categoria: _categoria,
        valor: valor,
        pago: _faturaDoItem?.paga ?? _pago,
        cartaoId: _cartaoId,
        formaPagamento: _cartaoId == null ? _forma : null,
        parcela: semParcela ? null : Parcela(atual!, total!),
        recorrente: semParcela && _recorrente,
        divisao: _divisao,
        meta: meta,
        observacao: _observacao.text.trim().isEmpty
            ? null
            : _observacao.text.trim(),
        serie: i?.serie,
        linhaPlanoId: _linha,
        metaId: _categoria == categoriaInvestimento ? _metaId : null,
        aporte: i?.aporte ?? EstadoAporte.pendente,
      );
    }
    return null;
  }

  Future<void> _salvar() async {
    final item = _montar();
    if (item == null) {
      setState(() {});
      return;
    }
    if (_ocupado) return;
    _ocupado = true;
    final aviso = ScaffoldMessenger.maybeOf(context);
    try {
      await e.salvarItem(item);
    } catch (_) {
      _ocupado = false;
      rethrow;
    }
    if (item.competencia != e.mes) {
      aviso?.showSnackBar(
        SnackBar(content: Text('Lançado em ${nomeDoMes(item.competencia)}')),
      );
    }
    _fechar();
  }

  /// Só fecha se a folha ainda está no topo: dois toques não fecham a tela.
  void _fechar() {
    if (mounted && (ModalRoute.of(context)?.isCurrent ?? false)) {
      Navigator.pop(context);
    }
  }

  Future<void> _fecharDepois(Future<bool> acao) async {
    if (await acao) _fechar();
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final formas = {...formasSemCartao, ?_forma};
    final categorias = {...e.categorias, _categoria};
    final cor = Color(e.membro(_membroId)?.cor ?? 0xFF4B5488);
    final texto = sobre(cor);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: texto == Colors.white
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: cor,
        bottomNavigationBar: Material(
          color: context.paleta.superficie,
          child: Rodape(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_erro != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      _erro!,
                      style: TextStyle(color: context.paleta.alerta),
                    ),
                  ),
                FilledButton(
                  key: const ValueKey('salvar-item'),
                  onPressed: _salvar,
                  child: const Text('Salvar'),
                ),
              ],
            ),
          ),
        ),
        body: SafeArea(
          bottom: false,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 8, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              item == null ? 'Novo item' : 'Editar item',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w600,
                                color: texto,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Cancelar',
                            color: texto,
                            onPressed: _fechar,
                            icon: const Icon(Icons.close),
                          ),
                        ],
                      ),
                      TextField(
                        key: const ValueKey('valor'),
                        controller: _valor,
                        obscureText: ocultarValores && widget.item != null,
                        autofocus: item == null,
                        cursorColor: texto,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                          signed: true,
                        ),
                        style: display(52, cor: texto),
                        decoration: InputDecoration(
                          filled: false,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          contentPadding: EdgeInsets.zero,
                          hintText: '0,00',
                          hintStyle: display(
                            52,
                            cor: texto.withValues(alpha: .6),
                          ),
                          prefixText: r'R$ ',
                          floatingLabelBehavior: FloatingLabelBehavior.always,
                          prefixStyle: display(24, cor: texto),
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ],
                  ),
                ),
                Material(
                  color: context.paleta.superficie,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 8,
                      children: [
                        TextField(
                          key: const ValueKey('descricao'),
                          controller: _descricao,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: const InputDecoration(
                            labelText: 'Descrição',
                          ),
                          onChanged: _sugerir,
                        ),
                        if (_sugestoes.isNotEmpty)
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            children: [
                              for (final s in _sugestoes)
                                ActionChip(
                                  label: Text(
                                    [
                                      s.descricao,
                                      curto(s.valor),
                                      if (s.parcela != null)
                                        '${s.parcela!.total}x',
                                    ].join(' · '),
                                  ),
                                  onPressed: () => _usarSugestao(s),
                                ),
                            ],
                          ),
                        const _Rotulo('De quem'),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            for (final m in e.abas)
                              ChoiceChip(
                                key: ValueKey('de-${m.id}'),
                                avatar: Marca(Color(m.cor)),
                                label: Text(m.nome),
                                selected: _divisao == null && _membroId == m.id,
                                onSelected: (_) => setState(() {
                                  _membroId = m.id;
                                  _divisao = null;
                                  _divisaoValida = true;
                                }),
                              ),
                            if (e.abas.length > 1 && e.pessoas.length > 1)
                              ChoiceChip(
                                label: const Text('÷ Dividir'),
                                selected: _divisao != null,
                                onSelected: (_) => setState(
                                  () => _divisao ??= divisaoIgual(
                                    e.pessoas.map((m) => m.id),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        if (_divisao != null)
                          EditorDivisao(
                            pessoas: e.pessoas,
                            valor: lerReais(_valor.text) ?? 0,
                            divisao: _divisao!,
                            aoMudar: (d, valida) => setState(() {
                              if (valida) _divisao = d;
                              _divisaoValida = valida;
                            }),
                          ),
                        const _Rotulo('Tipo'),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            for (final c in categorias)
                              ChoiceChip(
                                key: ValueKey('tipo-$c'),
                                avatar: Marca(e.corDaCategoria(c)),
                                label: Text(c),
                                selected: _categoria == c,
                                onSelected: (_) =>
                                    setState(() => _categoria = c),
                              ),
                          ],
                        ),
                        if (_categoria == categoriaInvestimento &&
                            e.metas.isNotEmpty) ...[
                          const _Rotulo('Vai para a meta'),
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            children: [
                              ChoiceChip(
                                label: const Text('Nenhuma'),
                                selected: _metaId == null,
                                onSelected: (_) =>
                                    setState(() => _metaId = null),
                              ),
                              for (final m in e.metas)
                                ChoiceChip(
                                  key: ValueKey('item-meta-${m.id}'),
                                  avatar: Marca(e.corDaMeta(m)),
                                  label: Text(m.nome),
                                  selected: _metaId == m.id,
                                  onSelected: (_) =>
                                      setState(() => _metaId = m.id),
                                ),
                            ],
                          ),
                          if (_metaId != null)
                            Text(
                              'Só soma na meta quando você confirmar.',
                              style: context.pequeno,
                            ),
                        ],
                        if (e.linhasPlano.isNotEmpty) ...[
                          const _Rotulo('Plano'),
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            children: [
                              ChoiceChip(
                                label: const Text('Nenhum'),
                                selected: _linha == null,
                                onSelected: (_) =>
                                    setState(() => _linha = null),
                              ),
                              for (final l in e.linhasPlano)
                                ChoiceChip(
                                  key: ValueKey('item-linha-${l.id}'),
                                  label: Text(
                                    '${e.plano(l.planoId)?.nome} · ${l.nome}',
                                  ),
                                  selected: _linha == l.id,
                                  onSelected: (_) => setState(() {
                                    _linha = l.id;
                                    if (l.tipo == TipoLinha.juntar) {
                                      _categoria = categoriaInvestimento;
                                      _metaId = e.meta(l.metaId)?.id;
                                    }
                                  }),
                                ),
                            ],
                          ),
                        ],
                        const _Rotulo('Pagamento'),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            for (final c in e.cartoes)
                              ChoiceChip(
                                avatar: Marca(e.corDoCartao(c)),
                                label: Text(c.nome),
                                selected: _cartaoId == c.id,
                                onSelected: (s) => setState(() {
                                  _cartaoId = s ? c.id : null;
                                  _forma = null;
                                }),
                              ),
                            for (final f in formas)
                              ChoiceChip(
                                label: Text(f),
                                selected: _cartaoId == null && _forma == f,
                                onSelected: (s) => setState(() {
                                  _cartaoId = null;
                                  _forma = s ? f : null;
                                }),
                              ),
                          ],
                        ),
                        if (widget.item == null && _competencia != e.mes)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              'Cai na fatura de ${nomeDoMes(_competencia)} · '
                              'fecha dia ${e.cartao(_cartaoId)!.fechamentoDia}',
                              key: const ValueKey('fatura-cai'),
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                key: const ValueKey('parcela-atual'),
                                controller: _parcelaAtual,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'Parcela',
                                ),
                              ),
                            ),
                            const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 12),
                              child: Text('de'),
                            ),
                            Expanded(
                              child: TextField(
                                key: const ValueKey('parcela-total'),
                                controller: _parcelaTotal,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'Total',
                                  hintText: 'sem parcelas',
                                ),
                                onChanged: (_) => setState(() {}),
                              ),
                            ),
                          ],
                        ),
                        if (_parcelaTotal.text.trim().isEmpty)
                          CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Repetir todo mês'),
                            value: _recorrente,
                            onChanged: (v) =>
                                setState(() => _recorrente = v ?? false),
                          ),
                        if (_faturaDoItem == null)
                          CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Pago'),
                            value: _pago,
                            onChanged: (v) =>
                                setState(() => _pago = v ?? false),
                          ),
                        TextField(
                          key: const ValueKey('meta'),
                          controller: _meta,
                          obscureText: ocultarValores && widget.item != null,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Meta do item (opcional)',
                          ),
                        ),
                        TextField(
                          controller: _observacao,
                          decoration: const InputDecoration(
                            labelText: 'Observação (opcional)',
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (item != null)
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: () =>
                                      _fecharDepois(moverItem(context, item)),
                                  child: const Text('Mover'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: () async {
                                    if (_ocupado) return;
                                    _ocupado = true;
                                    await e.duplicar(item);
                                    _fechar();
                                  },
                                  child: const Text('Duplicar'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: OutlinedButton(
                                  style: OutlinedButton.styleFrom(
                                    backgroundColor: context.paleta.fundoAlerta,
                                    foregroundColor: context.paleta.alerta,
                                  ),
                                  onPressed: () =>
                                      _fecharDepois(excluirItem(context, item)),
                                  child: const Text('Excluir'),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Rotulo extends StatelessWidget {
  const _Rotulo(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Text(
      texto,
      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
    ),
  );
}
