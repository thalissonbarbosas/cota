import 'calculos.dart';
import 'dinheiro.dart';
import 'modelos.dart';

/// Um planejamento grande (terreno, apartamento): só junta itens e metas
/// para mostrar o caminho; não muda as contas do mês.
class Plano {
  const Plano({
    required this.id,
    required this.nome,
    this.icone,
    this.cor,
    this.degrade = true,
  });

  final String id;
  final String nome;

  /// Chave de `iconesDeMeta`; null usa o padrão.
  final String? icone;
  final int? cor;

  /// Cartão do plano em degradê; desligado, cor lisa.
  final bool degrade;
}

enum TipoLinha {
  /// Um valor todo mês por um número de meses (ou sem fim).
  mensal,

  /// Valores em meses marcados (cartório, taxas).
  datas,

  /// Juntar para uma meta até o prazo dela.
  juntar,
}

/// Uma parte do plano. Cada mês previsto vira um item normal do mês.
class LinhaPlano {
  const LinhaPlano({
    required this.id,
    required this.planoId,
    required this.tipo,
    required this.nome,
    required this.membroId,
    required this.categoria,
    this.valor = 0,
    this.inicio,
    this.meses,
    this.datas = const [],
    this.metaId,
    this.cartaoId,
    this.pagasAntes = 0,
  });

  final String id;
  final String planoId;
  final TipoLinha tipo;
  final String nome;
  final String membroId;
  final String categoria;

  /// O valor de cada mês em [TipoLinha.mensal] e [TipoLinha.juntar]
  /// (zero em juntar: só a meta, sem lançar nada).
  final Centavos valor;
  final Competencia? inicio;

  /// Quantos meses; null é sem fim (em juntar, vai até o prazo da meta).
  final int? meses;

  /// Os pagamentos de [TipoLinha.datas], em ordem.
  final List<(Competencia, Centavos)> datas;
  final String? metaId;
  final String? cartaoId;

  /// Parcelas de uma linha mensal pagas antes de usar o app.
  final int pagasAntes;

  /// A mesma linha com outro [valor] por mês.
  LinhaPlano comValor(Centavos novo) => LinhaPlano(
    id: id,
    planoId: planoId,
    tipo: tipo,
    nome: nome,
    membroId: membroId,
    categoria: categoria,
    valor: novo,
    inicio: inicio,
    meses: meses,
    datas: datas,
    metaId: metaId,
    cartaoId: cartaoId,
    pagasAntes: pagasAntes,
  );

  /// O último mês de uma linha mensal com fim.
  Competencia? get fim =>
      inicio == null || meses == null ? null : inicio!.somar(meses! - 1);
}

/// A meta de uma linha de juntar e o mês de onde a conta dela começa.
typedef MetaDaLinha = ({Meta meta, Competencia desde});

/// Quanto a linha pede em [mes]; null quando não pede nada. A linha de
/// juntar com meta segue o aporte da [meta] no mês (fases e data); sem
/// meta, é um juntar avulso com o valor da linha.
Centavos? previstoNoMes(LinhaPlano l, Competencia mes, {MetaDaLinha? meta}) {
  switch (l.tipo) {
    case TipoLinha.mensal:
      final inicio = l.inicio;
      if (inicio == null || mes.compareTo(inicio) < 0) return null;
      if (l.fim != null && mes.compareTo(l.fim!) > 0) return null;
      return l.valor;
    case TipoLinha.datas:
      final doMes = [
        for (final (m, v) in l.datas)
          if (m == mes) v,
      ];
      return doMes.isEmpty ? null : doMes.fold<int>(0, (a, b) => a + b);
    case TipoLinha.juntar:
      final inicio = l.inicio;
      if (inicio == null || mes.compareTo(inicio) < 0) return null;
      if (l.metaId == null) return l.valor > 0 ? l.valor : null;
      if (meta == null) return null;
      final prazo = meta.meta.prazo;
      if (prazo != null && mes.compareTo(prazo) > 0) return null;
      final v = aporteDoMes(meta.meta, mes, desde: meta.desde);
      return v > 0 ? v : null;
  }
}

