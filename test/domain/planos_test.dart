import 'package:cota/domain/modelos.dart';
import 'package:cota/domain/planos.dart';
import 'package:flutter_test/flutter_test.dart';

const jan27 = Competencia(2027, 1);
const plano = Plano(id: 'p', nome: 'Apartamento');

const mensalidade = LinhaPlano(
  id: 'm',
  planoId: 'p',
  tipo: TipoLinha.mensal,
  nome: 'Mensalidade',
  membroId: 'casa',
  categoria: 'Casa',
  valor: 180000,
  inicio: jan27,
  meses: 48,
);

const cartorio = LinhaPlano(
  id: 'c',
  planoId: 'p',
  tipo: TipoLinha.datas,
  nome: 'Cartório',
  membroId: 'casa',
  categoria: 'Casa',
  datas: [
    (Competencia(2027, 2), 120000),
    (Competencia(2027, 5), 120000),
    (Competencia(2027, 8), 240000),
  ],
);

const chaves = LinhaPlano(
  id: 'j',
  planoId: 'p',
  tipo: TipoLinha.juntar,
  nome: 'Chaves',
  membroId: 'casa',
  categoria: 'Investimento',
  valor: 50000,
  inicio: jan27,
  metaId: 'meta-chaves',
);

Item pago(String linha, Competencia c, int valor, {bool pago = true}) => Item(
  id: '$linha-$c',
  competencia: c,
  membroId: 'casa',
  descricao: 'x',
  categoria: 'Casa',
  valor: valor,
  pago: pago,
  linhaPlanoId: linha,
);

