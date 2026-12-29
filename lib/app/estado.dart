import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart' show appFlavor;
import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import '../data/backup.dart';
import '../data/cadastros_repositorio.dart';
import '../data/conversao_importacao.dart';
import '../data/importador.dart';
import '../data/itens_repositorio.dart';
import '../data/planos_repositorio.dart';
import '../domain/atualizacao.dart';
import '../domain/backup_diario.dart';
import '../domain/calculos.dart';
import '../domain/dinheiro.dart';
import '../domain/modelos.dart';
import '../domain/planos.dart';
import '../data/exportar_csv.dart';
import 'arquivos.dart';
import 'atualizador.dart';
import 'cartoes/bancos.dart';
import 'pasta_de_backup.dart';
import 'tema.dart';
import 'formato.dart';
import 'mais/form_membro.dart';
import 'seguranca/cadeado.dart';

const primeiroMes = Competencia(2027, 1);

/// Tudo que as telas mostram, carregado do banco a cada mudança.
class AppEstado extends ChangeNotifier {
  AppEstado(
    this.db, {
    DateTime Function()? agora,
    Cadeado? cadeado,
    this.arquivos = const ArquivosDoAparelho(),
    this.atualizador = const AtualizadorDoAparelho(),
    this.pasta = const PastaDoAparelho(),
    bool? comAtualizador,
  }) : comAtualizador = comAtualizador ?? appFlavor != 'play',
       cadeado =
           cadeado ??
           Cadeado(
             cofre: const CofreDoAparelho(),
             biometria: BiometriaDoAparelho(),
           ),
       agora = agora ?? DateTime.now,
       itensRepo = ItensRepositorio(db),
       planosRepo = PlanosRepositorio(db),
       cadastros = CadastrosRepositorio(db);

  final Database db;
  final DateTime Function() agora;
  final ItensRepositorio itensRepo;
  final PlanosRepositorio planosRepo;
  final CadastrosRepositorio cadastros;
  final Cadeado cadeado;
  final Arquivos arquivos;
  final Atualizador atualizador;
  final bool comAtualizador;
  final PastaDeBackup pasta;

  late Competencia mes;
  List<Membro> membros = [];
  List<String> categorias = [];
  List<Cartao> cartoes = [];
  List<Item> itens = [];
  List<Cota> cotas = [];
  List<Meta> metas = [];
  List<FaturaDoMes> faturas = [];
  List<Plano> planos = [];
  List<LinhaPlano> linhasPlano = [];

  /// Itens de todos os meses ligados a alguma linha de plano.
  List<Item> itensDosPlanos = [];

  /// Aportes em metas que ainda esperam a confirmação.
  List<Item> aportesPendentes = [];

  /// Gastos dos últimos 6 meses por membro, do mais antigo ao mês aberto.
  Map<String, List<Centavos>> historico = {};

  /// Respostas aos aportes das metas no mês de hoje (somado ou pulado).
  /// Respostas aos aportes das metas fora de plano, do mês de hoje até o
  /// começo da folha e no mês aberto.
  Map<Competencia, Map<String, ({bool somado, Centavos valor})>> _respostas =
      {};
  Map<String, ({bool somado, Centavos valor})> get respostasDoMes =>
      _respostas[mesDeHoje] ?? const {};

  /// Metas com o aporte do mês de hoje já confirmado ou pulado.
  Set<String> get aportesRespondidos => respostasDoMes.keys.toSet();
  Receita receita = const Receita();
  Competencia primeiro = primeiroMes;
  bool mesCriado = false;
  bool mesAnteriorCriado = false;
  bool temMeses = false;
  bool familiar = true;
  bool pronto = false;
  ThemeMode tema = ThemeMode.light;

  /// Procura versão nova ao abrir o app; desligável em Mais.
  bool procurarAtualizacoes = true;

  /// A versão nova que o aviso mostra; null sem aviso.
  Manifesto? versaoNova;
  String? _abaId;

  /// Backup automático ligado: a pasta, o último feito e o erro da última
  /// tentativa. Fica no cofre do aparelho, fora do banco, para restaurar um
  /// backup não mudar onde os próximos são gravados.
  ({String pasta, DateTime? ultimo, String? erro})? backupDiario;

  Future<void> iniciar() async {
    mes = mesInicial;
    await cadeado.iniciar();
    await _lerBackupDiario();
    await recarregar();
    if (comAtualizador) {
      unawaited(
        procurarAtualizacao().then<void>(
          (_) {},
          onError: (Object erro) =>
              debugPrint('Atualização: ${erro.runtimeType}'),
        ),
      );
    }
  }

  Future<void> recarregar() async {
    familiar = await cadastros.config('modo') != 'pessoal';
    pronto = await cadastros.config('pronto') == '1';
    if (pronto && await cadastros.config('aporte-unico') != '1') {
      await _unificarAportes();
    }
    if (pronto) await _voltarAportes();
    tema =
        ThemeMode.values.asNameMap()[await cadastros.config('tema')] ??
        ThemeMode.light;
    degradeGeral = await cadastros.config('degrade') != '0';
    ocultarValores = await cadastros.config('ocultar') == '1';
    procurarAtualizacoes = await cadastros.config('atualizar') != '0';
    membros = await cadastros.membros();
    categorias = await cadastros.categorias();
    _coresCategorias = await cadastros.coresDasCategorias();
    tetos = await cadastros.tetosDasCategorias();
    cartoes = await cadastros.cartoes();
    itens = await itensRepo.doMes(mes);
    cotas = await cadastros.cotas(mes);
    receita = await cadastros.receita(mes);
    faturas = await _faturasDo(mes, itens);
    historico = {};
    for (var k = 5; k >= 0; k--) {
      final m = mes.somar(-k);
      final doMes = k == 0 ? itens : await itensRepo.doMes(m);
      final fat = k == 0 ? faturas : await _faturasDo(m, doMes);
      for (final membro in membros) {
        historico
            .putIfAbsent(membro.id, () => [])
            .add(
              totaisDoMes(
                membroId: membro.id,
                itens: doMes,
                receita: 0,
                faturas: fat,
              ).gastos,
            );
      }
    }
    metas = await cadastros.metas();
    planos = await planosRepo.planos();
    linhasPlano = await planosRepo.linhas();
    itensDosPlanos = await itensRepo.dasLinhas(linhasPlano.map((l) => l.id));
    aportesPendentes = await itensRepo.aportesPendentes();
    _respostas = {
      for (final c in {mesDeHoje, mesInicial, mes})
        c: await cadastros.respostasDosAportes(c),
    };
    mesCriado = await cadastros.mesExiste(mes);
    mesAnteriorCriado = await cadastros.mesExiste(mes.anterior());
    primeiro = await cadastros.primeiroMes() ?? mes;
    temMeses = await cadastros.temMesAntesDe(mes);
    final ultimo = await cadastros.config('mes-da-conta');
    if (pronto && ultimo != mesDeHoje.chave) {
      await cadastros.gravarConfig('mes-da-conta', mesDeHoje.chave);
      if (ultimo != null) return _virouOMes(Competencia.daChave(ultimo));
    }
    notifyListeners();
  }