/// O item que a linha lança em [mes], ou null se não pede nada.
Item? itemDaLinha(
  LinhaPlano l,
  Plano plano,
  Competencia mes,
  String id, {
  MetaDaLinha? meta,
}) {
  final valor = previstoNoMes(l, mes, meta: meta);
  if (valor == null) return null;
  return Item(
    id: id,
    competencia: mes,
    membroId: l.membroId,
    descricao: '${plano.nome} · ${l.nome}',
    categoria: l.categoria,
    valor: valor,
    cartaoId: l.cartaoId,
    linhaPlanoId: l.id,
    metaId: l.tipo == TipoLinha.juntar ? l.metaId : null,
  );
}

/// A linha que um item já lançado vira. [serie] são os itens da série
/// dele, de todos os meses. Aporte numa meta vira juntar; parcelado, mensal
/// com o total de parcelas; recorrente, mensal sem fim; avulso, uma data.
LinhaPlano linhaDoItem(
  Item i,
  Iterable<Item> serie, {
  required String id,
  required String planoId,
}) {
  final primeiro = serie.fold(
    i,
    (a, s) => s.competencia.compareTo(a.competencia) < 0 ? s : a,
  );
  LinhaPlano linha(
    TipoLinha tipo, {
    Centavos valor = 0,
    Competencia? inicio,
    int? meses,
    List<(Competencia, Centavos)> datas = const [],
    int pagasAntes = 0,
  }) => LinhaPlano(
    id: id,
    planoId: planoId,
    tipo: tipo,
    nome: i.descricao,
    membroId: i.membroId,
    categoria: tipo == TipoLinha.juntar ? categoriaInvestimento : i.categoria,
    valor: valor,
    inicio: inicio,
    meses: meses,
    datas: datas,
    metaId: tipo == TipoLinha.juntar ? i.metaId : null,
    cartaoId: tipo == TipoLinha.juntar ? null : i.cartaoId,
    pagasAntes: pagasAntes,
  );
  if (i.metaId != null) {
    return linha(
      TipoLinha.juntar,
      valor: i.valor,
      inicio: primeiro.competencia,
    );
  }
  if (i.parcela case final p?) {
    return linha(
      TipoLinha.mensal,
      valor: i.valor,
      inicio: i.competencia.somar(1 - p.atual),
      meses: p.total,
      pagasAntes: (primeiro.parcela?.atual ?? 1) - 1,
    );
  }
  if (i.recorrente) {
    return linha(
      TipoLinha.mensal,
      valor: i.valor,
      inicio: primeiro.competencia,
    );
  }
  return linha(TipoLinha.datas, datas: [(i.competencia, i.valor)]);
}

/// O item ligado depois de mudar a linha de [antes] para [linha] (e o
/// plano de [planoAntes] para [plano]): só muda o que mudou na linha. O
/// nome padrão "Plano · Linha" acompanha; outro nome só muda se a linha
/// foi renomeada. Se a linha deixou de pedir algo no mês do item (data ou
/// prazo mudou), o item sai do mês.
Item ajustarAoPlano(
  Item i, {
  required LinhaPlano antes,
  required LinhaPlano linha,
  required String planoAntes,
  required String plano,
  MetaDaLinha? meta,
  MetaDaLinha? metaAntes,
}) {
  if (i.excluido) return voltaAoPlano(i, linha, meta: meta) ?? i;
  final valor = previstoNoMes(linha, i.competencia, meta: meta);
  final valorAntes = previstoNoMes(
    antes,
    i.competencia,
    meta: metaAntes ?? meta,
  );
  final valorMudou = valor != null && valor != valorAntes;
  if (valor == null && valorAntes != null) {
    return i.copyWith(excluido: true);
  }
  final cartaoMudou = antes.cartaoId != linha.cartaoId;
  final membroMudou = antes.membroId != linha.membroId;
  return i.copyWith(
    descricao: i.descricao == '$planoAntes · ${antes.nome}'
        ? '$plano · ${linha.nome}'
        : (antes.nome != linha.nome ? linha.nome : null),
    valor: valorMudou ? valor : null,
    membroId: membroMudou ? linha.membroId : null,
    limparDivisao: membroMudou,
    categoria: antes.categoria != linha.categoria ? linha.categoria : null,
    cartaoId: cartaoMudou ? linha.cartaoId : null,
    limparCartao: cartaoMudou && linha.cartaoId == null,
    metaId: linha.tipo == TipoLinha.juntar ? linha.metaId : null,
  );
}

