import 'package:flutter/material.dart';

import '../ajuda.dart';
import '../../domain/dinheiro.dart';
import '../../domain/modelos.dart';
import '../campos.dart';
import '../estado.dart';
import '../formato.dart';
import '../mes/linha_item.dart';
import '../tema.dart';
import 'cartao_visual.dart';
import 'form_cartao.dart';

/// As faturas dos cartões, uma por página: desliza para o lado para ver o
/// próximo cartão. Abre no [cartao].
class TelaFatura extends StatefulWidget {
  const TelaFatura({super.key, required this.cartao});

  final Cartao cartao;

  @override
  State<TelaFatura> createState() => _TelaFaturaState();
}

class _TelaFaturaState extends State<TelaFatura> {
  /// O cartão na tela; a página segue ele quando a lista muda de ordem.
  late String _id = widget.cartao.id;
  late final _paginas = PageController(
    initialPage: Escopo.ler(
      context,
    ).cartoes.indexWhere((c) => c.id == _id).clamp(0, 1 << 20),
  );

  @override
  void dispose() {
    _paginas.dispose();
    super.dispose();
  }

  void _ir(int pagina) => _paginas.animateToPage(
    pagina,
    duration: const Duration(milliseconds: 280),
    curve: Curves.easeOutCubic,
  );

  @override
  Widget build(BuildContext context) {
    final cartoes = Escopo.de(context).cartoes;
    final onde = cartoes.indexWhere((c) => c.id == _id);
    if (onde < 0) {
      if (_id != widget.cartao.id) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) Navigator.maybePop(context);
        });
      }
      return _PaginaFatura(cartao: widget.cartao);
    }
    if (_paginas.hasClients && _paginas.page?.round() != onde) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _paginas.hasClients) _paginas.jumpToPage(onde);
      });
    }
    return PageView.builder(
      controller: _paginas,
      onPageChanged: (i) => _id = cartoes[i].id,
      itemCount: cartoes.length,
      itemBuilder: (_, i) => _PaginaFatura(
        key: ValueKey('fatura-${cartoes[i].id}'),
        cartao: cartoes[i],
        indice: i,
        total: cartoes.length,
        aoIr: _ir,
      ),
    );
  }
}

/// A fatura do cartão no mês: o total que conta e os itens lançados nele.
class _PaginaFatura extends StatefulWidget {
  const _PaginaFatura({
    super.key,
    required this.cartao,
    this.indice = 0,
    this.total = 1,
    this.aoIr,
  });

  final Cartao cartao;
  final int indice;
  final int total;
  final ValueChanged<int>? aoIr;

  @override
  State<_PaginaFatura> createState() => _PaginaFaturaState();
}

class _PaginaFaturaState extends State<_PaginaFatura> {
  late final AppEstado _estado = Escopo.ler(context);
  late final _total = TextEditingController(
    text: textoValor(_estado.faturaDe(widget.cartao.id)?.total),
  );
  bool _ocupado = false;

  @override
  void dispose() {
    _total.dispose();
    super.dispose();
  }

  Future<void> _salvar(Centavos? total) async {
    if (_ocupado) return;
    _ocupado = true;
    await _estado.salvarFatura(widget.cartao, total: total);
    if (mounted) Navigator.pop(context);
  }

  Future<void> _pagar(Centavos? total, FaturaDoMes? f) async {
    if (_ocupado) return;
    _ocupado = true;
    await _estado.salvarFatura(
      widget.cartao,
      total: total,
      paga: !(f?.paga ?? false),
    );
    if (mounted) Navigator.pop(context);
  }

