import 'dart:math';

import 'dinheiro.dart';
import 'modelos.dart';

/// Regras de cálculo da planilha, sem UI e sem banco.
/// Cada função aqui tem exemplos em `docs/regras-de-calculo.md`.

/// Receita bruta + extras − impostos.
Centavos receitaLiquida({
  required Centavos receita,
  Centavos extras = 0,
  Centavos impostos = 0,
}) => receita + extras - impostos;

/// Saldo previsto de um membro: receita − gastos − investimento.
Centavos saldoPrevisto({
  required Centavos receita,
  required Centavos gastos,
  Centavos investimento = 0,
}) => receita - gastos - investimento;

/// Quanto da receita líquida ainda não foi distribuído em cotas.
/// Negativo quando as cotas passam da receita ("Faltam R$ X").
Centavos sobraDasCotas(Centavos liquida, Iterable<Cota> cotas) =>
    liquida - cotas.fold<Centavos>(0, (soma, c) => soma + c.valor);

/// Percentual inteiro de [parte] sobre [total], arredondado ao mais próximo.
/// Zero quando o total é zero ou negativo.
int percentual(Centavos parte, Centavos total) {
  if (total <= 0) return 0;
  return ((parte * 100) / total).round();
}

/// 100% em pontos-base: o maior peso de uma divisão.
const pesoMaximo = 10000;

/// Divide [valor] pelos pesos (pontos-base) e devolve centavos por membro.
///
/// A soma das partes é sempre igual ao valor: os centavos que sobram do
/// arredondamento vão para as maiores frações, e no empate para quem vem
/// primeiro.
Map<String, Centavos> dividir(Centavos valor, Map<String, int> pesos) {
  if (pesos.values.any((p) => p > pesoMaximo)) {
    throw ArgumentError('Peso acima de 100%.');
  }
  final ids = pesos.keys.toList();
  final somaPesos = pesos.values.fold<int>(0, (s, p) => s + p);
  if (ids.isEmpty || somaPesos <= 0) {
    throw ArgumentError('A divisão precisa de pelo menos um peso positivo.');
  }
  if (valor < 0) {
    return dividir(-valor, pesos).map((id, parte) => MapEntry(id, -parte));
  }
  final partes = <String, Centavos>{};
  final restos = <String, int>{};
  var distribuido = 0;
  for (final id in ids) {
    final bruto = valor * pesos[id]!;
    final parte = bruto ~/ somaPesos;
    partes[id] = parte;
    restos[id] = bruto % somaPesos;
    distribuido += parte;
  }
  final ordem = [...ids]
    ..sort((a, b) {
      final r = restos[b]!.compareTo(restos[a]!);
      return r != 0 ? r : ids.indexOf(a).compareTo(ids.indexOf(b));
    });
  var faltam = valor - distribuido;
  for (var i = 0; faltam > 0; i++, faltam--) {
    final id = ordem[i % ordem.length];
    partes[id] = partes[id]! + 1;
  }
  return partes;
}

/// Meio a meio entre os membros informados (pesos iguais).
Map<String, int> divisaoIgual(Iterable<String> membros) {
  final lista = membros.toList();
  return {for (final m in lista) m: 10000 ~/ lista.length};
}

/// Quanto o item pesa para [membroId]: o valor inteiro se é dele e não é
/// dividido, a parte dele se é dividido, ou zero.
Centavos parteDoMembro(Item item, String membroId) {
  if (item.dividido) {
    return dividir(item.valor, item.divisao!)[membroId] ?? 0;
  }
  return item.membroId == membroId ? item.valor : 0;
}

/// Totais de um membro no mês, como no topo de cada aba.
class TotaisMembro {
  const TotaisMembro({
    required this.receita,
    required this.investimento,
    required this.gastos,
    required this.pago,
  });

  final Centavos receita;
  final Centavos investimento;
  final Centavos gastos;
  final Centavos pago;

  Centavos get saldo => saldoPrevisto(
    receita: receita,
    gastos: gastos,
    investimento: investimento,
  );

  Centavos get aPagar => gastos - pago;
}

/// Categoria que conta como investimento, e não como gasto.
const categoriaInvestimento = 'Investimento';