  /// O mês virou desde [antes]: a conta das metas de plano começa no mês
  /// novo, e os itens ainda não pagos seguem o valor de agora.
  Future<void> _virouOMes(Competencia antes) async {
    await db.transaction((t) async {
      for (final m in metas) {
        if (deUmPlano(m)) await _seguirMeta(t, (meta: m, desde: antes), m);
      }
    });
    await recarregar();
  }

  /// O mês de hoje no calendário. O aporte a confirmar das metas é o dele,
  /// mesmo antes do começo da folha ([mesInicial]).
  Competencia get mesDeHoje {
    final n = agora();
    return Competencia(n.year, n.month);
  }

  /// O mês de hoje, nunca antes do começo do app.
  Competencia get mesInicial =>
      mesDeHoje.compareTo(primeiroMes) < 0 ? primeiroMes : mesDeHoje;

  List<Membro> get abas => familiar ? membros : pessoas.take(1).toList();

  Membro get aba => abas.firstWhere(
    (m) => m.id == _abaId,
    orElse: () => abas.firstWhere(
      (m) => m.tipo == TipoMembro.pessoa,
      orElse: () => abas.first,
    ),
  );

  void abrirAba(String id) {
    _abaId = id;
    notifyListeners();
  }

  Future<void> irPara(Competencia c) async {
    mes = c;
    await recarregar();
  }

  Centavos get liquida => receitaLiquida(
    receita: receita.receita,
    extras: receita.extras,
    impostos: receita.impostos,
  );

  Centavos cotaDe(String destino) =>
      cotas.where((c) => c.destino == destino).fold(0, (s, c) => s + c.valor);

  /// Itens que aparecem na aba de [membroId].
  List<Item> itensDa(Membro m) => [
    for (final i in itens)
      if (m.tipo == TipoMembro.casa
          ? i.dividido || i.membroId == m.id
          : parteDoMembro(i, m.id) != 0 || (!i.dividido && i.membroId == m.id))
        i,
  ];

  /// Os cartões na aba de [m]: só os itens que ele lançou, mais o resto da
  /// fatura quando ele é o titular.
  List<FaturaNaAba> faturasDa(Membro m) {
    final daAba = itensDa(m);
    return [
      for (final f in faturas)
        if ([
              for (final i in daAba)
                if (i.cartaoId == f.cartao.id) i,
            ]
            case final meus
            when meus.isNotEmpty ||
                (f.donoId == m.id && (f.noMes || f.resto > 0)))
          FaturaNaAba(
            fatura: f,
            itens: meus,
            valor:
                meus.fold<int>(0, (s, i) => s + valorPara(i, m)) +
                (f.donoId == m.id ? f.resto : 0),
          ),
    ];
  }

  /// Quanto [item] pesa para [m]; na Casa, o valor inteiro.
  Centavos valorPara(Item item, Membro m) =>
      m.tipo == TipoMembro.casa ? item.valor : parteDoMembro(item, m.id);

  /// Quanto [item] pesa na aba aberta; na Casa, o valor inteiro.
  Centavos valorNaAba(Item item) => valorPara(item, aba);

  Centavos somaNaAba(List<Item> itens) =>
      itens.fold(0, (s, i) => s + valorNaAba(i));

  TotaisMembro totais(Membro m) => totaisDoMes(
    membroId: m.id,
    itens: [
      ...itens,
      for (final i in aportesPrevistos(m))
        if (eAporteDoMes(i)) i,
    ],
    receita: familiar ? cotaDe(m.id) : liquida,
    faturas: faturas,
    investimentoFixo: familiar ? 0 : cotaDe(idInvestimento),
  );

  Membro? membro(String id) => membros.where((m) => m.id == id).firstOrNull;

  Map<String, int> _coresCategorias = {};

  /// Teto mensal por categoria, em centavos, valendo para cada aba.
  Map<String, Centavos> tetos = {};

  Future<void> mudarTetoDaCategoria(String nome, Centavos? teto) async {
    await cadastros.mudarTetoDaCategoria(nome, teto);
    await recarregar();
  }

  /// Quanto as parcelas e os mensais já tomam dos próximos 6 meses na aba
  /// de [m]; sem [m], os de todos pelo valor inteiro.
  List<Centavos> comprometidoDa(Membro? m) => m == null
      ? comprometidoPorMes(itens, (i) => i.valor, fim: _fimDaLinha)
      : comprometidoPorMes(
          itensDa(m),
          (i) => valorPara(i, m),
          fim: _fimDaLinha,
        );

  Competencia? _fimDaLinha(Item i) => linhaPlano(i.linhaPlanoId)?.fim;

  List<({Item item, Centavos porMes})> mensaisDa(Membro? m) => m == null
      ? mensaisEmAberto(itens, (i) => i.valor)
      : mensaisEmAberto(itensDa(m), (i) => valorPara(i, m));

  List<ParcelaEmAberto> parcelasEmAbertoDa(Membro? m) => m == null
      ? parcelasEmAberto(itens, (i) => i.valor)
      : parcelasEmAberto(itensDa(m), (i) => valorPara(i, m));

  int _padrao(int i) => coresDeMembro[i % coresDeMembro.length];

  /// Cor padrão estável: não muda quando outros entram na lista.
  int _padraoDe(String chave) =>
      _padrao(chave.codeUnits.fold(7, (s, c) => (s * 31 + c) & 0x7fffffff));

  /// A cor escolhida, ou uma padrão pela posição na lista.
  Color corDaCategoria(String nome) {
    return Color(_coresCategorias[nome] ?? _padraoDe(nome));
  }

  /// A cor do banco reconhecido; senão a escolhida.
  Color corDoCartao(Cartao c) =>
      (c.corDoBanco ? estiloDoBanco(c.banco)?.fundo[1] : null) ??
      Color(c.cor ?? _padraoDe(c.id));

