import 'package:flutter/material.dart';

import '../ajuda.dart';
import '../../domain/calculos.dart';
import '../campos.dart';
import '../estado.dart';
import '../formato.dart';
import '../seletor_cor.dart';
import '../tema.dart';
import 'form_membro.dart';

class TelaCategorias extends StatelessWidget {
  const TelaCategorias({super.key});

  @override
  Widget build(BuildContext context) {
    final e = Escopo.de(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Categorias'),
        actions: const [BotaoAjuda(Ajuda.categorias)],
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'categoria',
        tooltip: 'Adicionar categoria',
        onPressed: () => _editar(context, e),
        child: const Icon(Icons.add),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 96),
        children: [
          for (final c in e.categorias)
            ListTile(
              leading: Marca(e.corDaCategoria(c), lado: 16),
              title: Text(c),
              subtitle: c == categoriaInvestimento
                  ? const Text('Usada no cálculo do investimento')
                  : e.tetos[c] == null
                  ? null
                  : Text('Teto de ${curtoComSimbolo(e.tetos[c]!)} por mês'),
              onTap: c == categoriaInvestimento
                  ? null
                  : () => _editar(context, e, c),
              trailing: c == categoriaInvestimento
                  ? null
                  : IconButton(
                      tooltip: 'Remover $c',
                      icon: const Icon(Icons.close),
                      onPressed: () => _remover(context, e, c),
                    ),
            ),
        ],
      ),
    );
  }

  Future<void> _remover(BuildContext context, AppEstado e, String c) async {
    if (await confirmar(
      context,
      'Remover $c? Os itens que já usam continuam com ela.',
      acao: 'Remover',
    )) {
      await e.removerCategoria(c);
    }
  }

  Future<void> _editar(
    BuildContext context,
    AppEstado e, [
    String? atual,
  ]) async {
    final campo = TextEditingController(text: atual);
    final teto = TextEditingController(
      text: atual == null ? '' : textoValor(e.tetos[atual]),
    );
    var cor =
        (atual == null
                ? Color(
                    coresDeMembro[e.categorias.length % coresDeMembro.length],
                  )
                : e.corDaCategoria(atual))
            .toARGB32();
    final nome = await showDialog<String>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, mudar) => AlertDialog(
          title: Text(atual == null ? 'Nova categoria' : 'Editar categoria'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 16,
            children: [
              TextField(
                key: const ValueKey('categoria-nome'),
                controller: campo,
                autofocus: atual == null,
                textCapitalization: TextCapitalization.sentences,
              ),
              CampoValor(
                key: const ValueKey('categoria-teto'),
                controle: teto,
                rotulo: 'Teto por mês (opcional)',
                aoMudar: () => mudar(() {}),
              ),
              SeletorDeCor(cor: cor, aoEscolher: (x) => mudar(() => cor = x)),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, campo.text.trim()),
              child: const Text('Salvar'),
            ),
          ],
        ),
      ),
    );
    if (nome == null || nome.isEmpty) return;
    final novoTeto = switch (valorOuZero(teto.text)) {
      final v? when v > 0 => v,
      _ => null,
    };
    if (atual != null && nome == atual) {
      await e.mudarCorDaCategoria(atual, cor);
      if (novoTeto != e.tetos[atual]) {
        await e.mudarTetoDaCategoria(atual, novoTeto);
      }
      return;
    }
    if (e.categorias.any(
      (c) => c != atual && c.toLowerCase() == nome.toLowerCase(),
    )) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Essa categoria já existe.')),
        );
      }
      return;
    }
    if (atual == null) {
      await e.criarCategoria(nome, cor: cor);
    } else {
      await e.renomearCategoria(atual, nome);
      await e.mudarCorDaCategoria(nome, cor);
    }
    if (novoTeto != e.tetos[nome]) await e.mudarTetoDaCategoria(nome, novoTeto);
  }
}
