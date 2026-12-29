import 'package:flutter/material.dart';

import '../../domain/modelos.dart';
import '../campos.dart';
import '../estado.dart';
import '../mais/form_membro.dart';
import '../seletor_cor.dart';
import 'bancos.dart';
import '../tema.dart';

Future<void> abrirFormCartao(BuildContext context, {Cartao? cartao}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => FormCartao(cartao: cartao),
    );

class FormCartao extends StatefulWidget {
  const FormCartao({super.key, this.cartao});

  final Cartao? cartao;

  @override
  State<FormCartao> createState() => _FormCartaoState();
}

class _FormCartaoState extends State<FormCartao> {
  late final e = Escopo.ler(context);
  late final _nome = TextEditingController(text: widget.cartao?.nome);
  late final _banco = TextEditingController(text: widget.cartao?.banco);
  late final _limite = TextEditingController(
    text: textoValor(widget.cartao?.limite),
  );
  late final _dia = TextEditingController(
    text: widget.cartao?.vencimentoDia?.toString() ?? '',
  );
  late final _fecha = TextEditingController(
    text: widget.cartao?.fechamentoDia?.toString() ?? '',
  );
  late String _titular = widget.cartao == null
      ? e.aba.id
      : widget.cartao!.titularId ?? idCasa;
  late int _cor = switch (widget.cartao) {
    null => coresDeMembro[e.cartoes.length % coresDeMembro.length],
    final c => c.cor ?? e.corDoCartao(c.semCorDoBanco()).toARGB32(),
  };
  late bool _corDoBanco = widget.cartao?.corDoBanco ?? true;
  late bool _degrade = widget.cartao?.degrade ?? true;

  @override
  void dispose() {
    for (final c in [_nome, _banco, _limite, _dia, _fecha]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _valido {
    bool diaOk(TextEditingController c) {
      final dia = int.tryParse(c.text);
      return c.text.trim().isEmpty || (dia != null && dia >= 1 && dia <= 31);
    }

    return _nome.text.trim().isNotEmpty &&
        valorOuZero(_limite.text) != null &&
        diaOk(_dia) &&
        diaOk(_fecha);
  }

  bool _ocupado = false;

  bool get _usaBanco => _corDoBanco && estiloDoBanco(_banco.text) != null;

  Future<void> _salvar() async {
    if (_ocupado) return;
    _ocupado = true;
    final limite = valorOuZero(_limite.text) ?? 0;
    await e.salvarCartao(
      Cartao(
        id: widget.cartao?.id ?? e.novoId(),
        nome: _nome.text.trim(),
        banco: _banco.text.trim().isEmpty ? null : _banco.text.trim(),
        titularId: _titular,
        cor: _cor,
        corDoBanco: _corDoBanco,
        degrade: _degrade,
        limite: limite == 0 ? null : limite,
        vencimentoDia: int.tryParse(_dia.text),
        fechamentoDia: int.tryParse(_fecha.text),
      ),
    );
    if (mounted) Navigator.pop(context);
  }

  Future<void> _excluir() async {
    final c = widget.cartao!;
    if (!await confirmar(
      context,
      'Excluir ${c.nome}? Os itens lançados nele ficam.',
    )) {
      return;
    }
    await e.excluirCartao(c);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => FolhaDeBaixo(
    titulo: widget.cartao == null ? 'Novo cartão' : 'Editar cartão',
    filhos: [
      TextField(
        key: const ValueKey('cartao-nome'),
        controller: _nome,
        decoration: const InputDecoration(labelText: 'Nome'),
        onChanged: (_) => setState(() {}),
      ),
      TextField(
        key: const ValueKey('cartao-banco'),
        controller: _banco,
        decoration: const InputDecoration(labelText: 'Banco'),
        onChanged: (_) => setState(() {}),
      ),
      if (estiloDoBanco(_banco.text) case final b?)
        _CoresDoBanco(
          banco: b,
          marcado: _corDoBanco,
          aoTocar: () => setState(() => _corDoBanco = true),
        ),
      SeletorDeCor(
        cor: _usaBanco ? null : _cor,
        aoEscolher: (c) => setState(() {
          _cor = c;
          _corDoBanco = false;
        }),
      ),
      ChaveDoDegrade(
        ligado: _degrade,
        aoMudar: (v) => setState(() => _degrade = v),
      ),
      DropdownButtonFormField<String>(
        initialValue: _titular,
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
        onChanged: (v) => _titular = v!,
      ),
      CampoValor(
        controle: _limite,
        rotulo: 'Limite',
        aoMudar: () => setState(() {}),
      ),
      TextField(
        controller: _dia,
        keyboardType: TextInputType.number,
        decoration: const InputDecoration(labelText: 'Dia do vencimento'),
        onChanged: (_) => setState(() {}),
      ),
      TextField(
        key: const ValueKey('cartao-fechamento'),
        controller: _fecha,
        keyboardType: TextInputType.number,
        decoration: const InputDecoration(
          labelText: 'Dia do fechamento',
          helperText: 'Compras depois desse dia vão para a fatura seguinte.',
        ),
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 16),
      FilledButton(
        onPressed: _valido ? _salvar : null,
        child: const Text('Salvar'),
      ),
      if (widget.cartao != null)
        TextButton(onPressed: _excluir, child: const Text('Excluir cartão')),
    ],
  );
}

/// A opção de usar as cores do banco reconhecido.
class _CoresDoBanco extends StatelessWidget {
  const _CoresDoBanco({
    required this.banco,
    required this.marcado,
    required this.aoTocar,
  });

  final EstiloDeBanco banco;
  final bool marcado;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    final p = context.paleta;
    final frente = sobre(banco.fundo[1]);
    return Material(
      key: const ValueKey('cores-do-banco'),
      color: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(raioLeve),
        side: BorderSide(
          color: marcado ? p.texto : p.trilho,
          width: marcado ? 2 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: aoTocar,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            spacing: 12,
            children: [
              Container(
                width: 56,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(raioLeve),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: banco.fundo,
                  ),
                ),
                child: marcado
                    ? Icon(Icons.check, size: 20, color: frente)
                    : null,
              ),
              Expanded(
                child: Text(
                  'Cores do ${banco.marca}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
