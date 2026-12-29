import 'package:flutter/material.dart';

import '../../domain/modelos.dart';
import '../../domain/planos.dart';
import '../campos.dart';
import '../estado.dart';
import '../formato.dart';
import '../mais/form_membro.dart';
import '../metas/icones_meta.dart';
import '../seletor_cor.dart';
import '../tema.dart';
import 'escolher_item.dart';
import 'form_linha.dart';

Future<void> abrirFormPlano(BuildContext context, {Plano? plano}) =>
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => FormPlano(plano: plano),
      ),
    );

/// Nome, capa e linhas do plano; grava tudo de uma vez.
class FormPlano extends StatefulWidget {
  const FormPlano({super.key, this.plano});

  final Plano? plano;

  @override
  State<FormPlano> createState() => _FormPlanoState();
}

class _FormPlanoState extends State<FormPlano> {
  late final AppEstado e = Escopo.ler(context);
  late final String _id = widget.plano?.id ?? e.novoId();
  late final _nome = TextEditingController(text: widget.plano?.nome);
  late String _icone = widget.plano?.icone ?? 'casa';
  late int _cor = switch (widget.plano) {
    null => coresDeMembro[(e.planos.length + 3) % coresDeMembro.length],
    final p => e.corDoPlano(p).toARGB32(),
  };
  late bool _degrade = widget.plano?.degrade ?? true;
  late final List<LinhaPlano> _linhas = e.linhasDo(_id);

  /// Metas novas das linhas de juntar, gravadas só ao salvar o plano.
  final Map<String, Meta> _metasNovas = {};

  /// Linhas novas feitas de um item do mês: id da linha → item.
  final Map<String, Item> _vincular = {};
  bool _ocupado = false;

  @override
  void dispose() {
    _nome.dispose();
    super.dispose();
  }

  Future<void> _editar([int? i]) async {
    final linha = i == null ? null : _linhas[i];
    final r = await abrirFormLinha(
      context,
      planoId: _id,
      linha: linha,
      metaPendente: _metasNovas[linha?.metaId],
    );
    if (r == null) return;
    setState(() {
      if (linha?.metaId case final antiga?) _metasNovas.remove(antiga);
      if (r.metaNova case final m?) _metasNovas[m.id] = m;
      if (i == null) {
        _linhas.add(r.linha);
      } else {
        _linhas[i] = r.linha;
      }
    });
  }

  /// Uma linha nova a partir de um item do mês, para conferir e ajustar.
  Future<void> _usarItem() async {
    final item = await escolherItemDoMes(
      context,
      usadas: {for (final i in _vincular.values) i.serieId},
    );
    if (item == null) return;
    final serie = await e.serieDo(item);
    if (!mounted) return;
    final r = await abrirFormLinha(
      context,
      planoId: _id,
      linha: linhaDoItem(item, serie, id: e.novoId(), planoId: _id),
      nova: true,
    );
    if (r == null) return;
    setState(() {
      if (r.metaNova case final m?) _metasNovas[m.id] = m;
      _linhas.add(r.linha);
      _vincular[r.linha.id] = item;
    });
  }

  Future<void> _salvar() async {
    if (_ocupado) return;
    _ocupado = true;
    final usadas = {for (final l in _linhas) l.metaId};
    try {
      await e.salvarPlano(
        Plano(
          id: _id,
          nome: _nome.text.trim(),
          icone: _icone,
          cor: _cor,
          degrade: _degrade,
        ),
        _linhas,
        metasNovas: [
          for (final m in _metasNovas.values)
            if (usadas.contains(m.id)) m,
        ],
        vincular: _vincular,
      );
    } catch (_) {
      _ocupado = false;
      rethrow;
    }
    if (mounted) Navigator.pop(context);
  }

