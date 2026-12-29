import 'package:flutter/material.dart';

import '../../domain/calculos.dart';
import '../../domain/modelos.dart';
import '../estado.dart';
import '../circulo_check.dart';
import '../formato.dart';
import '../cartoes/tela_fatura.dart';
import '../tema.dart';
import 'acoes_item.dart';
import 'deslizavel.dart';
import 'folha_item.dart';

class TituloGrupo extends StatelessWidget {
  const TituloGrupo(this.texto, {super.key, this.total, this.cor});

  final String texto;
  final int? total;
  final Color? cor;

  @override
  Widget build(BuildContext context) {
    final estilo = context.pequeno.copyWith(fontWeight: FontWeight.w600);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          if (cor case final c?) ...[
            Marca(c, lado: 10),
            const SizedBox(width: 8),
          ],
          Expanded(child: Text(texto, style: estilo)),
          if (total case final t?) Text(reais(t), style: estilo),
        ],
      ),
    );
  }
}

/// Detalhe abaixo da descrição: pagamento, parcela, repetição e divisão.
String detalheDoItem(AppEstado e, Item i) => [
  if (e.cartao(i.cartaoId) case final c?) c.nome else ?i.formaPagamento,
  if (i.parcela != null) '${i.parcela}',
  if (i.recorrente) 'repete todo mês',
  if (i.meta != null) 'meta ${curto(i.meta!)}',
  if (i.dividido) '÷ total ${curto(i.valor)}',
  if (e.linhaPlano(i.linhaPlanoId) != null) 'do plano',
  if (e.meta(i.metaId) != null)
    i.aporte == EstadoAporte.pendente
        ? 'aporte a confirmar'
        : 'aporte respondido',
].join(' · ');

/// A fatura do cartão como um item do mês; pagar marca os itens dela.
class LinhaFatura extends StatelessWidget {
  const LinhaFatura({super.key, required this.fatura});

  final FaturaNaAba fatura;

  @override
  Widget build(BuildContext context) {
    final e = Escopo.de(context);
    final cor = Color(e.aba.cor);
    final n = fatura.itens.length;
    return InkWell(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => TelaFatura(cartao: fatura.cartao),
        ),
      ),
      child: Container(
        color: context.paleta.superficie,
        constraints: const BoxConstraints(minHeight: 62),
        padding: const EdgeInsets.only(left: 8, right: 20),
        child: Row(
          children: [
            CirculoDeCheck(
              key: ValueKey('fatura-${fatura.cartao.id}'),
              value: fatura.paga,
              cor: cor,
              rotulo: fatura.cartao.nome,
              onChanged: () => e.alternarFaturaPaga(fatura.fatura),
            ),
            Icon(
              Icons.credit_card,
              size: 22,
              color: e.corDoCartao(fatura.cartao),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    fatura.cartao.nome,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    [
                      fatura.fatura.total == null
                          ? 'soma dos itens'
                          : 'fatura de ${curto(fatura.fatura.valor)}',
                      if (n > 0) n == 1 ? '1 item' : '$n itens',
                    ].join(' · '),
                    style: context.pequeno,
                  ),
                ],
              ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 140),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(reais(fatura.valor), style: estiloValor),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class LinhaItem extends StatelessWidget {
  const LinhaItem({super.key, required this.item, this.recuado = false});

  final Item item;

  /// Dentro da fatura, abaixo da linha do cartão.
  final bool recuado;

  @override
  Widget build(BuildContext context) {
    final e = Escopo.de(context);
    final detalhe = detalheDoItem(e, item);
    final cor = Color(e.aba.cor);
    final fatura = e.faturaDe(item.cartaoId);
    return Deslizavel(
      acoes: [
        AcaoDeslize(
          'Mover',
          const Color(0xFF4A505C),
          () => moverItem(context, item),
          icone: Icons.drive_file_move_outline,
        ),
        AcaoDeslize(
          'Excluir',
          const Color(0xFFA8401C),
          () => excluirItem(context, item),
          icone: Icons.delete_outline,
        ),
      ],
      child: InkWell(
        onTap: () => abrirFolhaItem(context, item: item),
        child: Container(
          decoration: BoxDecoration(
            color: context.paleta.fundo,
            border: Border(
              left: BorderSide(
                color: e.corDaCategoria(item.categoria),
                width: 4,
              ),
              bottom: BorderSide(color: context.paleta.trilho),
            ),
          ),
          constraints: const BoxConstraints(minHeight: 58),
          padding: EdgeInsets.only(left: recuado ? 36 : 8, right: 20),
          child: Row(
            children: [
              CirculoDeCheck(
                key: ValueKey('pago-${item.id}'),
                value: fatura?.paga ?? item.pago,
                cor: cor,
                rotulo: item.descricao,
                onChanged: fatura != null ? null : () => e.alternarPago(item),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.descricao,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    if (detalhe.isNotEmpty)
                      Text(detalhe, style: context.pequeno),
                    if (item.meta case final meta?) BarraMeta(item.valor, meta),
                  ],
                ),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 140),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(reais(e.valorNaAba(item)), style: estiloValor),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Progresso da meta do item; laranja quando passou.
class BarraMeta extends StatelessWidget {
  const BarraMeta(this.gasto, this.meta, {super.key});

  final int gasto;
  final int meta;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 4, right: 12),
    child: Barra(
      valor: progressoDaMeta(gasto, meta),
      altura: 6,
      cor: passouDaMeta(gasto, meta)
          ? Cores.coralForte
          : context.paleta.positivo,
      trilho: context.paleta.trilho,
    ),
  );
}
