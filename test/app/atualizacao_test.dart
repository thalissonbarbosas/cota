import 'dart:convert';
import 'dart:io';

import 'package:cota/app/atualizador.dart';
import 'package:cota/app/seguranca/cadeado.dart';
import 'package:cota/data/banco.dart';
import 'package:cota/app/estado.dart';
import 'package:cota/domain/atualizacao.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'apoio.dart';

final dez = Manifesto(
  versionCode: 2010,
  versionName: '0.10.0-alpha',
  url: Uri.parse(
    'https://github.com/thalissonbarbosas/cota/releases/download/alpha-10/cota.apk',
  ),
  sha256: 'ab' * 32,
  notas: '## Cartões\n- **Novo** visual\n\nTexto solto',
);

void main() {
  late AppEstado e;
  late AtualizadorFalso a;

  Future<void> preparar() async {
    e = await novoEstado();
    a = e.atualizador as AtualizadorFalso;
  }

  group('flavor play', () {
    test('não procura, não avisa e não chama o Atualizador', () async {
      sqfliteFfiInit();
      final db = await abrirBanco(
        inMemoryDatabasePath,
        fabrica: databaseFactoryFfiNoIsolate,
      );
      final falso = AtualizadorFalso()..manifesto = dez;
      final p = AppEstado(
        db,
        agora: () => DateTime(2027, 1, 5),
        arquivos: ArquivosFalsos(),
        atualizador: falso,
        pasta: PastaFalsa(),
        cadeado: Cadeado(cofre: CofreFalso(), biometria: BiometriaFalsa()),
        comAtualizador: false,
      );
      await p.iniciar();
      final r = await p.procurarAtualizacao(forcar: true);
      expect(r.leu, isFalse);
      expect(p.versaoNova, isNull);
      expect(falso.buscas, 0);
    });
  });

  group('estado', () {
    setUp(() async {
      await preparar();
    });

    test(
      'ao abrir procura uma vez; sem internet só tenta no outro dia',
      () async {
        expect(a.buscas, 1);
        expect(e.versaoNova, isNull);
        expect(await e.cadastros.config('atualizacao.ultima'), isNotNull);
        await e.procurarAtualizacao();
        expect(a.buscas, 1);
      },
    );

    test('versão maior aparece; no mesmo dia não procura de novo', () async {
      a.manifesto = dez;
      final r = await e.procurarAtualizacao(forcar: true);
      expect(r.leu, isTrue);
      expect(r.nova, dez);
      expect(e.versaoNova, dez);
      await e.procurarAtualizacao();
      expect(a.buscas, 2);
      await e.procurarAtualizacao(forcar: true);
      expect(a.buscas, 3);
    });

    test('mesma versão: leu e não avisa', () async {
      a
        ..manifesto = dez
        ..instalada = 2010;
      final r = await e.procurarAtualizacao(forcar: true);
      expect(r.leu, isTrue);
      expect(r.nova, isNull);
      expect(e.versaoNova, isNull);
    });

    test('dispensar some com o aviso, mas a busca manual ainda acha', () async {
      a.manifesto = dez;
      await e.procurarAtualizacao(forcar: true);
      await e.dispensarVersaoNova();
      expect(e.versaoNova, isNull);
      final r = await e.procurarAtualizacao(forcar: true);
      expect(r.nova, dez);
      expect(e.versaoNova, isNull);
    });

    test('desligado não procura sozinho', () async {
      a.manifesto = dez;
      await e.mudarProcurarAtualizacoes(false);
      expect(e.procurarAtualizacoes, isFalse);
      await e.cadastros.gravarConfig('atualizacao.ultima', '2020-01-01');
      expect((await e.procurarAtualizacao()).leu, isFalse);
      expect(a.buscas, 1);
    });
  });

  group('telas', () {
    testWidgets('aviso no Mês abre as notas e instala', (t) async {
      await t.runAsync(() async {
        await preparar();
        a.manifesto = dez;
        await e.procurarAtualizacao(forcar: true);
      });
      await abrir(t, e);
      expect(find.text('Versão 0.10.0-alpha disponível'), findsOneWidget);
      await tocar(t, find.text('Ver'));
      expect(find.text('Cartões'), findsWidgets);
      expect(find.text('Novo visual'), findsOneWidget);
      expect(find.text('Texto solto'), findsOneWidget);
      await tocar(t, find.byKey(const ValueKey('instalar')));
      expect(a.instalado, dez);
      expect(
        find.text('Siga o instalador do Android para terminar.'),
        findsOneWidget,
      );
    });

    testWidgets('erro na instalação aparece na tela', (t) async {
      await t.runAsync(() async {
        await preparar();
        a
          ..manifesto = dez
          ..erro = const ErroDeAtualizacao('O arquivo baixado não confere.');
        await e.procurarAtualizacao(forcar: true);
      });
      await abrir(t, e);
      await tocar(t, find.text('Ver'));
      await tocar(t, find.byKey(const ValueKey('instalar')));
      expect(find.text('O arquivo baixado não confere.'), findsOneWidget);
      expect(a.instalado, isNull);
    });

    testWidgets('dispensar tira a faixa', (t) async {
      await t.runAsync(() async {
        await preparar();
        a.manifesto = dez;
        await e.procurarAtualizacao(forcar: true);
      });
      await abrir(t, e);
      await tocar(t, find.byTooltip('Dispensar'));
      expect(find.byKey(const ValueKey('aviso-versao')), findsNothing);
    });

    testWidgets('desligar em Mais tira a faixa e para a busca', (t) async {
      await t.runAsync(() async {
        await preparar();
        a.manifesto = dez;
        await e.procurarAtualizacao(forcar: true);
      });
      await abrir(t, e);
      await tocar(t, find.text('Mais').last);
      final caixa = find.byKey(const ValueKey('procurar-atualizacoes'));
      await t.dragUntilVisible(
        caixa,
        find.byType(ListView).last,
        const Offset(0, -300),
      );
      await assentar(t);
      await tocar(t, caixa);
      expect(e.procurarAtualizacoes, isFalse);
      expect(e.versaoNova, isNull);
    });

    testWidgets('verificar em Mais: atualizado ou sem internet', (t) async {
      await t.runAsync(preparar);
      await abrir(t, e);
      await tocar(t, find.text('Mais').last);
      final verificar = find.text('Verificar atualização');
      await t.dragUntilVisible(
        verificar,
        find.byType(ListView).last,
        const Offset(0, -300),
      );
      await assentar(t);
      await tocar(t, verificar);
      expect(
        find.text('Não consegui ver a versão. Confira a internet.'),
        findsOneWidget,
      );
      a
        ..manifesto = dez
        ..instalada = 2010;
      await tocar(t, verificar);
      expect(find.text('Você está na versão mais recente.'), findsOneWidget);
    });
  });

  group('download conferido', () {
    late Directory pasta;
    setUp(() => pasta = Directory.systemTemp.createTempSync('cota-apk'));
    tearDown(() => pasta.deleteSync(recursive: true));

    // sha256 de "cota", de printf cota | shasum -a 256.
    const shaDeCota =
        '1bd03586a8a5230f79797ca253bb5b08059fc465a7562528fe590234facb33ba';

    test('soma errada apaga o arquivo e falha', () async {
      final f = File('${pasta.path}/x.apk');
      await expectLater(
        gravarConferindo(Stream.value(utf8.encode('cota')), f, 'ab' * 32),
        throwsA(isA<ErroDeAtualizacao>()),
      );
      expect(f.existsSync(), isFalse);
    });

    test('maior que o limite apaga e falha', () async {
      final f = File('${pasta.path}/x.apk');
      await expectLater(
        gravarConferindo(
          Stream.fromIterable([utf8.encode('co'), utf8.encode('ta')]),
          f,
          shaDeCota,
          limite: 3,
        ),
        throwsA(isA<ErroDeAtualizacao>()),
      );
      expect(f.existsSync(), isFalse);
    });

    test('erro no meio do download apaga o pedaço', () async {
      final f = File('${pasta.path}/x.apk');
      Stream<List<int>> dados() async* {
        yield utf8.encode('co');
        throw const SocketException('caiu');
      }

      await expectLater(
        gravarConferindo(dados(), f, 'ab' * 32),
        throwsA(isA<SocketException>()),
      );
      expect(f.existsSync(), isFalse);
    });

    test('soma certa grava e avisa o progresso', () async {
      final f = File('${pasta.path}/x.apk');
      final passos = <double>[];
      await gravarConferindo(
        Stream.fromIterable([utf8.encode('co'), utf8.encode('ta')]),
        f,
        shaDeCota,
        total: 4,
        progresso: passos.add,
      );
      expect(f.readAsStringSync(), 'cota');
      expect(passos, [.5, 1]);
    });
  });
}
