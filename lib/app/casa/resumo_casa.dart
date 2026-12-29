import 'package:flutter/material.dart';

import '../../domain/calculos.dart';
import '../../domain/dinheiro.dart';
import '../../domain/modelos.dart';
import '../estado.dart';
import '../formato.dart';
import '../mes/parcelas_futuras.dart';
import '../tema.dart';
import 'tela_cotas.dart';

typedef Destino = ({String id, String nome, Color cor});

/// Para onde a receita pode ir: Investimento e cada aba.
List<Destino> destinosDasCotas(AppEstado e) => [
  (id: idInvestimento, nome: 'Investimento', cor: Cores.ambar),
  if (e.familiar)
    for (final m in e.abas) (id: m.id, nome: m.nome, cor: Color(m.cor)),
];

String textoDaSobra(Centavos sobra) =>
    sobra < 0 ? 'Faltam ${curtoComSimbolo(-sobra)}' : 'Sobra';

class ResumoCasa extends StatelessWidget {
  const ResumoCasa({super.key});

  @override
  Widget build(BuildContext context) {
    final e = Escopo.de(context);
    final p = context.paleta;
    final linhas = [
      for (final m in e.abas)
        if (e.totais(m) case final t)
          (
            membro: m,
            receita: t.receita,
            saidas: t.gastos + t.investimento,
            saldo: t.saldo,
          ),
    ];
    final saidas = linhas.fold<int>(0, (s, l) => s + l.saidas);
    final diferenca = e.liquida - saidas;
    final sobraCotas = sobraDasCotas(e.liquida, e.cotas);
    void ajustar() => Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => const TelaCotas()),
    );
    TextStyle rotulo() => TextStyle(fontSize: 12, color: p.painelSecundario);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(
        spacing: 12,
        children: [
          Container(
            decoration: decoracaoDoPainel(p),
            padding: const EdgeInsets.all(16),
            child: DefaultTextStyle.merge(
              style: TextStyle(color: p.painelTexto),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: [
                  Row(
                    spacing: 16,
                    children: [
                      Expanded(
                        child: Column(
                          key: const ValueKey('casa-receita'),
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Receita líquida', style: rotulo()),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                curtoComSimbolo(e.liquida),
                                style: display(24),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Column(
                          key: const ValueKey('casa-gastos'),
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Gastos de todos', style: rotulo()),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                curtoComSimbolo(saidas),
                                style: display(24),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  Barra(
                    valor: ocultarValores || e.liquida <= 0
                        ? 0
                        : saidas / e.liquida,
                    altura: 10,
                    cor: diferenca < 0 ? Cores.coral : Cores.lima,
                    trilho: p.painelTrilho,
                  ),
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      Text(
                        diferenca < 0
                            ? 'Passou ${curtoComSimbolo(-diferenca)} da receita'
                            : 'Sobram ${curtoComSimbolo(diferenca)}',
                        key: const ValueKey('casa-diferenca'),
                        style: estiloValor.copyWith(
                          color: ocultarValores
                              ? p.painelTexto
                              : diferenca < 0
                              ? Cores.coral
                              : Cores.lima,
                        ),
                      ),
                      FilledButton(
                        key: const ValueKey('distribuicao'),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 44),
                        ),
                        onPressed: ajustar,
                        child: Text(
                          e.cotas.isEmpty ? 'Definir cotas' : 'Ajustar cotas',
                        ),
                      ),
                    ],
                  ),
                  if (sobraCotas < 0)
                    Text(
                      textoDaSobra(sobraCotas),
                      style: const TextStyle(color: Cores.coral),
                    ),
                ],
              ),
            ),
          ),
          ParcelasFuturas(cor: p.texto),
          DecoratedBox(
            decoration: const BoxDecoration(
              borderRadius: BorderRadius.all(Radius.circular(raioCartao)),
              boxShadow: sombraCartao,
            ),
            child: Material(
              color: p.superficie,
              shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.all(Radius.circular(raioCartao)),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 5,
                          child: Text('Quem', style: context.pequeno),
                        ),
                        for (final t in ['Receita', 'Gastos', 'Diferença'])
                          Expanded(
                            flex: 4,
                            child: Text(
                              t,
                              textAlign: TextAlign.end,
                              style: context.pequeno,
                            ),
                          ),
                      ],
                    ),
                  ),
                  for (final l in linhas)
                    Container(
                      key: ValueKey('casa-linha-${l.membro.id}'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        border: Border(top: BorderSide(color: p.trilho)),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 5,
                            child: Row(
                              spacing: 8,
                              children: [
                                Marca(Color(l.membro.cor), lado: 10),
                                Flexible(
                                  child: Text(
                                    l.membro.nome,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          for (final (v, destaque) in [
                            (l.receita, false),
                            (l.saidas, false),
                            (l.saldo, true),
                          ])
                            Expanded(
                              flex: 4,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerRight,
                                child: Text(
                                  curto(v),
                                  style: estiloValor.copyWith(
                                    fontSize: 14,
                                    color: destaque && !ocultarValores
                                        ? (v < 0 ? p.alerta : p.positivo)
                                        : null,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
