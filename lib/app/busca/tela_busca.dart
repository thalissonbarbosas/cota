import 'package:flutter/material.dart';

import '../../domain/modelos.dart';
import '../estado.dart';
import '../formato.dart';
import '../tema.dart';
import '../mes/folha_item.dart';

class TelaBusca extends StatefulWidget {
  const TelaBusca({super.key});

  @override
  State<TelaBusca> createState() => _TelaBuscaState();
}

class _TelaBuscaState extends State<TelaBusca> {
  String _texto = '';
  String? _membro;
  String? _tipo;
  String? _cartao;
  bool? _pago;
  List<Item> _todos = [];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    Escopo.de(context).itensRepo.todos().then((t) {
      if (mounted) setState(() => _todos = t);
    });
  }

  bool _passa(Item i) =>
      i.descricao.toLowerCase().contains(_texto.trim().toLowerCase()) &&
      (_membro == null ||
          i.membroId == _membro ||
          (i.divisao?.containsKey(_membro) ?? false)) &&
      (_tipo == null || i.categoria == _tipo) &&
      (_cartao == null || i.cartaoId == _cartao) &&
      (_pago == null || i.pago == _pago);

  @override
  Widget build(BuildContext context) {
    final e = Escopo.de(context);
    final visiveis = {for (final m in e.abas) m.id};
    final achados = _todos
        .where(
          (i) =>
              (visiveis.contains(i.membroId) ||
                  (i.divisao?.keys.any(visiveis.contains) ?? false)) &&
              _passa(i),
        )
        .toList();
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          key: const ValueKey('busca'),
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Buscar item',
            border: InputBorder.none,
          ),
          onChanged: (t) => setState(() => _texto = t),
        ),
      ),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              spacing: 12,
              children: [
                _Filtro<String>(
                  'Membro',
                  _membro,
                  {for (final m in e.abas) m.id: m.nome},
                  (v) => setState(() => _membro = v),
                  cor: (id) => Color(e.membro(id)?.cor ?? 0),
                ),
                _Filtro<String>(
                  'Tipo',
                  _tipo,
                  {
                    for (final c in {
                      ...e.categorias,
                      ..._todos.map((i) => i.categoria),
                    })
                      c: c,
                  },
                  (v) => setState(() => _tipo = v),
                  cor: e.corDaCategoria,
                ),
                _Filtro<String>(
                  'Cartão',
                  _cartao,
                  {for (final c in e.cartoes) c.id: c.nome},
                  (v) => setState(() => _cartao = v),
                  cor: (id) => e.corDoCartao(e.cartao(id)!),
                ),
                _Filtro<bool>('Pago', _pago, const {
                  true: 'Pago',
                  false: 'Não pago',
                }, (v) => setState(() => _pago = v)),
              ],
            ),
          ),
          Expanded(
            child: achados.isEmpty
                ? const Center(child: Text('Nada encontrado.'))
                : ListView.builder(
                    itemCount: achados.length,
                    itemBuilder: (context, n) {
                      final i = achados[n];
                      return ListTile(
                        title: Text(i.descricao),
                        subtitle: Text(
                          [
                            nomeDoMes(i.competencia),
                            i.dividido
                                ? '÷ Dividido'
                                : e.membro(i.membroId)?.nome ?? '',
                            i.categoria,
                            if (i.parcela != null) '${i.parcela}',
                            i.pago ? 'pago' : 'não pago',
                          ].join(' · '),
                        ),
                        trailing: Text(reais(i.valor)),
                        onTap: () => abrirFolhaItem(context, item: i),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _Filtro<T> extends StatelessWidget {
  const _Filtro(this.nome, this.valor, this.opcoes, this.aoMudar, {this.cor});

  final String nome;
  final T? valor;
  final Map<T, String> opcoes;
  final Color Function(T)? cor;
  final ValueChanged<T?> aoMudar;

  @override
  Widget build(BuildContext context) => DropdownButton<T?>(
    key: ValueKey('filtro-$nome'),
    value: valor,
    hint: Text(nome),
    items: [
      DropdownMenuItem<T?>(child: Text('$nome: todos')),
      for (final o in opcoes.entries)
        DropdownMenuItem<T?>(
          value: o.key,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 8,
            children: [
              if (cor case final c?) Marca(c(o.key), lado: 10),
              Text(o.value),
            ],
          ),
        ),
    ],
    onChanged: aoMudar,
  );
}
