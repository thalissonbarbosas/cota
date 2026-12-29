import 'package:flutter/material.dart';

import '../domain/modelos.dart';
import 'formato.dart';
import 'tema.dart';

/// Folha com os 12 meses de um ano; meses antes de [minimo] ficam apagados.
Future<Competencia?> escolherMes(
  BuildContext context, {
  required Competencia marcado,
  required Competencia minimo,
}) {
  var ano = marcado.ano;
  return showModalBottomSheet<Competencia>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, mudar) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  IconButton(
                    tooltip: 'Ano anterior',
                    onPressed: ano <= minimo.ano
                        ? null
                        : () => mudar(() => ano--),
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Expanded(
                    child: Text(
                      '$ano',
                      textAlign: TextAlign.center,
                      style: display(22),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Próximo ano',
                    onPressed: () => mudar(() => ano++),
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              GridView.count(
                crossAxisCount: 4,
                shrinkWrap: true,
                mainAxisSpacing: 6,
                crossAxisSpacing: 6,
                childAspectRatio: 1.6,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  for (var m = 1; m <= 12; m++)
                    _BotaoMes(
                      mes: Competencia(ano, m),
                      aberto: Competencia(ano, m) == marcado,
                      ativo: Competencia(ano, m).compareTo(minimo) >= 0,
                      aoTocar: () => Navigator.pop(c, Competencia(ano, m)),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _BotaoMes extends StatelessWidget {
  const _BotaoMes({
    required this.mes,
    required this.aberto,
    required this.ativo,
    required this.aoTocar,
  });

  final Competencia mes;
  final bool aberto;
  final bool ativo;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    final p = context.paleta;
    return Material(
      color: aberto ? p.texto : p.campo,
      child: InkWell(
        onTap: ativo ? aoTocar : null,
        child: Center(
          child: Text(
            nomeDoMes(mes).substring(0, 3),
            style: TextStyle(
              fontWeight: aberto ? FontWeight.w600 : FontWeight.w500,
              color: aberto
                  ? p.fundo
                  : ativo
                  ? p.texto
                  : p.contorno,
            ),
          ),
        ),
      ),
    );
  }
}
