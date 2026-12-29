import 'calculos.dart';
import 'dinheiro.dart';

/// Mês de referência (a "aba" da planilha).
class Competencia implements Comparable<Competencia> {
  const Competencia(this.ano, this.mes) : assert(mes >= 1 && mes <= 12);

  final int ano;
  final int mes;

  Competencia proxima() =>
      mes == 12 ? Competencia(ano + 1, 1) : Competencia(ano, mes + 1);

  Competencia anterior() =>
      mes == 1 ? Competencia(ano - 1, 12) : Competencia(ano, mes - 1);

  /// Avança [meses] meses (pode ser zero).
  Competencia somar(int meses) {
    final indice = ano * 12 + (mes - 1) + meses;
    return Competencia(indice ~/ 12, indice % 12 + 1);
  }

  /// Chave estável para o banco: `2027-01`.
  String get chave => '$ano-${mes.toString().padLeft(2, '0')}';

  static Competencia daChave(String chave) {
    final p = chave.split('-');
    final mes = int.parse(p[1]);
    if (mes < 1 || mes > 12) throw FormatException('mês inválido', chave);
    return Competencia(int.parse(p[0]), mes);
  }

  @override
  int compareTo(Competencia outra) =>
      (ano * 12 + mes).compareTo(outra.ano * 12 + outra.mes);

  @override
  bool operator ==(Object other) =>
      other is Competencia && other.ano == ano && other.mes == mes;

  @override
  int get hashCode => Object.hash(ano, mes);

  @override
  String toString() => chave;
}

/// Parcela "X de Y" de uma compra parcelada.
class Parcela {
  const Parcela(this.atual, this.total) : assert(atual >= 1 && atual <= total);

  final int atual;
  final int total;

  bool get ultima => atual == total;

  /// A parcela do mês seguinte, ou null se esta é a última.
  Parcela? proxima() => ultima ? null : Parcela(atual + 1, total);

  @override
  bool operator ==(Object other) =>
      other is Parcela && other.atual == atual && other.total == total;

  @override
  int get hashCode => Object.hash(atual, total);

  @override
  String toString() => '$atual/$total';
}

enum TipoMembro { pessoa, casa }

class Membro {
  const Membro({
    required this.id,
    required this.nome,
    required this.cor,
    this.tipo = TipoMembro.pessoa,
  });

  final String id;
  final String nome;

  /// Cor ARGB, como `0xFF2457C5`.
  final int cor;
  final TipoMembro tipo;
}

/// Um lançamento do mês: gasto de um membro ou da Casa.
class Item {
  const Item({
    required this.id,
    required this.competencia,
    required this.membroId,
    required this.descricao,
    required this.categoria,
    required this.valor,
    this.pago = false,
    this.formaPagamento,
    this.cartaoId,
    this.parcela,
    this.recorrente = false,
    this.divisao,
    this.meta,
    this.observacao,
    this.serie,
    this.excluido = false,
    this.linhaPlanoId,
    this.metaId,
    this.aporte = EstadoAporte.pendente,
  });

  final String id;
  final Competencia competencia;

  /// Quem lançou ou a quem o item pertence (um membro ou a Casa).
  final String membroId;
  final String descricao;
  final String categoria;
  final Centavos valor;
  final bool pago;
  final String? formaPagamento;
  final String? cartaoId;
  final Parcela? parcela;

  /// Repete todo mês (aluguel, internet).
  final bool recorrente;

  /// Item dividido: peso de cada membro em pontos-base (5000 = 50%).
  /// Null quando não é dividido.
  final Map<String, int>? divisao;

  /// Limite para este item (ex.: Supermercado, meta 1.500).
  final Centavos? meta;
  final String? observacao;

  /// Liga as cópias mensais do mesmo item (parcelas e recorrentes).
  final String? serie;

  /// "Só esta parcela" some da lista, mas a próxima ainda nasce dela.
  final bool excluido;

  /// A linha de um plano que este item paga.
  final String? linhaPlanoId;

  /// A meta para onde vai este aporte; só soma nela quando confirmado.
  final String? metaId;
  final EstadoAporte aporte;

  String get serieId => serie ?? id;

  bool get dividido => divisao != null && divisao!.isNotEmpty;