/// O item de juntar que o app tirou do mês (a meta não pedia nada nele)
/// volta pendente, com o valor de agora, quando a meta volta a pedir; null
/// quando não volta. Só o app exclui item de juntar: apagar remove a linha
/// do banco.
Item? voltaAoPlano(Item i, LinhaPlano l, {MetaDaLinha? meta}) {
  if (!i.excluido || i.pago || l.tipo != TipoLinha.juntar || l.metaId == null) {
    return null;
  }
  final valor = previstoNoMes(l, i.competencia, meta: meta);
  if (valor == null) return null;
  return i.copyWith(
    excluido: false,
    valor: valor,
    aporte: EstadoAporte.pendente,
  );
}

/// A cópia de um item ligado no mês novo segue a linha: some se a linha
/// não pede nada no mês, e leva o valor, o membro, a categoria e o cartão
/// dela.
Item? copiaNaLinha(Item copia, LinhaPlano l, {MetaDaLinha? meta}) {
  final valor = previstoNoMes(l, copia.competencia, meta: meta);
  if (valor == null) return null;
  return copia.copyWith(
    valor: valor,
    membroId: l.membroId,
    limparDivisao: l.membroId != copia.membroId,
    categoria: l.categoria,
    cartaoId: l.cartaoId,
    limparCartao: l.cartaoId == null,
  );
}

/// Como vai uma linha, contando os itens ligados a ela.
typedef Andamento = ({
  int pagas,
  int? total,
  Centavos pago,
  Centavos? falta,
  Competencia? proxima,
});

/// [itens] são todos os itens já lançados com a linha (qualquer mês).
Andamento andamentoDaLinha(
  LinhaPlano l,
  Iterable<Item> itens,
  Competencia hoje,
) {
  final daLinha = [
    for (final i in itens)
      if (i.linhaPlanoId == l.id && !i.excluido) i,
  ];
  final pagos = [
    for (final i in daLinha)
      if (i.pago) i,
  ];
  final pago = pagos.fold<int>(0, (a, i) => a + i.valor);
  final mesesPagos = {for (final i in pagos) i.competencia};
  switch (l.tipo) {
    case TipoLinha.mensal:
      final total = l.meses;
      final pagas = l.pagasAntes + mesesPagos.length;
      final proxima = _proximoMesSemPagar(l, mesesPagos, hoje);
      return (
        pagas: pagas,
        total: total,
        pago: pago + l.pagasAntes * l.valor,
        falta: total == null ? null : (total - pagas).clamp(0, total) * l.valor,
        proxima: proxima,
      );
    case TipoLinha.datas:
      final abertas = [
        for (final (m, v) in l.datas)
          if (!mesesPagos.contains(m)) (m, v),
      ];
      final futuras = [
        for (final (m, _) in abertas)
          if (m.compareTo(hoje) >= 0) m,
      ];
      return (
        pagas: l.datas.length - abertas.length,
        total: l.datas.length,
        pago: pago,
        falta: abertas.fold<int>(0, (a, d) => a + d.$2),
        proxima: futuras.isEmpty ? null : futuras.first,
      );
    case TipoLinha.juntar:
      return (pagas: 0, total: null, pago: pago, falta: null, proxima: null);
  }
}

/// O item da linha no mês (fora os excluídos), se houver.
Item? itemDaLinhaNoMes(String linhaId, Iterable<Item> itens, Competencia mes) =>
    itens
        .where(
          (i) =>
              i.linhaPlanoId == linhaId && i.competencia == mes && !i.excluido,
        )
        .firstOrNull;

enum SituacaoNoMes { semPedido, naoLancado, aPagar, pago }

/// Como está a linha em [mes]: nada pedido, não lançada, a pagar ou paga.
SituacaoNoMes situacaoNoMes(
  LinhaPlano l,
  Iterable<Item> itens,
  Competencia mes, {
  MetaDaLinha? meta,
}) {
  if (previstoNoMes(l, mes, meta: meta) == null) {
    return SituacaoNoMes.semPedido;
  }
  final i = itemDaLinhaNoMes(l.id, itens, mes);
  if (i == null) return SituacaoNoMes.naoLancado;
  return i.pago ? SituacaoNoMes.pago : SituacaoNoMes.aPagar;
}