  Color corDoPlano(Plano p) => Color(p.cor ?? _padraoDe(p.id));

  Color corDaMeta(Meta m) => Color(m.cor ?? _padraoDe(m.id));

  Future<void> mudarCorDaCategoria(String nome, int cor) async {
    await cadastros.mudarCorDaCategoria(nome, cor);
    await recarregar();
  }

  Cartao? cartao(String? id) => cartoes.where((c) => c.id == id).firstOrNull;

  Future<void> alternarPago(Item item) async {
    if (item.cartaoId != null && faturaDe(item.cartaoId) != null) return;
    await itensRepo.salvar(item.copyWith(pago: !item.pago));
    await recarregar();
  }

  List<Membro> get pessoas => [
    for (final m in membros)
      if (m.tipo == TipoMembro.pessoa) m,
  ];

  Future<void> salvarItem(Item item) async {
    final fatura = item.competencia == mes ? faturaDe(item.cartaoId) : null;
    if (fatura != null && fatura.noMes) item = item.copyWith(pago: fatura.paga);
    await itensRepo.salvar(item);
    await recarregar();
  }

  /// Exclui e devolve o que precisa voltar no "Desfazer".
  Future<List<Item>> excluirItem(Item item, {bool eProximas = false}) async {
    final List<Item> antes;
    if (item.parcela == null) {
      antes = [item];
      await itensRepo.excluirTodos(antes);
    } else if (eProximas) {
      antes = await itensRepo.serieAPartirDe(item);
      await itensRepo.excluirTodos(antes);
    } else {
      antes = [item];
      await itensRepo.salvar(item.copyWith(excluido: true));
    }
    await recarregar();
    return antes;
  }

  Future<void> restaurarItens(List<Item> voltam) async {
    await itensRepo.salvarTodos(voltam);
    await recarregar();
  }

  Future<void> moverPara(Item item, String membroId) =>
      salvarItem(item.copyWith(membroId: membroId, limparDivisao: true));

  /// O item de uma série deixa a origem escondida no mês, para a série
  /// continuar dali, e a cópia movida vira avulsa.
  Future<void> moverParaProximoMes(Item item) async {
    final destino = item.competencia.proxima();
    if (!item.recorrente && item.parcela == null) {
      await itensRepo.salvar(item.copyWith(competencia: destino));
    } else {
      final parcela = item.parcela;
      final copia = _copia(
        item,
        competencia: destino,
        avulsa: true,
        descricao: parcela == null
            ? item.descricao
            : '${item.descricao} ($parcela)',
      );
      await itensRepo.salvarTodos([item.copyWith(excluido: true), copia]);
    }
    await recarregar();
  }

  Item _copia(
    Item i, {
    Competencia? competencia,
    String? descricao,
    bool avulsa = false,
  }) => Item(
    id: novoId(),
    competencia: competencia ?? i.competencia,
    membroId: i.membroId,
    descricao: descricao ?? i.descricao,
    categoria: i.categoria,
    valor: i.valor,
    pago: avulsa && i.pago,
    formaPagamento: i.formaPagamento,
    cartaoId: i.cartaoId,
    parcela: avulsa ? null : i.parcela,
    recorrente: !avulsa && i.recorrente,
    divisao: i.divisao,
    meta: i.meta,
    observacao: i.observacao,
  );

  Future<void> duplicar(Item item) => salvarItem(_copia(item));

  /// Itens anteriores com a descrição parecida, um por descrição.
  Future<List<Item>> sugestoes(String texto) async {
    final busca = texto.trim().toLowerCase();
    if (busca.length < 2) return [];
    final vistos = <String>{};
    return [
      for (final i in await itensRepo.todos())
        if (i.descricao.toLowerCase().contains(busca) &&
            vistos.add(i.descricao.toLowerCase()))
          i,
    ].take(4).toList();
  }

  /// Cria o mês na tela a partir do anterior.
  Future<void> criarMes() async {
    if (_criandoMes) return;
    _criandoMes = true;
    final alvo = mes;
    try {
      final origem = await itensRepo.doMes(alvo.anterior(), comExcluidos: true);
      final existentes = {
        for (final i in await itensRepo.doMes(alvo, comExcluidos: true))
          i.serieId,
      };
      final linhas = {for (final l in await planosRepo.linhas()) l.id: l};
      final novos =
          [
            for (final i in gerarProximoMes(origem, (_) => novoId()))
              if (linhas[i.linhaPlanoId] case final l?)
                ?copiaNaLinha(i, l, meta: metaDaLinha(l))
              else
                i,
          ]..sort(
            (a, b) => (b.parcela?.atual ?? 0).compareTo(a.parcela?.atual ?? 0),
          );
      novos.retainWhere((i) => existentes.add(i.serieId));
      await itensRepo.salvarTodos(novos);
      await _lancarPlanos(db, alvo);
      if (!await cadastros.mesExiste(alvo)) await _copiarReceitaECotas(alvo);
      await cadastros.criarMes(alvo);
    } finally {
      _criandoMes = false;
    }
    await recarregar();
  }

  /// Receita e impostos repetem; extras não. Cotas só se marcadas.
  Future<void> _copiarReceitaECotas(Competencia alvo) async {
    final anterior = alvo.anterior();
    final r = await cadastros.receita(anterior);
    final atual = await cadastros.receita(alvo);
    if (atual.receita == 0 && atual.extras == 0 && atual.impostos == 0) {
      await cadastros.salvarReceita(
        alvo,
        Receita(receita: r.receita, impostos: r.impostos),
      );
    }
    if (await repetirCotas(anterior) && (await cadastros.cotas(alvo)).isEmpty) {
      await cadastros.salvarCotas(alvo, await cadastros.cotas(anterior));
    }
  }

  Future<bool> repetirCotas(Competencia c) async =>
      await cadastros.config('repetirCotas:${c.chave}') != '0';

  /// Com [repetir], muda também os meses seguintes, até o primeiro que foi
  /// ajustado à mão.
  Future<void> salvarReceitaECotas(
    Receita r,
    List<Cota> novas, {
    required bool repetir,
  }) async {
    await cadastros.salvarReceita(mes, r);
    await _mesclarCotas(mes, novas);
    await cadastros.gravarConfig('cotasManual:${mes.chave}', '1');
    await cadastros.gravarConfig(
      'repetirCotas:${mes.chave}',
      repetir ? '1' : '0',
    );
    if (repetir) {
      for (final c in await cadastros.mesesDepoisDe(mes)) {
        if (await cadastros.config('cotasManual:${c.chave}') == '1') break;
        await _mesclarCotas(c, novas);
      }
    }
    await recarregar();
  }

