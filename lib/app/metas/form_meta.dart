import 'package:flutter/material.dart';

import '../../domain/modelos.dart';
import '../campos.dart';
import '../estado.dart';
import '../mais/form_membro.dart';
import '../seletor_cor.dart';
import '../tema.dart';
import '../formato.dart';
import '../seletor_mes.dart';
import 'icones_meta.dart';

Future<void> abrirFormMeta(
  BuildContext context, {
  Meta? meta,
  String? donoId,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => FormMeta(meta: meta, donoId: donoId),
);

class FormMeta extends StatefulWidget {
  const FormMeta({super.key, this.meta, this.donoId});

  final Meta? meta;
  final String? donoId;

  @override
  State<FormMeta> createState() => _FormMetaState();
}

class _FormMetaState extends State<FormMeta> {
  late final e = Escopo.ler(context);
  late final _nome = TextEditingController(text: widget.meta?.nome);
  late final _alvo = TextEditingController(text: textoValor(widget.meta?.alvo));
  late final _atual = TextEditingController(
    text: textoValor(widget.meta?.atual),
  );
  late final _aporte = TextEditingController(
    text: textoValor(widget.meta?.aporte),
  );
  late int _cor =
      (widget.meta == null
              ? Color(
                  coresDeMembro[(e.metas.length + 1) % coresDeMembro.length],
                )
              : e.corDaMeta(widget.meta!))
          .toARGB32();
  late String _dono = widget.meta?.membroId ?? widget.donoId ?? e.abas.first.id;
  late String? _icone = widget.meta == null ? null : chaveDoIcone(widget.meta!);
  late Competencia? _prazo = widget.meta?.prazo;
  late bool _degrade = widget.meta?.degrade ?? true;

  @override
  void dispose() {
    for (final c in [_nome, _alvo, _atual, _aporte]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _valido {
    return _nome.text.trim().isNotEmpty &&
        (valorOuZero(_alvo.text) ?? 0) > 0 &&
        (valorOuZero(_atual.text) ?? -1) >= 0 &&
        (valorOuZero(_aporte.text) ?? -1) >= 0;
  }

  bool _ocupado = false;

  String get _palpite => chaveDoIcone(
    Meta(id: '', nome: _nome.text, alvo: 0, atual: 0, aporte: 0),
  );

  Future<void> _salvar() async {
    if (_ocupado) return;
    _ocupado = true;
    await e.salvarMeta(
      Meta(
        id: widget.meta?.id ?? e.novoId(),
        nome: _nome.text.trim(),
        alvo: valorOuZero(_alvo.text)!,
        atual: valorOuZero(_atual.text)!,
        aporte: valorOuZero(_aporte.text)!,
        membroId: _dono,
        cor: _cor,
        icone: _icone,
        prazo: _prazo,
        degrade: _degrade,
      ),
    );
    if (mounted) Navigator.pop(context);
  }

  Future<void> _excluir() async {
    if (!await confirmar(context, 'Excluir ${widget.meta!.nome}?')) return;
    await e.excluirMeta(widget.meta!);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    void mudou() => setState(() {});
    return FolhaDeBaixo(
      titulo: widget.meta == null ? 'Nova meta' : 'Editar meta',
      filhos: [
        TextField(
          key: const ValueKey('meta-nome'),
          controller: _nome,
          decoration: const InputDecoration(labelText: 'Nome'),
          onChanged: (_) => mudou(),
        ),
        CampoValor(
          key: const ValueKey('meta-alvo'),
          controle: _alvo,
          rotulo: 'Alvo',
          aoMudar: mudou,
        ),
        CampoValor(controle: _atual, rotulo: 'Valor atual', aoMudar: mudou),
        CampoValor(
          key: const ValueKey('meta-aporte'),
          controle: _aporte,
          rotulo: 'Aporte por mês',
          aoMudar: mudou,
        ),
        Row(
          children: [
            Expanded(
              child: InkWell(
                key: const ValueKey('meta-form-prazo'),
                onTap: () async {
                  final hoje = e.mesDeHoje;
                  final escolhido = await escolherMes(
                    context,
                    marcado: _prazo ?? hoje.somar(12),
                    minimo: hoje.proxima(),
                  );
                  if (escolhido != null) setState(() => _prazo = escolhido);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Data da meta', style: context.pequeno),
                      Text(
                        _prazo == null ? 'Sem data' : nomeDoMes(_prazo!),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (_prazo != null)
              IconButton(
                tooltip: 'Tirar a data',
                onPressed: () => setState(() => _prazo = null),
                icon: const Icon(Icons.close),
              ),
          ],
        ),
        const TituloFolha('Ícone da capa'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final MapEntry(key: chave, value: (icone, nome))
                in iconesDeMeta.entries)
              _BotaoIcone(
                key: ValueKey('meta-icone-$chave'),
                icone: icone,
                nome: nome,
                marcado: (_icone ?? _palpite) == chave,
                aoTocar: () => setState(() => _icone = chave),
              ),
          ],
        ),
        SeletorDeCor(cor: _cor, aoEscolher: (c) => setState(() => _cor = c)),
        ChaveDoDegrade(
          ligado: _degrade,
          aoMudar: (v) => setState(() => _degrade = v),
        ),
        if (e.abas.length > 1)
          DropdownButtonFormField<String>(
            initialValue: _dono,
            decoration: const InputDecoration(labelText: 'De quem'),
            items: [
              for (final m in e.membros)
                DropdownMenuItem(
                  value: m.id,
                  child: Row(
                    spacing: 8,
                    children: [Marca(Color(m.cor), lado: 12), Text(m.nome)],
                  ),
                ),
            ],
            onChanged: (v) => _dono = v!,
          ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _valido ? _salvar : null,
          child: const Text('Salvar'),
        ),
        if (widget.meta != null)
          TextButton(onPressed: _excluir, child: const Text('Excluir meta')),
      ],
    );
  }
}

class _BotaoIcone extends StatelessWidget {
  const _BotaoIcone({
    super.key,
    required this.icone,
    required this.nome,
    required this.marcado,
    required this.aoTocar,
  });

  final IconData icone;
  final String nome;
  final bool marcado;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    final p = context.paleta;
    return Tooltip(
      message: nome,
      child: Semantics(
        selected: marcado,
        button: true,
        label: nome,
        child: Material(
          color: marcado ? p.texto : p.campo,
          child: InkWell(
            onTap: aoTocar,
            child: SizedBox.square(
              dimension: 48,
              child: Icon(icone, color: marcado ? p.fundo : p.texto),
            ),
          ),
        ),
      ),
    );
  }
}
