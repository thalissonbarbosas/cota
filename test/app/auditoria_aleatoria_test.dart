import 'dart:math';

import 'package:cota/app/estado.dart';
import 'package:cota/domain/calculos.dart';
import 'package:cota/domain/modelos.dart';
import 'package:cota/domain/planos.dart';
import 'package:flutter_test/flutter_test.dart';

import 'apoio.dart';

/// Bateria aleatória: mexe em metas, fases, planos, aportes e meses e confere
/// as regras depois de cada passo.
void main() {
  for (var semente = 1; semente <= 60; semente++) {
    test('semente $semente', () => _rodar(semente));
  }
}

Future<void> _rodar(int semente) async {
  final r = Random(semente);
  var hoje = DateTime(2026, 12, 15);
  final e = await novoEstado(agora: () => hoje);
  final log = <String>[];
  final metas = ['m1', 'm2', 'm3', 'm4'];
  final donos = [idCasa, 'a', 'b'];

  Meta metaAleatoria(String id) {
    final alvo = (r.nextInt(50) + 1) * 10000;
    final atual = r.nextInt(3) == 0 ? 0 : r.nextInt(alvo ~/ 100) * 100;
    final aporte = r.nextInt(3) == 0 ? 0 : (r.nextInt(30) + 1) * 1000;
    final prazo = r.nextInt(4) == 0
        ? null
        : e.mesDeHoje.somar(r.nextInt(18) + 1);
    final fases = <FaseAporte>[];
    var inicio = e.mesDeHoje.somar(r.nextInt(3));
    for (var k = r.nextInt(3); k > 0; k--) {
      final meses = r.nextInt(4) + 1;
      final f = FaseAporte(
        inicio: inicio,
        meses: meses,
        valor: r.nextInt(4) == 0 ? 0 : (r.nextInt(20) + 1) * 1000,
      );
      if (prazo != null && f.fim.compareTo(prazo) > 0) break;
      fases.add(f);
      inicio = f.fim.somar(r.nextInt(2) + 1);
    }
    return Meta(
      id: id,
      nome: id,
      alvo: alvo,
      atual: atual,
      aporte: aporte,
      membroId: donos[r.nextInt(3)],
      prazo: prazo,
      pausada: r.nextInt(6) == 0,
      fases: fases,
    );
  }

  for (var passo = 0; passo < 60; passo++) {
    final op = r.nextInt(11);
    final id = metas[r.nextInt(metas.length)];
    final m = e.meta(id);
    switch (op) {
      case 0 || 1:
        final nova = metaAleatoria(id);
        log.add('salvarMeta ${_meta(nova)}');
        await e.salvarMeta(m == null ? nova : nova.comAtual(m.atual));
      case 2:
        if (m == null) continue;
        log.add('pausar $id ${!m.pausada}');
        await e.pausarMeta(m, !m.pausada);
      case 3:
        final linhas = [
          for (final (k, mid) in metas.take(r.nextInt(3) + 1).indexed)
            if (e.meta(mid) != null)
              LinhaPlano(
                id: 'j$k',
                planoId: 'p',
                tipo: TipoLinha.juntar,
                nome: 'Juntar $k',
                membroId: e.meta(mid)!.membroId ?? idCasa,
                categoria: categoriaInvestimento,
                valor: 0,
                inicio: e.mesInicial.somar(r.nextInt(2)),
                metaId: mid,
              ),
          if (r.nextBool())
            LinhaPlano(
              id: 'av',
              planoId: 'p',
              tipo: TipoLinha.juntar,
              nome: 'Avulso',
              membroId: idCasa,
              categoria: categoriaInvestimento,
              valor: (r.nextInt(10) + 1) * 1000,
              inicio: e.mesInicial,
            ),
        ];
        log.add('salvarPlano ${linhas.map((l) => '${l.id}:${l.metaId}')}');
        // Mudar o plano vale da folha aberta em diante: abre a de hoje.
        await e.irPara(e.mesInicial);
        await e.salvarPlano(const Plano(id: 'p', nome: 'P'), linhas);
      case 4 || 5:
        if (m == null) continue;
        final pend = e.aportesDa(m).where(e.podeResponderAporte).toList();
        if (pend.isEmpty) continue;
        final i = pend[r.nextInt(pend.length)];
        final confirmar = r.nextBool();
        log.add(
          '${confirmar ? 'confirmar' : 'pular'} $id ${i.competencia} ${i.valor}',
        );
        final antes = m.atual;
        if (confirmar) {
          await e.responderAportes(m, somar: [i]);
          expect(e.meta(id)!.atual, antes + i.valor, reason: log.join('\n'));
          // Confirmar de novo não soma de novo.
          await e.responderAportes(e.meta(id)!, somar: [i]);
          expect(e.meta(id)!.atual, antes + i.valor, reason: log.join('\n'));
        } else {
          await e.pularAporte(m, i);
          expect(e.meta(id)!.atual, antes, reason: log.join('\n'));
        }
      case 6:
        if (m == null) continue;
        final respondidos = [
          for (final i in e.itens)
            if (i.metaId == id &&
                i.aporte != EstadoAporte.pendente &&
                !i.excluido)
              i,
        ];
        if (respondidos.isEmpty) continue;
        final i = respondidos[r.nextInt(respondidos.length)];
        final antes = m.atual;
        log.add('desfazer $id ${i.competencia} ${i.aporte.name} ${i.valor}');
        await e.desfazerAporte(m, i);
        final esperado = i.aporte == EstadoAporte.somado
            ? max(0, antes - i.valor)
            : antes;
        expect(e.meta(id)!.atual, esperado, reason: log.join('\n'));
      case 7:
        if (m == null) continue;
        final v = (r.nextInt(10) + 1) * 500;
        log.add('avulso $id $v');
        await e.adicionarNaMeta(m, v);
        expect(e.meta(id)!.atual, m.atual + v, reason: log.join('\n'));
      case 8:
        // Abre o mês seguinte (folha nova).
        final alvo = e.mes.proxima();
        log.add('criarMes $alvo');
        await e.irPara(alvo);
        await e.criarMes();
      case 9:
        hoje = DateTime(hoje.year, hoje.month + 1, 15);
        log.add('passa o mês: hoje ${e.mesDeHoje}');
        await e.irPara(e.mesInicial);
      case 10:
        if (m == null || r.nextInt(3) != 0) continue;
        log.add('excluirMeta $id');
        await e.excluirMeta(m);
    }
    await _conferir(e, log);
  }
}