  /// Cotas de abas escondidas no modo pessoal continuam guardadas.
  Future<void> _mesclarCotas(Competencia c, List<Cota> novas) async {
    final destinos = {for (final n in novas) n.destino};
    final outras = (await cadastros.cotas(
      c,
    )).where((x) => !destinos.contains(x.destino));
    await cadastros.salvarCotas(c, [...outras, ...novas]);
  }

  bool _criandoMes = false;

  Future<List<FaturaDoMes>> _faturasDo(Competencia m, List<Item> doMes) async {
    final lista = <FaturaDoMes>[];
    for (final c in cartoes) {
      final f = await cadastros.fatura(m, c.id);
      final doCartao = [
        for (final i in doMes)
          if (i.cartaoId == c.id) i,
      ];
      if (f == null && doCartao.isEmpty) continue;
      lista.add(
        FaturaDoMes(
          cartao: c,
          donoId: donoDoCartao(c),
          itens: doCartao,
          total: f?.total,
          paga: f?.paga ?? false,
          noMes: f != null,
        ),
      );
    }
    return lista;
  }

  /// Em quem a fatura conta: o titular, ou a Casa (no modo pessoal, a pessoa).
  String donoDoCartao(Cartao c) {
    if (!familiar) return pessoas.first.id;
    final titular = membro(c.titularId ?? '');
    if (titular != null && titular.tipo == TipoMembro.pessoa) return titular.id;
    return idCasa;
  }

  FaturaDoMes? faturaDe(String? cartaoId) =>
      faturas.where((f) => f.cartao.id == cartaoId).firstOrNull;

  Future<void> salvarFatura(Cartao c, {Centavos? total, bool? paga}) async {
    final atual = faturaDe(c.id);
    final novaPaga = paga ?? atual?.paga ?? false;
    await cadastros.salvarFatura(mes, c.id, total: total, paga: novaPaga);
    await _marcarItensDaFatura(c, novaPaga);
    await recarregar();
  }

  /// Pagar a fatura marca todos os itens dela.
  Future<void> alternarFaturaPaga(FaturaDoMes f) =>
      salvarFatura(f.cartao, total: f.total, paga: !f.paga);

  Future<void> _marcarItensDaFatura(Cartao c, bool paga) =>
      itensRepo.salvarTodos([
        for (final i in itens)
          if (i.cartaoId == c.id && i.pago != paga) i.copyWith(pago: paga),
      ]);

  /// Tira a fatura do mês; os itens do cartão continuam.
  Future<void> tirarFatura(Cartao c) async {
    await cadastros.excluirFatura(mes, c.id);
    await _marcarItensDaFatura(c, false);
    await recarregar();
  }

  Future<void> salvarCartao(Cartao c) async {
    await cadastros.salvarCartao(c);
    await recarregar();
  }

  Future<void> excluirCartao(Cartao c) async {
    await cadastros.excluirCartao(c);
    await recarregar();
  }

  /// Compartilha os itens do mês aberto, ou do ano dele, em CSV.
  Future<void> exportarCsv({required bool anoTodo}) async {
    final meses = anoTodo
        ? [for (var m = 1; m <= 12; m++) Competencia(mes.ano, m)]
        : [mes];
    final todos = [for (final m in meses) ...await itensRepo.doMes(m)];
    final nomes = {
      for (final m in membros) m.id: m.nome,
      for (final c in cartoes) c.id: c.nome,
      for (final l in linhasPlano)
        l.id: [?plano(l.planoId)?.nome, l.nome].join(' · '),
    };
    await arquivos.compartilhar(
      'cota-${anoTodo ? mes.ano : mes.chave}.csv',
      csvDosItens(todos, nomes),
    );
  }

  /// Leva [m] para o lugar de [destino] entre as metas do mesmo dono.
  Future<void> moverMeta(Meta m, Meta destino) async {
    if (m.id == destino.id) return;
    final doDono = [
      for (final x in metas)
        if (x.membroId == m.membroId) x.id,
    ]..remove(m.id);
    final onde = doDono.indexOf(destino.id);
    if (onde < 0) return;
    final antes =
        metas.indexWhere((x) => x.id == m.id) <
        metas.indexWhere((x) => x.id == destino.id);
    doDono.insert(antes ? onde + 1 : onde, m.id);
    await cadastros.ordenarMetas(doDono);
    await recarregar();
  }

  /// Grava a meta; as linhas de juntar dela nos planos seguem o aporte de
  /// cada mês, e os itens ainda não pagos delas seguem o valor novo.
  Future<void> pausarMeta(Meta m, bool pausada) =>
      salvarMeta(m.comPausa(pausada));

  Future<void> salvarMeta(Meta m) async {
    final antes = _daMeta(meta(m.id));
    await db.transaction((t) async {
      await CadastrosRepositorio(t).salvarMeta(m);
      await _seguirMeta(t, antes, m);
    });
    await recarregar();
  }

  /// Depois de mexer no guardado ou nas respostas de [metaId] (o que falta
  /// e o começo da conta mudam), os itens do plano dela seguem a meta.
  Future<void> _reajustarPlano(String metaId, MetaDaLinha? antes) async {
    final m = meta(metaId);
    if (m == null || antes == null || !deUmPlano(m)) return;
    await db.transaction((t) => _seguirMeta(t, antes, m));
    await recarregar();
  }

  /// Os itens das linhas de juntar de [depois], do mês de hoje em diante e
  /// ainda não pagos, passam do aporte de [antes] para o novo, e as folhas
  /// que já existem recebem o que ainda não tinham.
  Future<void> _seguirMeta(
    DatabaseExecutor t,
    MetaDaLinha? antes,
    Meta depois,
  ) async {
    final dela = [
      for (final l in linhasPlano)
        if (l.tipo == TipoLinha.juntar && l.metaId == depois.id) l,
    ];
    if (dela.isEmpty) return;
    final nomes = {
      for (final p in await PlanosRepositorio(t).planos()) p.id: p.nome,
    };
    for (final l in dela) {
      final p = nomes[l.planoId] ?? '';
      await _ajustarItens(
        t,
        [l],
        {l.id: l},
        p,
        p,
        desde: mesInicial,
        metasAntes: {depois.id: ?antes},
      );
    }
    await _lancarNasFolhas(t);
  }

