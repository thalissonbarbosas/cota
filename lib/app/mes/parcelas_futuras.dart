import 'package:flutter/material.dart';

import '../../domain/calculos.dart';
import '../../domain/dinheiro.dart';
import '../../domain/modelos.dart';
import '../estado.dart';
import '../formato.dart';
import '../graficos.dart';
import '../tema.dart';

/// "Já comprometido" nos próximos meses (parcelas e o que repete todo
/// mês); o toque abre a lista.
/// Sem [membro], conta a Casa inteira.
class ParcelasFuturas extends StatelessWidget {
  const ParcelasFuturas({super.key, this.membro, required this.cor});

  final Membro? membro;
  final Color cor;

  @override
  Widget build(BuildContext context) {
    final e = Escopo.de(context);
    final p = context.paleta;
    final m = membro;
    final valores = e.comprometidoDa(m);
    if (ocultarValores || !valores.any((v) => v > 0)) {
      return const SizedBox.shrink();
    }
    return Caixa(
      key: const ValueKey('parcelas-futuras'),
      aoTocar: () =>
          _abrirLista(context, e.parcelasEmAbertoDa(m), e.mensaisDa(m)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Row(
            spacing: 8,
            children: [
              const Expanded(
                child: Text(
                  'Já comprometido',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              Flexible(
                child: Text(
                  'próximo mês ${curtoComSimbolo(valores.first)}',
                  overflow: TextOverflow.ellipsis,
                  style: context.pequeno,
                ),
              ),
              Icon(Icons.chevron_right, size: 20, color: p.secundario),
            ],
          ),
          Barras(
            valores: valores,
            rotulos: [
              for (var k = 1; k <= valores.length; k++)
                nomeDoMes(e.mes.somar(k)).substring(0, 3).toLowerCase(),
            ],
            cor: p.trilho,
            destaque: cor,
            destacado: 0,
            rotuloCor: p.secundario,
            altura: 48,
          ),
        ],
      ),
    );
  }
}

void _abrirLista(
  BuildContext context,
  List<ParcelaEmAberto> parcelas,
  List<({Item item, Centavos porMes})> mensais,
) {
  final falta = totalEmAberto(parcelas);
  final porMes = mensais.fold<Centavos>(0, (s, m) => s + m.porMes);
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (c) {
      final p = c.paleta;
      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(c).height * 0.8,
          ),
          child: ListView(
            key: const ValueKey('lista-parcelas'),
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            children: [
              Text('Compromissos em aberto', style: display(22)),
              Text(
                [
                  if (parcelas.isNotEmpty)
                    'Ainda faltam ${curtoComSimbolo(falta)} em parcelas '
                        'depois deste mês',
                  if (mensais.isNotEmpty)
                    '${curtoComSimbolo(porMes)}/mês no que repete todo mês',
                ].join(' · '),
                style: c.pequeno,
              ),
              const SizedBox(height: 8),
              if (parcelas.isNotEmpty && mensais.isNotEmpty)
                const _Secao('Parcelas'),
              for (final x in parcelas)
                Container(
                  key: ValueKey('parcela-${x.item.id}'),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    border: Border(bottom: BorderSide(color: p.trilho)),
                  ),
                  child: Row(
                    spacing: 12,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              x.item.descricao,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              '${x.item.parcela} · ${x.faltam == 1 ? 'falta 1' : 'faltam ${x.faltam}'} · até ${mesCurto(x.ultima)}',
                              style: c.pequeno,
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '${curtoComSimbolo(x.porMes)}/mês',
                            style: estiloValor.copyWith(fontSize: 14),
                          ),
                          Text(
                            'falta ${curtoComSimbolo(x.restante)}',
                            style: c.pequeno,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              if (mensais.isNotEmpty) const _Secao('Todo mês'),
              for (final x in mensais)
                Container(
                  key: ValueKey('mensal-${x.item.id}'),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    border: Border(bottom: BorderSide(color: p.trilho)),
                  ),
                  child: Row(
                    spacing: 12,
                    children: [
                      Expanded(
                        child: Text(
                          x.item.descricao,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      Text(
                        '${curtoComSimbolo(x.porMes)}/mês',
                        style: estiloValor.copyWith(fontSize: 14),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );
}

class _Secao extends StatelessWidget {
  const _Secao(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12, bottom: 2),
    child: Text(
      texto,
      style: context.pequeno.copyWith(fontWeight: FontWeight.w600),
    ),
  );
}