void main() {
  test('mensal pede de jan/2027 a dez/2030 e mais nada', () {
    expect(mensalidade.fim, const Competencia(2030, 12));
    expect(previstoNoMes(mensalidade, const Competencia(2026, 12)), isNull);
    expect(previstoNoMes(mensalidade, jan27), 180000);
    expect(previstoNoMes(mensalidade, const Competencia(2030, 12)), 180000);
    expect(previstoNoMes(mensalidade, const Competencia(2031, 1)), isNull);
  });

  test('datas pedem só nos meses marcados', () {
    expect(previstoNoMes(cartorio, jan27), isNull);
    expect(previstoNoMes(cartorio, const Competencia(2027, 8)), 240000);
  });

  test('juntar com meta segue o aporte da meta até a data', () {
    const prazo = Competencia(2027, 3);
    const m = Meta(
      id: 'm',
      nome: 'Chaves',
      alvo: 1000000,
      atual: 0,
      aporte: 30000,
      prazo: prazo,
    );
    const da = (meta: m, desde: jan27);
    expect(previstoNoMes(chaves, jan27, meta: da), 30000);
    expect(previstoNoMes(chaves, prazo, meta: da), 30000);
    expect(previstoNoMes(chaves, const Competencia(2027, 4), meta: da), isNull);
    // Sem a meta carregada, nada; meta pausada, nada.
    expect(previstoNoMes(chaves, jan27), isNull);
    expect(
      previstoNoMes(
        chaves,
        jan27,
        meta: (meta: m.comPausa(true), desde: jan27),
      ),
      isNull,
    );
    // Com fases, o valor da fase do mês.
    final fases = m.comFases(const [
      FaseAporte(inicio: Competencia(2027, 1), meses: 1, valor: 10000),
    ]);
    final df = (meta: fases, desde: jan27);
    expect(previstoNoMes(chaves, jan27, meta: df), 10000);
    // 10.000 - 100 da fase = 9.900 em 2 meses livres.
    expect(previstoNoMes(chaves, const Competencia(2027, 2), meta: df), 495000);
  });

  test('juntar avulso, sem meta, pede o valor da linha', () {
    const avulso = LinhaPlano(
      id: 'a',
      planoId: 'p',
      tipo: TipoLinha.juntar,
      nome: 'Reserva',
      membroId: 'x',
      categoria: 'Investimento',
      valor: 20000,
      inicio: jan27,
    );
    expect(previstoNoMes(avulso, const Competencia(2040, 1)), 20000);
  });

  test('o item lançado leva o plano, a linha e a meta', () {
    const m = Meta(
      id: 'meta-chaves',
      nome: 'Chaves',
      alvo: 4500000,
      atual: 0,
      aporte: 50000,
    );
    final i = itemDaLinha(
      chaves,
      plano,
      jan27,
      'novo',
      meta: (meta: m, desde: jan27),
    )!;
    expect(i.descricao, 'Apartamento · Chaves');
    expect(i.valor, 50000);
    expect(i.linhaPlanoId, 'j');
    expect(i.metaId, 'meta-chaves');
    expect(i.aporte, EstadoAporte.pendente);
    expect(itemDaLinha(mensalidade, plano, jan27, 'x')!.metaId, isNull);
  });

  test('mensal: 2 de 48 pagas, falta 46 x 1.800', () {
    final a = andamentoDaLinha(mensalidade, [
      pago('m', jan27, 180000),
      pago('m', const Competencia(2027, 2), 180000),
      pago('m', const Competencia(2027, 3), 180000, pago: false),
    ], const Competencia(2027, 3));
    expect(a.pagas, 2);
    expect(a.total, 48);
    expect(a.pago, 360000);
    expect(a.falta, 8280000);
    expect(a.proxima, const Competencia(2027, 3));
  });

  test('mensal com 21 pagas antes do app: 23 de 48', () {
    const comHistorico = LinhaPlano(
      id: 'm',
      planoId: 'p',
      tipo: TipoLinha.mensal,
      nome: 'Mensalidade',
      membroId: 'casa',
      categoria: 'Casa',
      valor: 180000,
      inicio: Competencia(2025, 4),
      meses: 48,
      pagasAntes: 21,
    );
    final a = andamentoDaLinha(comHistorico, [
      pago('m', jan27, 180000),
      pago('m', const Competencia(2027, 2), 180000),
    ], const Competencia(2027, 3));
    expect(a.pagas, 23);
    expect(a.pago, 4140000);
    expect(a.falta, 4500000);
  });

  test('datas: fev paga, faltam mai e ago; a próxima é mai', () {
    final a = andamentoDaLinha(cartorio, [
      pago('c', const Competencia(2027, 2), 120000),
    ], const Competencia(2027, 3));
    expect(a.pagas, 1);
    expect(a.total, 3);
    expect(a.falta, 360000);
    expect(a.proxima, const Competencia(2027, 5));
  });

  test('previsto dos próximos meses por linha', () {
    final p = previstoPorMes(
      [mensalidade, cartorio],
      jan27,
      3,
      meta: (_) => null,
    );
    expect(p[0], {'m': 180000});
    expect(p[1], {'m': 180000, 'c': 120000});
  });

  test('aportes a confirmar: só pendentes da meta até hoje', () {
    Item aporte(String id, Competencia c, EstadoAporte e) => Item(
      id: id,
      competencia: c,
      membroId: 'casa',
      descricao: 'Chaves',
      categoria: 'Investimento',
      valor: 50000,
      metaId: 'meta-chaves',
      aporte: e,
    );
    final lista = aportesAConfirmar('meta-chaves', [
      aporte('a', jan27, EstadoAporte.pendente),
      aporte('b', jan27, EstadoAporte.somado),
      aporte('c', const Competencia(2027, 2), EstadoAporte.ignorado),
      aporte('d', const Competencia(2027, 3), EstadoAporte.pendente),
    ], const Competencia(2027, 2));
    expect(lista.map((i) => i.id), ['a']);
  });

  test('resumo: este mês, pago, guardado e o que falta', () {
    const meta = Meta(
      id: 'meta-chaves',
      nome: 'Chaves',
      alvo: 4500000,
      atual: 500000,
      aporte: 50000,
      prazo: Competencia(2030, 12),
    );
    final r = resumoDoPlano(
      [mensalidade, cartorio, chaves],
      [pago('m', jan27, 180000), pago('c', const Competencia(2027, 2), 120000)],
      const Competencia(2027, 2),
      meta: (id) => id == meta.id ? meta : null,
    );
    // fev: mensalidade 1.800 + cartório 1.200 + chaves 500
    expect(r.esteMes, 350000);
    expect(r.pago, 300000);
    expect(r.guardado, 500000);
    // 47 x 1.800 + cartório 1.200 + 2.400 + chaves 40.000
    expect(r.falta, 8460000 + 360000 + 4000000);
  });

  test('resumo sem fim não diz quanto falta', () {
    const semFim = LinhaPlano(
      id: 's',
      planoId: 'p',
      tipo: TipoLinha.mensal,
      nome: 'Condomínio',
      membroId: 'casa',
      categoria: 'Casa',
      valor: 50000,
      inicio: jan27,
    );
    expect(resumoDoPlano([semFim], [], jan27, meta: (_) => null).falta, isNull);
  });

  test('próximos eventos em ordem, sem datas já pagas', () {
    const meta = Meta(
      id: 'meta-chaves',
      nome: 'Chaves',
      alvo: 4500000,
      atual: 0,
      aporte: 0,
      prazo: Competencia(2030, 12),
    );
    final ev = proximosEventos(
      [mensalidade, cartorio, chaves],
      [pago('c', const Competencia(2027, 2), 120000)],
      const Competencia(2027, 2),
      meta: (id) => id == meta.id ? meta : null,
    );
    expect(
      [for (final e in ev) '${e.mes} ${e.nome}'],
      [
        '2027-05 Cartório',
        '2027-08 Cartório',
        '2030-12 Última de Mensalidade',
        '2030-12 Chaves',
      ],
    );
  });

  test('juntar não conta parcelas; sem fim não diz quanto falta', () {
    final a = andamentoDaLinha(chaves, [pago('j', jan27, 50000)], jan27);
    expect((a.pagas, a.total, a.falta), (0, null, null));
    const semFim = LinhaPlano(
      id: 's',
      planoId: 'p',
      tipo: TipoLinha.mensal,
      nome: 'Condomínio',
      membroId: 'casa',
      categoria: 'Casa',
      valor: 50000,
      inicio: jan27,
    );
    final b = andamentoDaLinha(semFim, [pago('s', jan27, 50000)], jan27);
    expect(b.proxima, const Competencia(2027, 2));
    expect(b.falta, isNull);
  });

  test('com tudo pago não há próxima parcela', () {
    const curta = LinhaPlano(
      id: 'k',
      planoId: 'p',
      tipo: TipoLinha.mensal,
      nome: 'Curta',
      membroId: 'casa',
      categoria: 'Casa',
      valor: 100,
      inicio: jan27,
      meses: 2,
    );
    final a = andamentoDaLinha(curta, [
      pago('k', jan27, 100),
      pago('k', const Competencia(2027, 2), 100),
    ], jan27);
    expect(a.proxima, isNull);
    expect(a.falta, 0);
  });

  test('situação da linha no mês', () {
    final itens = [pago('m', jan27, 180000, pago: false)];
    expect(situacaoNoMes(mensalidade, itens, jan27), SituacaoNoMes.aPagar);
    expect(
      situacaoNoMes(mensalidade, itens, const Competencia(2027, 2)),
      SituacaoNoMes.naoLancado,
    );
    expect(situacaoNoMes(cartorio, itens, jan27), SituacaoNoMes.semPedido);
    expect(
      situacaoNoMes(mensalidade, [pago('m', jan27, 180000)], jan27),
      SituacaoNoMes.pago,
    );
  });

  test('meta sem prazo ou com prazo passado não vira marco', () {
    Meta meta(Competencia? prazo) => Meta(
      id: 'meta-chaves',
      nome: 'Chaves',
      alvo: 1,
      atual: 0,
      aporte: 0,
      prazo: prazo,
    );
    for (final prazo in [null, const Competencia(2026, 12)]) {
      expect(
        proximosEventos([chaves], [], jan27, meta: (_) => meta(prazo)),
        isEmpty,
      );
    }
  });

  group('linha a partir de um item', () {
    const dez26 = Competencia(2026, 12);
    const base = Item(
      id: 'i',
      competencia: dez26,
      membroId: 'a',
      descricao: 'Terreno',
      categoria: 'Casa',
      valor: 95000,
      cartaoId: 'nubank',
    );

    test('parcelado vira mensal com o total e as pagas antes do app', () {
      final i = base.copyWith(parcela: const Parcela(5, 10), serie: 's');
      final serie = [
        base.copyWith(
          id: 'o',
          competencia: const Competencia(2026, 10),
          parcela: const Parcela(3, 10),
          serie: 's',
        ),
        i,
      ];
      final l = linhaDoItem(i, serie, id: 'l', planoId: 'p');
      expect(l.tipo, TipoLinha.mensal);
      expect(l.inicio, const Competencia(2026, 8));
      expect(l.meses, 10);
      expect(l.fim, const Competencia(2027, 5));
      expect(l.pagasAntes, 2);
      expect(l.valor, 95000);
      expect(
        (l.nome, l.membroId, l.categoria, l.cartaoId),
        ('Terreno', 'a', 'Casa', 'nubank'),
      );
    });

    test('recorrente vira mensal sem fim desde o primeiro mês da série', () {
      final i = base.copyWith(recorrente: true, serie: 's');
      final l = linhaDoItem(
        i,
        [i, base.copyWith(id: 'o', competencia: const Competencia(2026, 9))],
        id: 'l',
        planoId: 'p',
      );
      expect(l.tipo, TipoLinha.mensal);
      expect(l.inicio, const Competencia(2026, 9));
      expect(l.meses, isNull);
    });

    test('avulso vira uma data com o valor', () {
      final l = linhaDoItem(base, [base], id: 'l', planoId: 'p');
      expect(l.tipo, TipoLinha.datas);
      expect(l.datas, [(dez26, 95000)]);
    });

    test('aporte numa meta vira juntar', () {
      final i = base.copyWith(metaId: 'm', recorrente: true);
      final l = linhaDoItem(i, [i], id: 'l', planoId: 'p');
      expect(l.tipo, TipoLinha.juntar);
      expect(l.metaId, 'm');
      expect(l.categoria, 'Investimento');
      expect(l.cartaoId, isNull);
      expect(l.inicio, dez26);
    });
  });

  group('mudanças da linha nos itens', () {
    final item = pago(
      'm',
      jan27,
      180000,
      pago: false,
    ).copyWith(descricao: 'Apartamento · Mensalidade', membroId: 'a');

    test('só muda o que mudou na linha', () {
      const nova = LinhaPlano(
        id: 'm',
        planoId: 'p',
        tipo: TipoLinha.mensal,
        nome: 'Parcela',
        membroId: 'casa',
        categoria: 'Moradia',
        valor: 200000,
        inicio: jan27,
        meses: 48,
        cartaoId: 'c1',
      );
      final r = ajustarAoPlano(
        item,
        antes: mensalidade,
        linha: nova,
        planoAntes: 'Apartamento',
        plano: 'Apê',
      );
      expect(r.descricao, 'Apê · Parcela');
      expect(r.valor, 200000);
      expect(r.membroId, 'a');
      expect(r.categoria, 'Moradia');
      expect(r.cartaoId, 'c1');
    });

    test('nome próprio só muda quando a linha é renomeada', () {
      final proprio = item.copyWith(descricao: 'Condomínio');
      final igual = ajustarAoPlano(
        proprio,
        antes: mensalidade,
        linha: mensalidade,
        planoAntes: 'Apartamento',
        plano: 'Apê',
      );
      expect(igual.descricao, 'Condomínio');
      expect(igual.valor, 180000);
      final outra = ajustarAoPlano(
        proprio.copyWith(valor: 170000),
        antes: mensalidade,
        linha: const LinhaPlano(
          id: 'm',
          planoId: 'p',
          tipo: TipoLinha.mensal,
          nome: 'Taxa',
          membroId: 'casa',
          categoria: 'Casa',
          valor: 180000,
          inicio: jan27,
          meses: 48,
        ),
        planoAntes: 'Apartamento',
        plano: 'Apartamento',
      );
      expect(outra.descricao, 'Taxa');
      expect(outra.valor, 170000);
    });

    test('cartão tirado, meta da linha de juntar e membro sem divisão', () {
      final dividido = item.copyWith(
        cartaoId: 'c1',
        divisao: const {'a': 5000, 'b': 5000},
      );
      final r = ajustarAoPlano(
        dividido,
        antes: const LinhaPlano(
          id: 'm',
          planoId: 'p',
          tipo: TipoLinha.mensal,
          nome: 'Mensalidade',
          membroId: 'a',
          categoria: 'Casa',
          valor: 180000,
          inicio: jan27,
          cartaoId: 'c1',
        ),
        linha: mensalidade,
        planoAntes: 'Apartamento',
        plano: 'Apartamento',
      );
      expect((r.cartaoId, r.membroId, r.divisao), (null, 'casa', null));
      final aporte = ajustarAoPlano(
        pago('j', jan27, 50000, pago: false),
        antes: chaves,
        linha: const LinhaPlano(
          id: 'j',
          planoId: 'p',
          tipo: TipoLinha.juntar,
          nome: 'Chaves',
          membroId: 'casa',
          categoria: 'Investimento',
          valor: 50000,
          inicio: jan27,
          metaId: 'outra',
        ),
        planoAntes: 'Apartamento',
        plano: 'Apartamento',
      );
      expect((aporte.metaId, aporte.valor), ('outra', 50000));
    });

    test('data mudada tira o item do mês; mês sem pedido fica igual', () {
      final fev = pago('c', const Competencia(2027, 2), 120000, pago: false);
      const outraData = LinhaPlano(
        id: 'c',
        planoId: 'p',
        tipo: TipoLinha.datas,
        nome: 'Cartório',
        membroId: 'casa',
        categoria: 'Casa',
        datas: [(Competencia(2027, 3), 120000)],
      );
      Item ajustar(Item i) => ajustarAoPlano(
        i,
        antes: cartorio,
        linha: outraData,
        planoAntes: 'Apartamento',
        plano: 'Apartamento',
      );
      expect(ajustar(fev).excluido, isTrue);
      final semPedido = fev.copyWith(competencia: const Competencia(2027, 4));
      expect(
        (ajustar(semPedido).excluido, ajustar(semPedido).valor),
        (false, 120000),
      );
    });

    test('a cópia do mês novo segue a linha ou some', () {
      final comCartao = item.copyWith(cartaoId: 'c1');
      final copia = copiaNaLinha(comCartao, mensalidade)!;
      expect(copia.valor, 180000);
      expect(copia.membroId, 'casa');
      expect(copia.cartaoId, isNull);
      expect(
        copiaNaLinha(
          comCartao.copyWith(competencia: const Competencia(2031, 1)),
          mensalidade,
        ),
        isNull,
      );
    });
  });
}