String _meta(Meta m) =>
    '${m.id} alvo=${m.alvo} atual=${m.atual} aporte=${m.aporte} '
    'prazo=${m.prazo} pausada=${m.pausada} dono=${m.membroId} '
    'fases=${m.fases.map((f) => '${f.inicio}+${f.meses}x${f.valor}')}';

Future<void> _conferir(AppEstado e, List<String> log) async {
  String por(String s) => '$s\n--- passos ---\n${log.join('\n')}';
  final itens = await e.itensRepo.dasLinhas(e.linhasPlano.map((l) => l.id));
  final meses = {for (final i in itens) i.competencia};
  for (final m in e.metas) {
    final desde = e.inicioDaPrevisao(m);
    // Aporte do mês nunca passa do que falta nem é negativo.
    for (var k = 0; k < 24; k++) {
      final v = aporteDoMes(m, desde.somar(k), desde: desde);
      expect(
        v,
        inInclusiveRange(0, max(0, m.alvo - m.atual)),
        reason: por(_meta(m)),
      );
      if (m.pausada) expect(v, 0, reason: por(_meta(m)));
    }
    // Com fases e data, o pedido até a data chega no alvo (sem passar um
    // mês de arredondamento) quando há meses depois da última fase.
    final fim = fimDasFases(m);
    final prazo = m.prazo;
    if (!m.pausada &&
        fim != null &&
        prazo != null &&
        fim.compareTo(prazo) < 0 &&
        desde.compareTo(prazo) <= 0) {
      var soma = 0;
      for (var c = desde; c.compareTo(prazo) <= 0; c = c.proxima()) {
        soma += aporteDoMes(m, c, desde: desde);
      }
      final falta = max(0, m.alvo - m.atual);
      final pedidoFixo = [
        for (var c = desde; c.compareTo(prazo) <= 0; c = c.proxima())
          if (c.compareTo(fim) <= 0) aporteDoMes(m, c, desde: desde),
      ].fold(0, (a, b) => a + b);
      if (pedidoFixo < falta) {
        expect(
          soma,
          greaterThanOrEqualTo(falta),
          reason: por('não chega: ${_meta(m)} soma=$soma'),
        );
      }
    }
    // Pausada ou sem pedido no mês: nada a confirmar fora de plano.
    if (!e.deUmPlano(m) && aporteDoMes(m, e.mesDeHoje, desde: desde) == 0) {
      expect(
        e.aportesDa(m).where(eAporteDoMes),
        isEmpty,
        reason: por('aporte do mês com pedido zero: ${_meta(m)}'),
      );
    }
  }
  // Itens de plano: um por linha e mês; pendente segue a linha.
  final abertoDesde = e.mesInicial;
  for (final l in e.linhasPlano) {
    for (final c in meses) {
      final doMes = [
        for (final i in itens)
          if (i.linhaPlanoId == l.id && i.competencia == c && !i.excluido) i,
      ];
      expect(
        doMes.length,
        lessThanOrEqualTo(1),
        reason: por('duplicado ${l.id} $c'),
      );
      if (c.compareTo(abertoDesde) < 0) continue;
      final previsto = previstoNoMes(l, c, meta: e.metaDaLinha(l));
      for (final i in doMes) {
        if (i.pago || i.aporte != EstadoAporte.pendente) continue;
        expect(
          i.valor,
          previsto,
          reason: por(
            '${l.id} $c: item ${i.valor}, linha pede $previsto, meta ${e.meta(l.metaId) == null ? '-' : _meta(e.meta(l.metaId)!)}',
          ),
        );
        expect(i.metaId, l.metaId, reason: por('meta do item ${l.id} $c'));
      }
      if (previsto != null && doMes.isEmpty && await e.cadastros.mesExiste(c)) {
        final respondido = itens.any(
          (i) =>
              i.linhaPlanoId == l.id &&
              i.competencia == c &&
              i.excluido &&
              i.aporte != EstadoAporte.pendente,
        );
        if (!respondido) {
          fail(por('${l.id} $c: linha pede $previsto e não há item'));
        }
      }
    }
  }
}