/// Totais de um membro a partir dos itens do mês. Itens da categoria
/// Investimento saem dos gastos, como no SUMIF da planilha.
/// Cada item conta para o seu membro, no cartão ou não; o resto da fatura
/// (total digitado menos os itens) conta para o titular do cartão.
TotaisMembro totaisDoMes({
  required String membroId,
  required Iterable<Item> itens,
  required Centavos receita,
  Centavos investimentoFixo = 0,
  Iterable<FaturaDoMes> faturas = const [],
}) {
  // Aporte pulado não conta no mês.
  itens = itens.where((i) => i.aporte != EstadoAporte.ignorado);
  final investimento = itens
      .where((i) => i.categoria == categoriaInvestimento)
      .fold<Centavos>(0, (s, i) => s + parteDoMembro(i, membroId));
  final base = totaisDoMembro(
    membroId: membroId,
    itens: itens.where((i) => i.categoria != categoriaInvestimento),
    receita: receita,
    investimento: investimentoFixo + investimento,
  );
  final minhas = faturas.where((f) => f.donoId == membroId);
  final resto = minhas.fold<Centavos>(0, (s, f) => s + f.resto);
  final pago = minhas
      .where((f) => f.paga)
      .fold<Centavos>(0, (s, f) => s + f.resto);
  return TotaisMembro(
    receita: base.receita,
    investimento: base.investimento,
    gastos: base.gastos + resto,
    pago: base.pago + pago,
  );
}

TotaisMembro totaisDoMembro({
  required String membroId,
  required Iterable<Item> itens,
  required Centavos receita,
  Centavos investimento = 0,
}) {
  var gastos = 0;
  var pago = 0;
  for (final item in itens) {
    final parte = parteDoMembro(item, membroId);
    gastos += parte;
    if (item.pago) pago += parte;
  }
  return TotaisMembro(
    receita: receita,
    investimento: investimento,
    gastos: gastos,
    pago: pago,
  );
}

/// Itens do mês seguinte: recorrentes de novo (não pagos) e cada parcelado
/// na próxima parcela. Parcelas na última não seguem; avulsos não seguem.
/// [novoId] gera o id de cada item copiado.
List<Item> gerarProximoMes(
  Iterable<Item> itensDoMes,
  String Function(Item origem) novoId,
) {
  final proximos = <Item>[];
  for (final item in itensDoMes) {
    final competencia = item.competencia.proxima();
    if (item.parcela != null) {
      final proxima = item.parcela!.proxima();
      if (proxima == null) continue;
      proximos.add(
        item.copyWith(
          id: novoId(item),
          competencia: competencia,
          parcela: proxima,
          pago: false,
          serie: item.serieId,
          excluido: false,
          aporte: EstadoAporte.pendente,
        ),
      );
    } else if (item.recorrente) {
      proximos.add(
        item.copyWith(
          id: novoId(item),
          competencia: competencia,
          pago: false,
          serie: item.serieId,
          excluido: false,
          aporte: EstadoAporte.pendente,
        ),
      );
    }
  }
  return proximos;
}

/// Quanto a fatura conta no mês: o total digitado ou, sem ele, a soma dos
/// itens lançados no cartão.
Centavos valorDaFatura({Centavos? total, required Iterable<Item> itens}) =>
    total ?? itens.fold<Centavos>(0, (s, i) => s + i.valor);

/// Progresso de um item com meta, de 0 em diante (1.0 = bateu a meta).
double progressoDaMeta(Centavos gasto, Centavos meta) =>
    meta <= 0 ? 0 : gasto / meta;

bool passouDaMeta(Centavos gasto, Centavos meta) => gasto > meta;

/// O aporte de [mes]: o da fase que cobre o mês; antes do fim da última
/// fase, o aporte da meta; depois dela, o [foraDasFases] contado de
/// [desde] (o mês de hoje). Nunca mais do que falta; zero com a meta
/// pausada ou sem aporte.
Centavos aporteDoMes(Meta meta, Competencia mes, {Competencia? desde}) {
  final falta = meta.alvo - meta.atual;
  if (meta.pausada || falta <= 0) return 0;
  return max(0, min(_pedidoNoMes(meta, mes, desde ?? mes), falta));
}