  /// Lança o que os planos pedem nas folhas que já existem, do mês de hoje
  /// em diante, e na folha aberta.
  Future<void> _lancarNasFolhas(DatabaseExecutor t) async {
    final cad = CadastrosRepositorio(t);
    for (final c in {
      ...await cad.mesesDepoisDe(mesInicial.anterior()),
      if (await cad.mesExiste(mes)) mes,
    }) {
      await _lancarPlanos(t, c);
    }
  }

  /// Uma vez, ao atualizar: cada meta de plano fica com um aporte só (o da
  /// meta; sem ele, o maior das linhas), e as linhas e itens seguem.
  Future<void> _unificarAportes() async {
    await db.transaction((t) async {
      final cad = CadastrosRepositorio(t);
      final linhas = await PlanosRepositorio(t).linhas();
      for (final m in await cad.metas()) {
        final dela = [
          for (final l in linhas)
            if (l.tipo == TipoLinha.juntar && l.metaId == m.id) l.valor,
        ];
        if (dela.isEmpty) continue;
        final valor = m.aporte > 0 ? m.aporte : dela.reduce(max);
        if (valor != m.aporte) await cad.salvarMeta(m.comAporte(valor));
      }
      await cad.gravarConfig('aporte-unico', '1');
    });
  }

  /// Os aportes de juntar que o app tirou do mês, do mês de hoje em diante,
  /// voltam quando a meta volta a pedir (ver [voltaAoPlano]).
  Future<void> _voltarAportes() async {
    final linhas = {
      for (final l in await PlanosRepositorio(db).linhas())
        if (l.tipo == TipoLinha.juntar && l.metaId != null) l.id: l,
    };
    if (linhas.isEmpty) return;
    final metas = {for (final m in await cadastros.metas()) m.id: m};
    final voltam = [
      for (final i in await itensRepo.dasLinhas(linhas.keys))
        if (linhas[i.linhaPlanoId] case final l?
            when i.excluido && i.competencia.compareTo(mesDeHoje) >= 0)
          ?voltaAoPlano(i, l, meta: _daMeta(metas[l.metaId])),
    ];
    if (voltam.isNotEmpty) await itensRepo.salvarTodos(voltam);
  }

  /// Aportes ainda pendentes deixam de ir para a meta excluída.
  Future<void> excluirMeta(Meta m) async {
    await db.transaction((t) async {
      await ItensRepositorio(t).ignorarAportesDa(m.id);
      await CadastrosRepositorio(t).excluirMeta(m.id);
    });
    await recarregar();
  }

  Plano? plano(String? id) => planos.where((p) => p.id == id).firstOrNull;

  LinhaPlano? linhaPlano(String? id) =>
      linhasPlano.where((l) => l.id == id).firstOrNull;

  Meta? meta(String? id) => metas.where((m) => m.id == id).firstOrNull;

  List<LinhaPlano> linhasDo(String planoId) => [
    for (final l in linhasPlano)
      if (l.planoId == planoId) l,
  ];

  /// Todos os itens da série de [i], de todos os meses.
  Future<List<Item>> serieDo(Item i) => itensRepo.daSerie(i.serieId);

  /// O prazo da meta de uma linha de juntar.
  /// A meta da linha de juntar, com a conta a partir do primeiro mês sem
  /// resposta.
  MetaDaLinha? metaDaLinha(LinhaPlano l) => _daMeta(meta(l.metaId));

  MetaDaLinha? _daMeta(Meta? m) =>
      m == null ? null : (meta: m, desde: inicioDaPrevisao(m));

  /// Lança no [alvo] o que cada linha pede, sem repetir uma linha que já
  /// tem item no mês (mesmo excluído).
  Future<void> _lancarPlanos(DatabaseExecutor t, Competencia alvo) async {
    final itens = ItensRepositorio(t);
    final jaTem = {
      for (final i in await itens.doMes(alvo, comExcluidos: true))
        if (i.linhaPlanoId != null) i.linhaPlanoId,
    };
    final todosPlanos = {
      for (final p in await PlanosRepositorio(t).planos()) p.id: p,
    };
    final todasMetas = {
      for (final m in await CadastrosRepositorio(t).metas()) m.id: m,
    };
    await itens.salvarTodos([
      for (final l in await PlanosRepositorio(t).linhas())
        if (todosPlanos[l.planoId] case final p?
            when !jaTem.contains(l.id) &&
                (l.metaId == null || todasMetas.containsKey(l.metaId)))
          if (itemDaLinha(
                l,
                p,
                alvo,
                novoId(),
                meta: _daMeta(todasMetas[l.metaId]),
              )
              case final item?)
            item,
    ]);
  }

  /// Grava o plano com as [linhas] e as [metasNovas] de linhas de juntar.
  /// [vincular] liga a série de um item já lançado a uma linha nova (id da
  /// linha → item). Itens de linhas tiradas ficam, sem plano. O que mudou
  /// numa linha vai para os itens dela do mês aberto em diante ainda não
  /// pagos, e o mês aberto recebe o que as linhas pedem nele.
  Future<void> salvarPlano(
    Plano p,
    List<LinhaPlano> linhas, {
    List<Meta> metasNovas = const [],
    Map<String, Item> vincular = const {},
  }) async {
    final ficam = {for (final l in linhas) l.id};
    final saem = [
      for (final l in linhasDo(p.id))
        if (!ficam.contains(l.id)) l.id,
    ];
    final planoAntes = plano(p.id)?.nome ?? p.nome;
    await db.transaction((t) async {
      final cad = CadastrosRepositorio(t);
      for (final m in metasNovas) {
        await cad.salvarMeta(m);
      }
      await ItensRepositorio(t).soltarDasLinhas(saem);
      await PlanosRepositorio(t).salvarPlano(p, linhas);
      final antes = {for (final l in linhasDo(p.id)) l.id: l};
      for (final MapEntry(key: id, value: item) in vincular.entries) {
        if (ficam.contains(id)) {
          antes[id] = await _vincularSerie(t, item, id, p.id);
        }
      }
      await _ajustarItens(t, linhas, antes, planoAntes, p.nome);
      await _lancarNasFolhas(t);
    });
    await recarregar();
  }

  /// Liga à linha [id] a série de [item], fora os itens de outra linha, e
  /// devolve a linha como ela nasceu do item.
  Future<LinhaPlano> _vincularSerie(
    DatabaseExecutor t,
    Item item,
    String id,
    String planoId,
  ) async {
    final itens = ItensRepositorio(t);
    final serie = await itens.daSerie(item.serieId);
    await itens.salvarTodos([
      for (final s in serie)
        if (s.linhaPlanoId == null) s.copyWith(linhaPlanoId: id),
    ]);
    return linhaDoItem(item, serie, id: id, planoId: planoId);
  }

