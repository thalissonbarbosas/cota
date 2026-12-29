import 'package:flutter/material.dart';

import '../ajuda.dart';
import '../../domain/modelos.dart';
import '../campos.dart';
import '../estado.dart';
import '../tema.dart';
import 'form_membro.dart';

class TelaMembros extends StatelessWidget {
  const TelaMembros({super.key});

  @override
  Widget build(BuildContext context) {
    final e = Escopo.de(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Membros'),
        actions: const [BotaoAjuda(Ajuda.membros)],
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'membro',
        tooltip: 'Adicionar membro',
        onPressed: () => _editar(context, e),
        child: const Icon(Icons.add),
      ),
      body: ListView(
        children: [
          for (final m in e.membros)
            ListTile(
              leading: Marca(Color(m.cor), lado: 16),
              title: Text(m.nome),
              onTap: () => _editar(context, e, m),
              trailing: m.tipo == TipoMembro.casa || e.pessoas.length == 1
                  ? null
                  : IconButton(
                      tooltip: 'Remover ${m.nome}',
                      icon: const Icon(Icons.close),
                      onPressed: () => _remover(context, e, m),
                    ),
            ),
        ],
      ),
    );
  }

  Future<void> _editar(BuildContext context, AppEstado e, [Membro? m]) async {
    final novo = await abrirFormMembro(
      context,
      membro: m,
      proximaCor: coresDeMembro[(e.pessoas.length + 1) % coresDeMembro.length],
      novoId: e.novoId,
    );
    if (novo != null) await e.salvarMembro(novo);
  }

  Future<void> _remover(BuildContext context, AppEstado e, Membro m) async {
    final avisos = ScaffoldMessenger.of(context);
    if (!await confirmar(context, 'Remover ${m.nome}?', acao: 'Remover')) {
      return;
    }
    if (!await e.removerMembro(m)) {
      avisos.showSnackBar(
        SnackBar(
          content: Text(
            '${m.nome} tem itens, cartões ou metas. '
            'Mova ou exclua antes.',
          ),
        ),
      );
    }
  }
}