  Future<void> _excluir() async {
    if (!await confirmar(
      context,
      'Excluir ${widget.plano!.nome}? Os itens já lançados ficam no mês, '
      'sem plano. As metas também ficam.',
    )) {
      return;
    }
    await e.excluirPlano(widget.plano!);
    if (mounted) Navigator.pop(context);
  }

  String _resumo(LinhaPlano l) => switch (l.tipo) {
    TipoLinha.mensal =>
      '${curtoComSimbolo(l.valor)}/mês · desde ${mesCurto(l.inicio!)}'
          '${l.meses == null ? ' · sem fim' : ' · ${l.meses}x'}',
    TipoLinha.datas => [
      for (final (m, v) in l.datas) '${mesCurto(m)} ${curto(v)}',
    ].join(' · '),
    TipoLinha.juntar => [
      (_metasNovas[l.metaId] ?? e.meta(l.metaId))?.nome ?? 'Meta',
      if (l.valor > 0) '${curtoComSimbolo(l.valor)}/mês',
    ].join(' · '),
  };

  @override
  Widget build(BuildContext context) {
    final p = context.paleta;
    final pode = _nome.text.trim().isNotEmpty && _linhas.isNotEmpty;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.plano == null ? 'Novo plano' : 'Editar plano'),
        actions: [
          TextButton(
            key: const ValueKey('plano-salvar'),
            onPressed: pode ? _salvar : null,
            child: const Text('Salvar'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          TextField(
            key: const ValueKey('plano-nome'),
            controller: _nome,
            decoration: const InputDecoration(
              labelText: 'Nome do plano',
              hintText: 'Apartamento',
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 16),
          Text('Ícone', style: context.pequeno),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final MapEntry(key: chave, value: (icone, nome))
                  in iconesDeMeta.entries)
                Tooltip(
                  message: nome,
                  child: Semantics(
                    selected: _icone == chave,
                    button: true,
                    label: nome,
                    child: Material(
                      color: _icone == chave ? p.texto : p.campo,
                      child: InkWell(
                        onTap: () => setState(() => _icone = chave),
                        child: SizedBox.square(
                          dimension: 44,
                          child: Icon(
                            icone,
                            color: _icone == chave ? p.fundo : p.texto,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Text('Cor', style: context.pequeno),
          const SizedBox(height: 6),
          SeletorDeCor(cor: _cor, aoEscolher: (c) => setState(() => _cor = c)),
          ChaveDoDegrade(
            ligado: _degrade,
            aoMudar: (v) => setState(() => _degrade = v),
          ),
          const SizedBox(height: 20),
          Text('O que faz parte do plano', style: display(18)),
          const SizedBox(height: 4),
          if (_linhas.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'Junte o que você paga todo mês, os pagamentos em datas '
                'e o que precisa juntar até uma data.',
                style: context.pequeno,
              ),
            ),
          for (final (i, l) in _linhas.indexed)
            ListTile(
              key: ValueKey('plano-linha-$i'),
              contentPadding: EdgeInsets.zero,
              title: Text(l.nome),
              subtitle: Text(
                [
                  nomesDoTipo[l.tipo],
                  _resumo(l),
                  if (_vincular.containsKey(l.id)) 'com os itens do mês',
                ].join(' · '),
              ),
              onTap: () => _editar(i),
              trailing: IconButton(
                tooltip: 'Tirar ${l.nome}',
                onPressed: () => setState(() {
                  _vincular.remove(_linhas.removeAt(i).id);
                }),
                icon: const Icon(Icons.close),
              ),
            ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: const ValueKey('plano-nova-linha'),
            onPressed: _editar,
            icon: const Icon(Icons.add),
            label: const Text('Adicionar linha'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: const ValueKey('plano-usar-item'),
            onPressed: _usarItem,
            icon: const Icon(Icons.playlist_add),
            label: const Text('Usar item do mês'),
          ),
          if (widget.plano != null) ...[
            const SizedBox(height: 24),
            TextButton(onPressed: _excluir, child: const Text('Excluir plano')),
          ],
        ],
      ),
    );
  }
}