  /// Leva o que mudou de [antes] para [linhas] aos itens delas do mês
  /// aberto (nunca antes do mês de hoje) em diante, ainda não pagos.
  Future<void> _ajustarItens(
    DatabaseExecutor t,
    List<LinhaPlano> linhas,
    Map<String, LinhaPlano> antes,
    String planoAntes,
    String plano, {
    Competencia? desde,
    Map<String, MetaDaLinha>? metasAntes,
  }) async {
    final itens = ItensRepositorio(t);
    desde ??= mes.compareTo(mesInicial) > 0 ? mes : mesInicial;
    final metas = {
      for (final m in await CadastrosRepositorio(t).metas()) m.id: m,
    };
    final porId = {for (final l in linhas) l.id: l};
    await itens.salvarTodos([
      for (final i in await itens.dasLinhas(antes.keys))
        if ((porId[i.linhaPlanoId], antes[i.linhaPlanoId])
            case (final l?, final a?)
            when i.competencia.compareTo(desde) >= 0 &&
                !i.pago &&
                (!i.excluido || l.tipo == TipoLinha.juntar) &&
                i.aporte != EstadoAporte.somado)
          ajustarAoPlano(
            i,
            antes: a,
            linha: l,
            planoAntes: planoAntes,
            plano: plano,
            meta: _daMeta(metas[l.metaId]),
            // A linha de antes pode ser de outra meta.
            metaAntes: metasAntes?[a.metaId] ?? _daMeta(metas[a.metaId]),
          ),
    ]);
  }

  Future<void> excluirPlano(Plano p) async {
    await db.transaction((t) async {
      await ItensRepositorio(
        t,
      ).soltarDasLinhas(linhasDo(p.id).map((l) => l.id));
      await PlanosRepositorio(t).excluirPlano(p.id);
    });
    await recarregar();
  }

  /// Soma na meta os [somar] e tira da fila os [ignorar]. Só conta o que
  /// ainda estava pendente, então confirmar de novo não soma duas vezes.
  Future<void> responderAportes(
    Meta m, {
    List<Item> somar = const [],
    List<Item> ignorar = const [],
  }) async {
    final antes = _daMeta(meta(m.id));
    await db.transaction((t) async {
      final itens = ItensRepositorio(t);
      var total = 0;
      final cad = CadastrosRepositorio(t);
      Future<bool> responder(Item i, {required bool somado}) => eAporteDoMes(i)
          ? cad.responderAporteDaMeta(
              m.id,
              i.competencia,
              i.valor,
              somado: somado,
            )
          : itens.responderAporte(
              i.id,
              somado ? EstadoAporte.somado : EstadoAporte.ignorado,
            );
      for (final i in somar) {
        if (await responder(i, somado: true)) total += i.valor;
      }
      for (final i in ignorar) {
        await responder(i, somado: false);
      }
      final atual = (await cad.metas()).where((x) => x.id == m.id).firstOrNull;
      if (atual != null && total != 0) {
        await cad.salvarMeta(atual.comAtual(atual.atual + total));
      }
    });
    await recarregar();
    await _reajustarPlano(m.id, antes);
  }

  /// Os aportes pendentes das metas do plano.
  List<Item> aportesDoPlano(String planoId) => [
    for (final l in linhasDo(planoId))
      if (meta(l.metaId) case final m?) ...aportesDa(m),
  ];

  /// Se [i] já pode ser confirmado ou pulado: o aporte da meta do mês de
  /// hoje até o começo da folha; o item de plano até o começo da folha.
  bool podeResponderAporte(Item i) =>
      i.competencia.compareTo(mesInicial) <= 0 &&
      (!eAporteDoMes(i) || i.competencia.compareTo(mesDeHoje) >= 0);

  /// Aporte avulso: soma [valor] no guardado da meta, fora dos aportes do
  /// mês e do plano.
  Future<void> adicionarNaMeta(Meta m, Centavos valor) async {
    if (valor <= 0) return;
    final antes = _daMeta(meta(m.id));
    await db.transaction((t) async {
      final cad = CadastrosRepositorio(t);
      final atual = (await cad.metas()).where((x) => x.id == m.id).firstOrNull;
      if (atual != null) {
        await cad.salvarMeta(atual.comAtual(atual.atual + valor));
      }
    });
    await recarregar();
    await _reajustarPlano(m.id, antes);
  }

  /// Pula o aporte [i] de [m] no mês: não soma na meta nem conta no mês.
  Future<void> pularAporte(Meta m, Item i) => responderAportes(m, ignorar: [i]);

  /// Desfaz a resposta ao aporte [i] (pulo ou confirmação): volta a contar
  /// e a esperar resposta; se tinha somado, tira o valor da meta.
  Future<void> desfazerAporte(Meta m, Item i) async {
    final antes = _daMeta(meta(m.id));
    await db.transaction((t) async {
      final cad = CadastrosRepositorio(t);
      final somado = eAporteDoMes(i)
          ? await cad.apagarRespostaDaMeta(m.id, i.competencia)
          : await ItensRepositorio(t).desfazerResposta(i.id);
      var atual = (await cad.metas()).where((x) => x.id == m.id).firstOrNull;
      if (atual != null && somado != 0) {
        atual = atual.comAtual(max(0, atual.atual - somado));
        await cad.salvarMeta(atual);
      }
      // O item do plano volta a esperar com o valor que a meta pede agora.
      final l = linhasPlano.where((l) => l.id == i.linhaPlanoId).firstOrNull;
      if (l != null && l.metaId != null) {
        final v = previstoNoMes(l, i.competencia, meta: _daMeta(atual));
        if (v != i.valor) {
          // Sem pedido no mês, o item sai (e volta se a meta voltar a pedir).
          await ItensRepositorio(t).salvar(
            i.copyWith(
              valor: v ?? i.valor,
              excluido: v == null,
              aporte: EstadoAporte.pendente,
              pago: false,
            ),
          );
        }
      }
    });
    await recarregar();
    await _reajustarPlano(m.id, antes);
  }