  Future<void> _tirar() async {
    if (!await confirmar(
      context,
      'Tirar a fatura de ${nomeDoMes(_estado.mes).toLowerCase()}? '
      'Os itens lançados no cartão continuam.',
      acao: 'Tirar',
    )) {
      return;
    }
    await _estado.tirarFatura(widget.cartao);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final e = Escopo.de(context);
    final c = widget.cartao;
    final f = e.faturaDe(c.id);
    final itens = f?.itens ?? const <Item>[];
    final soma = itens.fold<int>(0, (s, i) => s + i.valor);
    final digitado = _total.text.trim().isEmpty ? null : lerReais(_total.text);
    final invalido = _total.text.trim().isNotEmpty && digitado == null;
    final conta = digitado ?? soma;
    final dono = e.membro(e.donoDoCartao(c));
    // Depois de editar, o cartão do widget fica velho; vale o da lista.
    final atual = e.cartoes.where((x) => x.id == c.id).firstOrNull ?? c;
    return Scaffold(
      appBar: AppBar(
        title: Text(atual.nome),
        actions: [
          const BotaoAjuda(Ajuda.cartoes),
          if (f?.noMes ?? false)
            IconButton(
              tooltip: 'Tirar do mês',
              onPressed: _tirar,
              icon: const Icon(Icons.remove_circle_outline),
            ),
          IconButton(
            tooltip: 'Editar ${atual.nome}',
            onPressed: () => abrirFormCartao(context, cartao: atual),
            icon: const Icon(Icons.edit_outlined),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        children: [
          CartaoVisual(
            key: const ValueKey('cartao-aberto'),
            cartao: atual,
            valor: conta,
            rotulo: [
              rotuloDaFatura(e.mes),
              (f?.paga ?? false) ? 'paga' : 'aberta',
            ].join(' · '),
          ),
          if (widget.total > 1 && widget.aoIr != null)
            _Paginas(
              indice: widget.indice,
              total: widget.total,
              aoIr: widget.aoIr!,
            ),
          const SizedBox(height: 16),
          TextField(
            key: const ValueKey('total-fatura'),
            controller: _total,
            obscureText: ocultarValores,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Total da fatura',
              prefixText: r'R$ ',
              floatingLabelBehavior: FloatingLabelBehavior.always,
              hintText: curto(soma),
              errorText: invalido ? 'Valor inválido' : null,
              helperText: digitado == null
                  ? 'Sem total, conta a soma dos itens lançados.'
                  : 'Conta o total da fatura.',
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          Text(
            'Conta em ${dono?.nome ?? ''}. Os itens abaixo seguem a fatura: '
            'pagar a fatura marca todos.',
            style: context.pequeno,
          ),
          if (digitado != null && soma > digitado)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Os itens lançados (${curto(soma)}) passam do total.',
                style: TextStyle(color: context.paleta.alerta),
              ),
            ),
          TituloGrupo('Lançados no cartão', total: soma),
          if (itens.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'Nenhum item lançado neste cartão.',
                style: context.pequeno,
              ),
            ),
          for (final i in itens)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(i.descricao),
              subtitle: Text(
                [
                  if (i.dividido) '÷ dividido' else ?e.membro(i.membroId)?.nome,
                  i.categoria,
                  if (i.parcela != null) '${i.parcela}',
                ].join(' · '),
              ),
              trailing: Text(reais(i.valor)),
            ),
        ],
      ),
      bottomNavigationBar: Rodape(
        child: Row(
          spacing: 12,
          children: [
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 54)),
                onPressed: invalido ? null : () => _pagar(digitado, f),
                child: Text(
                  (f?.paga ?? false) ? 'Desmarcar paga' : 'Marcar paga',
                ),
              ),
            ),
            Expanded(
              child: FilledButton(
                onPressed: invalido ? null : () => _salvar(digitado),
                child: const Text('Salvar fatura'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Pontos discretos embaixo do cartão, com setas finas nas pontas: mostram
/// que dá para deslizar para o lado e em qual cartão se está.
class _Paginas extends StatelessWidget {
  const _Paginas({
    required this.indice,
    required this.total,
    required this.aoIr,
  });

  final int indice;
  final int total;
  final ValueChanged<int> aoIr;

  @override
  Widget build(BuildContext context) {
    final p = context.paleta;
    Widget seta(IconData icone, int destino, String dica, String chave) {
      final ativa = destino >= 0 && destino < total;
      return IconButton(
        key: ValueKey(chave),
        tooltip: ativa ? dica : null,
        visualDensity: VisualDensity.compact,
        onPressed: ativa ? () => aoIr(destino) : null,
        icon: Icon(icone, size: 20),
        color: p.secundario,
        disabledColor: p.trilho,
      );
    }

    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          seta(
            Icons.chevron_left,
            indice - 1,
            'Cartão anterior',
            'fatura-anterior',
          ),
          Flexible(
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 6,
              runSpacing: 6,
              children: [
                for (var k = 0; k < total; k++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: k == indice ? 18 : 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: k == indice
                          ? p.texto
                          : p.contorno.withValues(alpha: .45),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
              ],
            ),
          ),
          seta(
            Icons.chevron_right,
            indice + 1,
            'Próximo cartão',
            'fatura-seguinte',
          ),
        ],
      ),
    );
  }
}
