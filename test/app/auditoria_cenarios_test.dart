import 'package:cota/app/estado.dart';
import 'package:cota/data/backup.dart';
import 'package:cota/domain/calculos.dart';
import 'package:cota/domain/modelos.dart';
import 'package:cota/domain/planos.dart';
import 'package:flutter_test/flutter_test.dart';

import 'apoio.dart';

LinhaPlano juntar(String id, String? meta, AppEstado e, {int valor = 0}) =>
    LinhaPlano(
      id: id,
      planoId: 'p',
      tipo: TipoLinha.juntar,
      nome: id,
      membroId: idCasa,
      categoria: categoriaInvestimento,
      valor: valor,
      inicio: e.mesInicial,
      metaId: meta,
    );

void main() {
  late AppEstado e;
  var hoje = DateTime(2026, 12, 15);
  setUp(() async {
    hoje = DateTime(2026, 12, 15);
    e = await novoEstado(agora: () => hoje);
  });

  Meta meta(
    String id, {
    int aporte = 10000,
    List<FaseAporte> fases = const [],
  }) => Meta(
    id: id,
    nome: id,
    alvo: 1200000,
    atual: 0,
    aporte: aporte,
    membroId: idCasa,
    prazo: const Competencia(2027, 12),
    fases: fases,
  );

  test('investimento do mês: plano e aporte do mês, pulado fora', () async {
    await e.salvarMeta(meta('fora', aporte: 7000));
    await e.salvarMeta(meta('plano', aporte: 20000));
    await e.salvarPlano(const Plano(id: 'p', nome: 'P'), [
      juntar('j', 'plano', e),
      juntar('av', null, e, valor: 3000),
    ]);
    final casa = e.membro(idCasa)!;
    final previstos = e.aportesPrevistos(casa);
    // O juntar sem meta é um item comum do mês (nada a confirmar), mas conta
    // no investimento.
    expect(previstos.map((i) => i.valor).toList()..sort(), [7000, 20000]);
    expect(e.itens.where((i) => i.linhaPlanoId == 'av').single.valor, 3000);
    expect(e.totais(casa).investimento, 30000);
    final j = previstos.firstWhere((i) => i.metaId == 'plano');
    await e.pularAporte(e.meta('plano')!, j);
    expect(e.totais(casa).investimento, 10000);
    await e.desfazerAporte(
      e.meta('plano')!,
      e.itens.firstWhere((i) => i.id == j.id),
    );
    expect(e.totais(casa).investimento, 30000);
    await e.responderAportes(
      e.meta('plano')!,
      somar: [e.itens.firstWhere((i) => i.id == j.id)],
    );
    expect(e.totais(casa).investimento, 30000);
    expect(e.meta('plano')!.atual, 20000);
  });

  test('backup leva fases e pausa', () async {
    await e.salvarMeta(
      meta(
        'm',
        fases: [FaseAporte(inicio: e.mesInicial, meses: 2, valor: 5000)],
      ).comPausa(true),
    );
    final bytes = await criarBackup(e.db, 'senha forte de teste');
    final outro = await novoEstado(agora: () => hoje);
    await restaurarBackup(outro.db, bytes, 'senha forte de teste');
    await outro.recarregar();
    final m = outro.meta('m')!;
    expect(m.pausada, isTrue);
    expect(m.fases, [FaseAporte(inicio: e.mesInicial, meses: 2, valor: 5000)]);
  });

  test(
    'valor mexido à mão no item do plano fica se a meta não muda o pedido',
    () async {
      await e.salvarMeta(meta('m'));
      await e.salvarPlano(const Plano(id: 'p', nome: 'P'), [
        juntar('j', 'm', e),
      ]);
      final i = e.itens.firstWhere((i) => i.linhaPlanoId == 'j');
      await e.salvarItem(i.copyWith(valor: 12345));
      await e.salvarMeta(e.meta('m')!.comPrazo(const Competencia(2028, 6)));
      await e.adicionarNaMeta(e.meta('m')!, 1000);
      expect(e.itens.firstWhere((x) => x.id == i.id).valor, 12345);
    },
  );

  test('folhas novas não duplicam o item do plano', () async {
    await e.salvarMeta(meta('m'));
    await e.salvarPlano(const Plano(id: 'p', nome: 'P'), [
      juntar('j', 'm', e),
      juntar('av', null, e, valor: 3000),
    ]);
    for (var k = 1; k <= 3; k++) {
      await e.irPara(e.mesInicial.somar(k));
      await e.criarMes();
      await e.criarMes();
      expect(e.itens.where((i) => i.linhaPlanoId == 'j'), hasLength(1));
      expect(e.itens.where((i) => i.linhaPlanoId == 'av'), hasLength(1));
    }
  });

  test('o mês vira: o automático das fases segue nos itens do plano', () async {
    await e.salvarMeta(
      meta(
        'm',
        aporte: 0,
        fases: [FaseAporte(inicio: e.mesInicial, meses: 1, valor: 100000)],
      ),
    );
    await e.salvarPlano(const Plano(id: 'p', nome: 'P'), [juntar('j', 'm', e)]);
    await e.irPara(e.mesInicial.proxima());
    await e.criarMes();
    final fev = e.itens.firstWhere((i) => i.linhaPlanoId == 'j');
    // De dez/2026: dez sem fase (0), jan 1.000, fev a dez (11) dividem 11.000.
    expect(fev.valor, 100000);
    // Jan passa sem confirmar: fev a dez continuam dividindo o mesmo.
    hoje = DateTime(2027, 2, 10);
    await e.irPara(e.mesInicial);
    final m = e.meta('m')!;
    expect(
      e.itens.firstWhere((i) => i.id == fev.id).valor,
      aporteDoMes(m, const Competencia(2027, 2), desde: e.inicioDaPrevisao(m)),
    );
  });

  test('excluir a meta tira os aportes do plano dela', () async {
    await e.salvarMeta(meta('m'));
    await e.salvarPlano(const Plano(id: 'p', nome: 'P'), [juntar('j', 'm', e)]);
    await e.excluirMeta(e.meta('m')!);
    final casa = e.membro(idCasa)!;
    expect(e.aportesPrevistos(casa).where((i) => i.metaId == 'm'), isEmpty);
    expect(e.totais(casa).investimento, 0);
    await e.irPara(e.mesInicial.proxima());
    await e.criarMes();
    expect(e.itens.where((i) => i.linhaPlanoId == 'j'), isEmpty);
  });
}
