import 'package:flutter/material.dart';

import '../../domain/modelos.dart';
import '../estado.dart';
import '../formato.dart';
import '../tema.dart';

/// Exclui e oferece "Desfazer" por 5 segundos. Devolve false se cancelou.
Future<bool> excluirItem(BuildContext context, Item item) async {
  final estado = Escopo.ler(context);
  final avisos = ScaffoldMessenger.of(context);
  var eProximas = false;
  final parcela = item.parcela;
  if (parcela != null && !parcela.ultima) {
    final escolha = await showModalBottomSheet<bool>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const TituloFolha('Excluir parcelado'),
            ListTile(
              leading: const Icon(Icons.event_busy_outlined),
              title: Text('Só esta parcela (${nomeDoMes(item.competencia)})'),
              onTap: () => Navigator.pop(c, false),
            ),
            ListTile(
              leading: const Icon(Icons.delete_sweep_outlined),
              title: Text(
                'Esta e as próximas (${parcela.atual} a ${parcela.total})',
              ),
              onTap: () => Navigator.pop(c, true),
            ),
          ],
        ),
      ),
    );
    if (escolha == null) return false;
    eProximas = escolha;
  }
  final removidos = await estado.excluirItem(item, eProximas: eProximas);
  avisos.clearSnackBars();
  avisos.showSnackBar(
    SnackBar(
      content: Text('${item.descricao} excluído'),
      duration: const Duration(seconds: 5),
      persist: false,
      action: SnackBarAction(
        label: 'Desfazer',
        onPressed: () => estado.restaurarItens(removidos),
      ),
    ),
  );
  return true;
}

/// Devolve false se cancelou.
Future<bool> moverItem(BuildContext context, Item item) async {
  final estado = Escopo.ler(context);
  final destino = await showModalBottomSheet<String>(
    context: context,
    builder: (c) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const TituloFolha('Mover para'),
          for (final m in estado.abas)
            if (item.cartaoId == null &&
                (item.dividido || m.id != item.membroId))
              ListTile(
                leading: Marca(Color(m.cor), lado: 16),
                title: Text(m.nome),
                onTap: () => Navigator.pop(c, m.id),
              ),
          ListTile(
            leading: const Icon(Icons.event_outlined),
            title: Text(nomeDoMes(item.competencia.proxima())),
            onTap: () => Navigator.pop(c, ''),
          ),
        ],
      ),
    ),
  );
  if (destino == null) return false;
  if (destino.isEmpty) {
    await estado.moverParaProximoMes(item);
  } else {
    await estado.moverPara(item, destino);
  }
  return true;
}
