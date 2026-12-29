import 'package:flutter/material.dart';

import '../../domain/modelos.dart';
import '../estado.dart';
import '../formato.dart';
import '../tema.dart';

/// Faixa "Aportes a confirmar" de uma meta; some quando não há nenhum.
class AportesAConfirmar extends StatelessWidget {
  const AportesAConfirmar({
    super.key,
    required this.meta,
    this.compacto = false,
  });

  final Meta meta;

  /// Embaixo do cartão da meta: só o valor e o toque para confirmar.
  final bool compacto;

  @override
  Widget build(BuildContext context) {
    final e = Escopo.de(context);
    final lista = e.aportesDa(meta);
    if (lista.isEmpty) return const SizedBox.shrink();
    final p = context.paleta;
    final total = lista.fold<int>(0, (a, i) => a + i.valor);
    return Material(
      color: compacto ? p.suave : p.campo,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(raioLeve)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('aportes-${meta.id}'),
        onTap: () => _abrir(context, e, meta, lista),
        child: Padding(
          padding: compacto
              ? const EdgeInsets.symmetric(horizontal: 12, vertical: 8)
              : const EdgeInsets.all(16),
          child: Row(
            spacing: compacto ? 8 : 12,
            children: [
              Icon(
                Icons.savings_outlined,
                size: compacto ? 18 : 24,
                color: compacto ? p.sobreSuave : p.texto,
              ),
              Expanded(
                child: Text(
                  compacto
                      ? 'Confirmar ${curtoComSimbolo(total)}'
                      : 'Aportes a confirmar: ${curtoComSimbolo(total)}',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: compacto ? 13 : null,
                    fontWeight: FontWeight.w600,
                    color: compacto ? p.sobreSuave : null,
                  ),
                ),
              ),
              if (!compacto) const Text('Ver'),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> _abrir(
  BuildContext context,
  AppEstado e,
  Meta meta,
  List<Item> lista,
) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => _FolhaAportes(estado: e, meta: meta, lista: lista),
);

class _FolhaAportes extends StatefulWidget {
  const _FolhaAportes({
    required this.estado,
    required this.meta,
    required this.lista,
  });

  final AppEstado estado;
  final Meta meta;
  final List<Item> lista;

  @override
  State<_FolhaAportes> createState() => _FolhaAportesState();
}

class _FolhaAportesState extends State<_FolhaAportes> {
  late final Set<String> _marcados = {for (final i in widget.lista) i.id};
  bool _ocupado = false;

  List<Item> get _escolhidos => [
    for (final i in widget.lista)
      if (_marcados.contains(i.id)) i,
  ];

  Future<void> _responder({required bool somar}) async {
    if (_ocupado) return;
    _ocupado = true;
    try {
      await widget.estado.responderAportes(
        widget.meta,
        somar: somar ? _escolhidos : const [],
        ignorar: somar ? const [] : _escolhidos,
      );
    } catch (_) {
      _ocupado = false;
      rethrow;
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final total = _escolhidos.fold<int>(0, (a, i) => a + i.valor);
    return FolhaDeBaixo(
      titulo: 'Aportes em ${widget.meta.nome}',
      filhos: [
        Text(
          'Confirme o que você guardou de fato. Só o que confirmar soma '
          'na meta, com a data de hoje. O que não somar fica para os '
          'próximos meses.',
          style: context.pequeno,
        ),
        for (final i in widget.lista)
          CheckboxListTile(
            key: ValueKey('aporte-${i.id}'),
            contentPadding: EdgeInsets.zero,
            value: _marcados.contains(i.id),
            onChanged: (v) => setState(
              () => v ?? false ? _marcados.add(i.id) : _marcados.remove(i.id),
            ),
            title: Text(i.descricao),
            subtitle: Text(
              eAporteDoMes(i)
                  ? nomeDoMes(i.competencia)
                  : '${nomeDoMes(i.competencia)} · '
                        '${i.pago ? 'pago' : 'não marcado como pago'}',
            ),
            secondary: Text(curtoComSimbolo(i.valor)),
          ),
        const SizedBox(height: 8),
        FilledButton(
          key: const ValueKey('aportes-somar'),
          onPressed: total == 0 ? null : () => _responder(somar: true),
          child: Text('Somar ${curtoComSimbolo(total)} na meta'),
        ),
        TextButton(
          key: const ValueKey('aportes-ignorar'),
          onPressed: _escolhidos.isEmpty
              ? null
              : () => _responder(somar: false),
          child: const Text('Não somar estes'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Agora não'),
        ),
      ],
    );
  }
}