/// Até onde procurar a próxima parcela em aberto (50 anos).
const _limiteDeMeses = 600;

Competencia? _proximoMesSemPagar(
  LinhaPlano l,
  Set<Competencia> pagos,
  Competencia hoje,
) {
  final inicio = l.inicio;
  if (inicio == null) return null;
  var m = inicio.compareTo(hoje) > 0 ? inicio : hoje;
  for (var k = 0; k < _limiteDeMeses; k++, m = m.proxima()) {
    if (l.fim != null && m.compareTo(l.fim!) > 0) return null;
    if (!pagos.contains(m)) return m;
  }
  return null;
}

/// Quanto o plano pede em cada mês a partir de [de], por linha.
List<Map<String, Centavos>> previstoPorMes(
  Iterable<LinhaPlano> linhas,
  Competencia de,
  int meses, {
  required MetaDaLinha? Function(LinhaPlano) meta,
}) => [
  for (var k = 0; k < meses; k++)
    {
      for (final l in linhas)
        if (previstoNoMes(l, de.somar(k), meta: meta(l)) case final v?) l.id: v,
    },
];

/// Os aportes ainda sem resposta da meta, até o mês de [hoje].
List<Item> aportesAConfirmar(
  String metaId,
  Iterable<Item> itens,
  Competencia hoje,
) => [
  for (final i in itens)
    if (i.metaId == metaId &&
        !i.excluido &&
        i.aporte == EstadoAporte.pendente &&
        i.competencia.compareTo(hoje) <= 0)
      i,
];

/// O plano todo: o que pede neste mês, o que já foi pago, o guardado nas
/// metas e o que falta (null quando alguma linha mensal não tem fim).
typedef ResumoPlano = ({
  Centavos esteMes,
  Centavos pago,
  Centavos guardado,
  Centavos? falta,
});

ResumoPlano resumoDoPlano(
  Iterable<LinhaPlano> linhas,
  Iterable<Item> itens,
  Competencia hoje, {
  required Meta? Function(String? id) meta,
}) {
  var esteMes = 0, pago = 0, guardado = 0;
  int? falta = 0;
  for (final l in linhas) {
    final m = meta(l.metaId);
    esteMes +=
        previstoNoMes(
          l,
          hoje,
          meta: m == null ? null : (meta: m, desde: hoje),
        ) ??
        0;
    if (l.tipo == TipoLinha.juntar) {
      if (m == null) continue;
      guardado += m.atual;
      if (falta != null) falta += (m.alvo - m.atual).clamp(0, m.alvo);
      continue;
    }
    final a = andamentoDaLinha(l, itens, hoje);
    pago += a.pago;
    falta = falta == null || a.falta == null ? null : falta + a.falta!;
  }
  return (esteMes: esteMes, pago: pago, guardado: guardado, falta: falta);
}

/// Um marco do plano: um pagamento em data, o fim de uma linha mensal ou
/// o prazo de uma meta.
typedef EventoPlano = ({Competencia mes, String nome, Centavos? valor});

/// Os próximos marcos a partir de [hoje], em ordem.
List<EventoPlano> proximosEventos(
  Iterable<LinhaPlano> linhas,
  Iterable<Item> itens,
  Competencia hoje, {
  required Meta? Function(String? id) meta,
}) {
  final pagos = {
    for (final i in itens)
      if (i.pago && !i.excluido && i.linhaPlanoId != null)
        (i.linhaPlanoId, i.competencia),
  };
  final eventos = <EventoPlano>[
    for (final l in linhas)
      ...switch (l.tipo) {
        TipoLinha.datas => [
          for (final (m, v) in l.datas)
            if (m.compareTo(hoje) >= 0 && !pagos.contains((l.id, m)))
              (mes: m, nome: l.nome, valor: v),
        ],
        TipoLinha.mensal => [
          if (l.fim case final fim? when fim.compareTo(hoje) >= 0)
            (mes: fim, nome: 'Última de ${l.nome}', valor: l.valor),
        ],
        TipoLinha.juntar => [
          if (meta(l.metaId) case final m?
              when m.prazo != null && m.prazo!.compareTo(hoje) >= 0)
            (mes: m.prazo!, nome: l.nome, valor: m.alvo),
        ],
      },
  ];
  return eventos..sort((a, b) => a.mes.compareTo(b.mes));
}