  Item copyWith({
    String? id,
    Competencia? competencia,
    String? membroId,
    String? descricao,
    String? categoria,
    Centavos? valor,
    bool? pago,
    String? formaPagamento,
    String? cartaoId,
    bool limparCartao = false,
    Parcela? parcela,
    bool limparParcela = false,
    bool limparDivisao = false,
    String? serie,
    bool? excluido,
    bool? recorrente,
    Map<String, int>? divisao,
    Centavos? meta,
    String? observacao,
    String? linhaPlanoId,
    String? metaId,
    EstadoAporte? aporte,
  }) {
    return Item(
      id: id ?? this.id,
      competencia: competencia ?? this.competencia,
      membroId: membroId ?? this.membroId,
      descricao: descricao ?? this.descricao,
      categoria: categoria ?? this.categoria,
      valor: valor ?? this.valor,
      pago: pago ?? this.pago,
      formaPagamento: formaPagamento ?? this.formaPagamento,
      cartaoId: limparCartao ? null : (cartaoId ?? this.cartaoId),
      parcela: limparParcela ? null : (parcela ?? this.parcela),
      recorrente: recorrente ?? this.recorrente,
      divisao: limparDivisao ? null : (divisao ?? this.divisao),
      meta: meta ?? this.meta,
      observacao: observacao ?? this.observacao,
      serie: serie ?? this.serie,
      excluido: excluido ?? this.excluido,
      linhaPlanoId: linhaPlanoId ?? this.linhaPlanoId,
      metaId: metaId ?? this.metaId,
      aporte: aporte ?? this.aporte,
    );
  }
}

/// Um aporte numa meta espera a confirmação antes de somar.
enum EstadoAporte { pendente, somado, ignorado }

/// Fatia da receita líquida da casa reservada para um destino:
/// Investimento, Casa ou um membro. Valor fixo por mês.
class Cota {
  const Cota({required this.destino, required this.valor});

  /// `investimento`, `casa` ou o id de um membro.
  final String destino;
  final Centavos valor;
}

/// Uma reserva com alvo (aba "Reserva de Investimentos").
class Meta {
  const Meta({
    required this.id,
    required this.nome,
    required this.alvo,
    required this.atual,
    required this.aporte,
    this.membroId,
    this.cor,
    this.icone,
    this.prazo,
    this.degrade = true,
    this.pausada = false,
    this.fases = const [],
  });

  final String id;
  final String nome;
  final Centavos alvo;
  final Centavos atual;

  /// Quanto guardar por mês nesta meta.
  final Centavos aporte;

  /// De quem é a reserva; cada dono tem o próprio aporte mensal.
  final String? membroId;

  /// Cor ARGB; null usa a cor padrão pela posição.
  final int? cor;

  /// Ícone da capa (chave de [iconesDeMeta]); null usa o padrão.
  final String? icone;

  /// Mês escolhido para chegar ao alvo.
  final Competencia? prazo;

  /// Capa em degradê; desligado, cor lisa.
  final bool degrade;

  /// Pausada: sem aporte a confirmar nem previsto no mês.
  final bool pausada;

  /// Meses com aporte fixo próprio; fora delas, o aporte da meta ou, com
  /// data, o que falta dividido pelos meses livres.
  final List<FaseAporte> fases;

  Meta comAtual(Centavos atual) => Meta(
    id: id,
    nome: nome,
    alvo: alvo,
    atual: atual,
    aporte: aporte,
    membroId: membroId,
    cor: cor,
    icone: icone,
    prazo: prazo,
    degrade: degrade,
    pausada: pausada,
    fases: fases,
  );

  Meta comAporte(Centavos aporte) => Meta(
    id: id,
    nome: nome,
    alvo: alvo,
    atual: atual,
    aporte: aporte,
    membroId: membroId,
    cor: cor,
    icone: icone,
    prazo: prazo,
    degrade: degrade,
    pausada: pausada,
    fases: fases,
  );

  Meta comPrazo(Competencia? prazo) => Meta(
    id: id,
    nome: nome,
    alvo: alvo,
    atual: atual,
    aporte: aporte,
    membroId: membroId,
    cor: cor,
    icone: icone,
    prazo: prazo,
    degrade: degrade,
    pausada: pausada,
    fases: fases,
  );