  /// Os aportes previstos de [membro] no mês aberto: os itens dos planos e,
  /// das metas fora de plano, o aporte do mês (de hoje em diante).
  List<Item> aportesPrevistos(Membro membro) {
    bool daAba(String? dono) => membro.tipo == TipoMembro.casa
        ? (dono ?? idCasa) == idCasa
        : dono == membro.id;
    return [
      for (final i in itensDa(membro))
        if (meta(i.metaId) != null &&
            i.linhaPlanoId != null &&
            i.cartaoId == null)
          i,
      if (mes.compareTo(mesDeHoje) >= 0)
        for (final m in metas)
          if (daAba(m.membroId) && !deUmPlano(m))
            if (_aporteVirtual(m) case final i?) i,
    ];
  }

  Item? _aporteVirtual(Meta m) {
    if (m.prazo case final p? when mes.compareTo(p) > 0) return null;
    final resposta = _respostas[mes]?[m.id];
    final valor =
        resposta?.valor ??
        aporteDoMes(
          m,
          mes.compareTo(inicioDaPrevisao(m)) < 0 ? inicioDaPrevisao(m) : mes,
          desde: inicioDaPrevisao(m),
        );
    if (valor <= 0) return null;
    return Item(
      id: '$_aporteDoMes${m.id}',
      competencia: mes,
      membroId: m.membroId ?? idCasa,
      descricao: m.nome,
      categoria: categoriaInvestimento,
      valor: valor,
      metaId: m.id,
      pago: resposta?.somado ?? false,
      aporte: switch (resposta?.somado) {
        true => EstadoAporte.somado,
        false => EstadoAporte.ignorado,
        null => EstadoAporte.pendente,
      },
    );
  }

  /// Os aportes de [m] que já podem ser confirmados: os do plano até o mês
  /// de hoje ou, se a meta não é de um plano, o aporte do mês dela, enquanto
  /// sem resposta.
  List<Item> aportesDa(Meta m) {
    final valor = deUmPlano(m)
        ? 0
        : aporteDoMes(m, mesDeHoje, desde: inicioDaPrevisao(m));
    return [
      if (valor > 0 && !aportesRespondidos.contains(m.id))
        Item(
          id: '$_aporteDoMes${m.id}',
          competencia: mesDeHoje,
          membroId: m.membroId ?? idCasa,
          descricao: 'Aporte do mês',
          categoria: '',
          valor: valor,
          metaId: m.id,
        ),
      // Itens de plano vivem nas folhas, que começam em [mesInicial].
      ...aportesAConfirmar(m.id, aportesPendentes, mesInicial),
    ];
  }

  bool deUmPlano(Meta m) => linhasPlano.any((l) => l.metaId == m.id);

  /// Primeiro mês que ainda conta na previsão: o de hoje ou, se já
  /// respondido, o primeiro seguinte sem resposta até o começo da folha.
  Competencia inicioDaPrevisao(Meta m) {
    var c = mesDeHoje;
    while (c.compareTo(mesInicial) <= 0 &&
        (_respostas[c]?.containsKey(m.id) ?? false)) {
      c = c.proxima();
    }
    return c;
  }

  /// O aporte mensal da meta a partir de [inicioDaPrevisao], esteja ela num
  /// plano ou não: o valor é um só.
  Centavos aporteDaMeta(Meta m) => aporteDoMes(m, inicioDaPrevisao(m));

  /// O aporte ideal da página da meta: o que falta ÷ meses até o prazo.
  Centavos? recomendadoDaMeta(Meta m) => switch (m.prazo) {
    final p? => projecaoDaMeta(m, m.aporte, mesDeHoje, p).ideal,
    null => null,
  };

  /// Se há algum aporte esperando confirmação, em qualquer meta.
  bool get temAporteAConfirmar => metas.any((m) => aportesDa(m).isNotEmpty);

  Future<void> concluirComeco({
    required bool familiar,
    required List<Membro> pessoas,
    Importacao? importacao,
    List<(String, int)>? categorias,
  }) async {
    if (importacao != null) mes = primeiroMes;
    final dados = importacao == null
        ? null
        : converterImportacao(
            importacao,
            pessoas: pessoas,
            familiar: familiar,
            mes: mes,
            novoId: novoId,
          );
    await cadastros.concluirComeco(
      membros: [
        const Membro(
          id: idCasa,
          nome: 'Casa',
          cor: 0xFFC6F36B,
          tipo: TipoMembro.casa,
        ),
        ...pessoas,
      ],
      familiar: familiar,
      mes: mes,
      dados: dados,
      categorias: categorias,
      linhaDoItem: itensRepo.paraLinha,
    );
    await recarregar();
    // O backup ligado no primeiro uso saiu vazio; este já leva os dados.
    if (backupDiario != null) await fazerBackupDiario(forcar: true);
  }

  Future<void> mudarModo(bool familiar) async {
    await cadastros.gravarConfig('modo', familiar ? 'familiar' : 'pessoal');
    await recarregar();
  }

  /// Liga ou desliga o degradê em todo o app; desligado, tudo fica liso.
  Future<void> mudarDegrade(bool ligado) async {
    await cadastros.gravarConfig('degrade', ligado ? '1' : '0');
    await recarregar();
  }

  Future<void> mudarTema(ThemeMode modo) async {
    await cadastros.gravarConfig('tema', modo.name);
    await recarregar();
  }

  /// Lê o manifesto do cota; [nova] vem quando a versão é maior que
  /// a instalada. Sem [forcar], só procura se estiver ligado e uma vez por dia.
  Future<({bool leu, Manifesto? nova})> procurarAtualizacao({
    bool forcar = false,
  }) async {
    const nada = (leu: false, nova: null);
    if (!comAtualizador) return nada;
    if (!forcar) {
      if (!procurarAtualizacoes) return nada;
      final ultima = await cadastros.config('atualizacao.ultima');
      if (!hojeProcura(DateTime.tryParse(ultima ?? ''), agora())) return nada;
    }
    await cadastros.gravarConfig(
      'atualizacao.ultima',
      agora().toIso8601String(),
    );
    final m = await atualizador.buscar();
    if (m == null) return nada;
    final instalada = await atualizador.versaoInstalada();
    final dispensada = int.tryParse(
      await cadastros.config('atualizacao.dispensada') ?? '',
    );
    versaoNova =
        mostrarVersaoNova(
          instalada: instalada,
          manifesto: m,
          dispensada: dispensada,
        )
        ? m
        : null;
    notifyListeners();
    return (leu: true, nova: m.versionCode > instalada ? m : null);
  }

  Cofre get _cofre => cadeado.cofre;

  Future<void> _lerBackupDiario() async {
    final uri = await _cofre.ler('backup.uri') ?? '';
    backupDiario = uri.isEmpty
        ? null
        : (
            pasta: await _cofre.ler('backup.pasta') ?? 'Pasta',
            ultimo: DateTime.tryParse(await _cofre.ler('backup.ultimo') ?? ''),
            erro: _vazioENull(await _cofre.ler('backup.erro')),
          );
  }