Centavos _pedidoNoMes(Meta meta, Competencia mes, Competencia desde) {
  final fase = meta.fases.where((f) => f.contem(mes)).firstOrNull;
  if (fase != null) return fase.valor;
  final fim = fimDasFases(meta);
  if (fim == null || mes.compareTo(fim) <= 0) return meta.aporte;
  return foraDasFases(meta, desde);
}

/// O último mês com fase; null sem fases.
Competencia? fimDasFases(Meta meta) => meta.fases.isEmpty
    ? null
    : meta.fases
          .map((f) => f.fim)
          .reduce((a, b) => a.compareTo(b) >= 0 ? a : b);

/// O aporte automático, dos meses depois da última fase. Sem fases ou sem
/// data, o aporte da meta; com os dois, o que falta menos as fases e o
/// aporte da meta nos meses sem fase antes do fim delas, de [desde] até a
/// data, dividido pelos meses depois da última fase (para cima).
Centavos foraDasFases(Meta meta, Competencia desde) {
  final prazo = meta.prazo;
  final fim = fimDasFases(meta);
  if (fim == null || prazo == null) return meta.aporte;
  var pedido = 0, livres = 0;
  for (var m = desde; m.compareTo(prazo) <= 0; m = m.proxima()) {
    final fase = meta.fases.where((f) => f.contem(m)).firstOrNull;
    if (fase != null) {
      pedido += fase.valor;
    } else if (m.compareTo(fim) <= 0) {
      pedido += meta.aporte;
    } else {
      livres++;
    }
  }
  if (livres == 0) return meta.aporte;
  final resto = max(0, meta.alvo - meta.atual - pedido);
  return (resto + livres - 1) ~/ livres;
}

/// Meses que faltam para atingir a meta com o aporte informado.
/// Zero se já atingiu; null se o aporte é zero.
int? mesesParaMeta(Meta meta, Centavos aporte) {
  final falta = meta.alvo - meta.atual;
  if (falta <= 0) return 0;
  if (aporte <= 0) return null;
  return (falta + aporte - 1) ~/ aporte;
}

/// Mês previsto para atingir a meta, contando a partir de [hoje]
/// (o aporte de [hoje] já conta como o primeiro).
Competencia? mesPrevistoDaMeta(Meta meta, Centavos aporte, Competencia hoje) {
  final meses = mesesParaMeta(meta, aporte);
  if (meses == null) return null;
  if (meses == 0) return hoje;
  return hoje.somar(meses - 1);
}

/// Meses de aporte do mês seguinte a [hoje] até [prazo], inclusive.
int mesesAtePrazo(Competencia hoje, Competencia prazo) {
  final n = (prazo.ano * 12 + prazo.mes) - (hoje.ano * 12 + hoje.mes);
  return n < 0 ? 0 : n;
}

/// Quanto a meta terá no [prazo] com o [aporte] a partir do mês seguinte a
/// [hoje], e o aporte mensal que chega exatamente no alvo.
({Centavos naData, Centavos ideal, int meses}) projecaoDaMeta(
  Meta meta,
  Centavos aporte,
  Competencia hoje,
  Competencia prazo,
) {
  final n = mesesAtePrazo(hoje, prazo);
  final falta = meta.alvo - meta.atual;
  final ideal = meta.fases.isNotEmpty
      ? foraDasFases(meta, hoje.proxima())
      : falta <= 0
      ? 0
      : (n == 0 ? falta : (falta + n - 1) ~/ n);
  return (naData: guardadoEm(meta, aporte, hoje, n), ideal: ideal, meses: n);
}

/// O guardado depois de [k] meses de aporte a partir do mês seguinte a
/// [hoje]: sem fases, [aporte] por mês; com fases, o pedido de cada mês
/// (o da fase, o aporte da meta antes do fim delas e, depois, o automático).
Centavos guardadoEm(Meta meta, Centavos aporte, Competencia hoje, int k) {
  if (meta.fases.isEmpty) return meta.atual + aporte * k;
  var total = meta.atual;
  for (var i = 1; i <= k; i++) {
    total += _pedidoNoMes(meta, hoje.somar(i), hoje.proxima());
  }
  return total;
}