  Meta comPausa(bool pausada) => Meta(
    id: id,
    nome: nome,
    alvo: alvo,
    atual: atual,
    aporte: aporte,
    membroId: membroId,
    cor: cor,
    icone: icone,
    prazo: prazo,
    degrade: degrade,
    pausada: pausada,
    fases: fases,
  );

  Meta comFases(List<FaseAporte> fases) => Meta(
    id: id,
    nome: nome,
    alvo: alvo,
    atual: atual,
    aporte: aporte,
    membroId: membroId,
    cor: cor,
    icone: icone,
    prazo: prazo,
    degrade: degrade,
    pausada: pausada,
    fases: fases,
  );
}

/// [meses] meses de aporte fixo [valor] a partir de [inicio].
class FaseAporte {
  const FaseAporte({
    required this.inicio,
    required this.meses,
    required this.valor,
  });

  final Competencia inicio;
  final int meses;
  final Centavos valor;

  Competencia get fim => inicio.somar(meses - 1);

  bool contem(Competencia mes) =>
      mes.compareTo(inicio) >= 0 && mes.compareTo(fim) <= 0;

  @override
  bool operator ==(Object other) =>
      other is FaseAporte &&
      other.inicio == inicio &&
      other.meses == meses &&
      other.valor == valor;

  @override
  int get hashCode => Object.hash(inicio, meses, valor);
}

class Cartao {
  const Cartao({
    required this.id,
    required this.nome,
    this.banco,
    this.titularId,
    this.limite,
    this.vencimentoDia,
    this.fechamentoDia,
    this.cor,
    this.corDoBanco = true,
    this.degrade = true,
  });

  final String id;
  final String nome;
  final String? banco;
  final String? titularId;
  final Centavos? limite;
  final int? vencimentoDia;

  /// Dia em que a fatura fecha; compras depois dele vão para a próxima.
  final int? fechamentoDia;

  /// Cor ARGB; null usa a cor padrão pela posição.
  final int? cor;

  /// Com banco conhecido, usa as cores dele em vez de [cor].
  final bool corDoBanco;

  /// Cartão em degradê, com reflexo; desligado, cor lisa.
  final bool degrade;

  Cartao semCorDoBanco() => Cartao(
    id: id,
    nome: nome,
    banco: banco,
    titularId: titularId,
    limite: limite,
    vencimentoDia: vencimentoDia,
    fechamentoDia: fechamentoDia,
    cor: cor,
    corDoBanco: false,
    degrade: degrade,
  );
}

/// A fatura de um cartão em um mês, que entra na lista como um item.
class FaturaDoMes {
  const FaturaDoMes({
    required this.cartao,
    required this.donoId,
    required this.itens,
    this.total,
    this.paga = false,
    this.noMes = false,
  });

  final Cartao cartao;

  /// Quem fica com o resto da fatura: o titular do cartão, ou a Casa.
  final String donoId;
  final List<Item> itens;

  /// Total digitado; null quando vale a soma dos itens.
  final int? total;
  final bool paga;

  /// Posta no mês pela tela da fatura; sem isso, aparece só pelos itens.
  final bool noMes;

  int get valor => valorDaFatura(total: total, itens: itens);

  /// A parte do total digitado que nenhum item explica; fica com o titular.
  int get resto {
    if (total == null) return 0;
    final r = total! - itens.fold<int>(0, (s, i) => s + i.valor);
    return r > 0 ? r : 0;
  }
}

/// A fatura vista na aba de um membro: só os itens dele, e o resto se ele
/// for o titular.
class FaturaNaAba {
  const FaturaNaAba({
    required this.fatura,
    required this.itens,
    required this.valor,
  });

  final FaturaDoMes fatura;
  final List<Item> itens;
  final int valor;

  Cartao get cartao => fatura.cartao;
  bool get paga => fatura.paga;
}

/// Receita da casa em um mês.
class Receita {
  const Receita({this.receita = 0, this.extras = 0, this.impostos = 0});

  final Centavos receita;
  final Centavos extras;
  final Centavos impostos;
}

/// Id do membro Casa e do destino Investimento das cotas.
const idCasa = 'casa';
const idInvestimento = 'investimento';