  static String? _vazioENull(String? s) => s == null || s.isEmpty ? null : s;

  /// Liga (ou troca a pasta e a senha) e já faz o backup de hoje.
  Future<void> ligarBackupDiario(Pasta p, String senha) async {
    await _backupEmCurso;
    final antiga = _vazioENull(await _cofre.ler('backup.uri'));
    await _cofre.gravar('backup.senha', senha);
    await _cofre.gravar('backup.pasta', p.nome);
    await _cofre.gravar('backup.erro', '');
    await _cofre.gravar('backup.uri', p.uri);
    if (antiga != null && antiga != p.uri) await _liberarPasta(antiga);
    await fazerBackupDiario(forcar: true);
  }

  Future<void> desligarBackupDiario() async {
    await _backupEmCurso;
    final uri = _vazioENull(await _cofre.ler('backup.uri'));
    for (final chave in [
      'backup.uri', 'backup.senha', 'backup.ultimo', 'backup.pasta', //
      'backup.erro',
    ]) {
      await _cofre.gravar(chave, '');
    }
    if (uri != null) await _liberarPasta(uri);
    await _lerBackupDiario();
    notifyListeners();
  }

  Future<void> _liberarPasta(String uri) async {
    try {
      await pasta.liberar(uri);
    } on Exception catch (erro) {
      debugPrint('Liberar pasta: ${erro.runtimeType}');
    }
  }

  Future<bool>? _backupEmCurso;

  /// Grava o backup do dia na pasta e apaga os além dos 7 mais novos. Sem
  /// [forcar], só quando o último não foi hoje e nenhum está em curso; com
  /// ele, espera o que estiver em curso. Devolve se gravou.
  Future<bool> fazerBackupDiario({bool forcar = false}) async {
    for (var f = _backupEmCurso; f != null; f = _backupEmCurso) {
      if (!forcar) return false;
      await f;
    }
    final f = _fazerBackupDiario(forcar);
    _backupEmCurso = f;
    try {
      return await f;
    } finally {
      _backupEmCurso = null;
    }
  }

  Future<bool> _fazerBackupDiario(bool forcar) async {
    final uri = _vazioENull(await _cofre.ler('backup.uri'));
    final senha = _vazioENull(await _cofre.ler('backup.senha'));
    if (uri == null || senha == null) return false;
    final ultimo = DateTime.tryParse(await _cofre.ler('backup.ultimo') ?? '');
    if (!forcar && !precisaDoBackupDiario(ultimo, agora())) return false;
    final hoje = agora();
    var gravou = false;
    try {
      await pasta.gravar(
        uri,
        nomeDoBackupDiario(hoje),
        await criarBackup(db, senha),
      );
      gravou = true;
      await _cofre.gravar('backup.ultimo', hoje.toIso8601String());
      await _cofre.gravar('backup.erro', '');
      // Só conta e apaga o que o próprio Cota gravou: outro app pode criar
      // arquivos com o mesmo padrão de nome na pasta.
      final naPasta = (await pasta.listar(uri)).toSet();
      final lista = await _cofre.ler('backup.gravados');
      final gravados = {
        ...lista == null
            ? naPasta // primeira vez depois de atualizar: confia no que já há
            : lista.split('\n').where((n) => n.isNotEmpty),
        nomeDoBackupDiario(hoje),
      }.where(naPasta.contains).toSet();
      final apagar = backupsParaApagar(gravados, hoje);
      for (final velho in apagar) {
        await pasta.apagar(uri, velho);
      }
      await _cofre.gravar(
        'backup.gravados',
        gravados.difference(apagar.toSet()).join('\n'),
      );
    } on Object catch (erro) {
      debugPrint('Backup diário: ${erro.runtimeType}');
      if (!gravou) {
        await _cofre.gravar(
          'backup.erro',
          'Não consegui gravar na pasta. Escolha a pasta de novo.',
        );
      }
    }
    await _lerBackupDiario();
    notifyListeners();
    return gravou;
  }

  Future<void> dispensarVersaoNova() async {
    final v = versaoNova;
    if (v == null) return;
    await cadastros.gravarConfig('atualizacao.dispensada', '${v.versionCode}');
    versaoNova = null;
    notifyListeners();
  }

  Future<void> mudarProcurarAtualizacoes(bool ligado) async {
    await cadastros.gravarConfig('atualizar', ligado ? '1' : '0');
    if (!ligado) versaoNova = null;
    await recarregar();
  }

  Future<void> alternarOcultar() async {
    await cadastros.gravarConfig('ocultar', ocultarValores ? '0' : '1');
    await recarregar();
  }

  Future<void> salvarMembro(Membro m) async {
    final i = membros.indexWhere((x) => x.id == m.id);
    await cadastros.salvarMembro(m, ordem: i < 0 ? membros.length : i);
    await recarregar();
  }

  /// Devolve false, sem remover, se o membro ainda é usado.
  Future<bool> removerMembro(Membro m) async {
    final removeu = await cadastros.removerMembro(m.id);
    await recarregar();
    return removeu;
  }

  Future<void> criarCategoria(String nome, {int? cor}) async {
    await cadastros.criarCategoria(nome, ordem: categorias.length, cor: cor);
    await recarregar();
  }

  Future<void> renomearCategoria(String de, String para) async {
    final cor = corDaCategoria(de).toARGB32();
    await cadastros.renomearCategoria(de, para);
    await cadastros.mudarCorDaCategoria(para, cor);
    await recarregar();
  }

  Future<void> removerCategoria(String nome) async {
    await cadastros.removerCategoria(nome);
    await recarregar();
  }

  final _sorteio = Random.secure();

  String novoId() => List.generate(
    16,
    (_) => _sorteio.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
}

class Escopo extends InheritedNotifier<AppEstado> {
  const Escopo({super.key, required AppEstado estado, required super.child})
    : super(notifier: estado);

  static AppEstado de(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<Escopo>()!.notifier!;

  /// Sem assinar mudanças, para uso em callbacks.
  static AppEstado ler(BuildContext context) =>
      context.getInheritedWidgetOfExactType<Escopo>()!.notifier!;
}

const _aporteDoMes = 'aporte-do-mes:';

/// O aporte do mês da própria meta, que não é um item lançado.
bool eAporteDoMes(Item i) => i.id.startsWith(_aporteDoMes);