/// O mês em que a compra feita em [data] no [cartao] é paga: depois do
/// fechamento ela vai para a fatura seguinte, e a fatura vence no mês do
/// fechamento ou, se o vencimento vem antes do fechamento no calendário,
/// no mês seguinte.
Competencia mesDaFatura(DateTime data, Cartao cartao) {
  var mes = Competencia(data.year, data.month);
  final fecha = cartao.fechamentoDia;
  if (fecha == null) return mes;
  if (data.day > fecha) mes = mes.proxima();
  final vence = cartao.vencimentoDia;
  return vence != null && vence <= fecha ? mes.proxima() : mes;
}

/// Quanto as parcelas e os itens que repetem todo mês em [itens] já tomam
/// de cada um dos próximos [meses] meses, com [peso] dando a parte de quem
/// olha. Parcela conta até a última; o que repete, em todos.
/// [fim] dá o último mês de um item que repete, quando ele tem fim (o de
/// uma linha de plano).
List<Centavos> comprometidoPorMes(
  Iterable<Item> itens,
  Centavos Function(Item) peso, {
  int meses = 6,
  Competencia? Function(Item)? fim,
}) {
  final r = List<Centavos>.filled(meses, 0);
  for (final i in itens) {
    final p = i.parcela;
    var ate = 0;
    if (p != null) {
      ate = p.total - p.atual;
    } else if (i.recorrente) {
      ate = meses;
      if (fim?.call(i) case final f?) {
        ate =
            (f.ano * 12 + f.mes) - (i.competencia.ano * 12 + i.competencia.mes);
      }
    }
    for (var k = 1; k <= ate && k <= meses; k++) {
      r[k - 1] += peso(i);
    }
  }
  return r;
}

/// Os itens que repetem todo mês (sem parcelas), do maior para o menor.
List<({Item item, Centavos porMes})> mensaisEmAberto(
  Iterable<Item> itens,
  Centavos Function(Item) peso,
) =>
    [
      for (final i in itens)
        if (i.recorrente && i.parcela == null && peso(i) != 0)
          (item: i, porMes: peso(i)),
    ]..sort((a, b) {
      final v = b.porMes.compareTo(a.porMes);
      return v != 0 ? v : a.item.descricao.compareTo(b.item.descricao);
    });

typedef ParcelaEmAberto = ({
  Item item,
  Centavos porMes,
  int faltam,
  Centavos restante,
  Competencia ultima,
});

/// As compras parceladas que ainda têm parcelas depois deste mês, das que
/// terminam antes para as que terminam depois.
List<ParcelaEmAberto> parcelasEmAberto(
  Iterable<Item> itens,
  Centavos Function(Item) peso,
) {
  final r = <ParcelaEmAberto>[
    for (final i in itens)
      if (i.parcela case final p? when !p.ultima && peso(i) != 0)
        (
          item: i,
          porMes: peso(i),
          faltam: p.total - p.atual,
          restante: peso(i) * (p.total - p.atual),
          ultima: i.competencia.somar(p.total - p.atual),
        ),
  ];
  r.sort((a, b) {
    final f = a.faltam.compareTo(b.faltam);
    return f != 0 ? f : a.item.descricao.compareTo(b.item.descricao);
  });
  return r;
}

/// Quanto as parcelas em aberto ainda vão custar, somando todas.
Centavos totalEmAberto(Iterable<ParcelaEmAberto> parcelas) =>
    parcelas.fold(0, (s, p) => s + p.restante);

/// Quanto da fatura toma do limite, de 0 em diante; sem limite, 0.
double usoDoLimite(Centavos fatura, Centavos? limite) =>
    limite == null || limite <= 0 ? 0 : fatura / limite;

/// Quanto do limite ainda está livre; nunca abaixo de 0.
Centavos limiteLivre(Centavos fatura, Centavos limite) =>
    fatura >= limite ? 0 : limite - fatura;

/// Por que a [fase] não cabe na [meta] (null quando cabe), trocando a fase
/// [antes] quando é edição.
String? problemaDaFase(Meta meta, FaseAporte fase, {FaseAporte? antes}) {
  if (fase.meses < 1) return 'A fase precisa de ao menos 1 mês.';
  if (meta.prazo case final p? when fase.fim.compareTo(p) > 0) {
    return 'A fase passa da data da meta.';
  }
  for (final f in meta.fases) {
    if (f == antes) continue;
    if (fase.inicio.compareTo(f.fim) <= 0 &&
        f.inicio.compareTo(fase.fim) <= 0) {
      return 'A fase cruza outra fase.';
    }
  }
  return null;
}
