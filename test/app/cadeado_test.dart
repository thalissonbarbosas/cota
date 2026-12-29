import 'package:cota/app/seguranca/cadeado.dart';
import 'package:flutter_test/flutter_test.dart';

import 'apoio.dart';

class RelogioFalso implements Relogio {
  var ms = 0;
  var boot = 1;

  void passar(Duration d) => ms += d.inMilliseconds;

  @override
  Future<Instante> agora() async => (ms: ms, boot: boot);
}

void main() {
  late CofreFalso cofre;
  late BiometriaFalsa bio;
  late RelogioFalso rel;
  late Cadeado c;

  Cadeado novo() => Cadeado(cofre: cofre, biometria: bio, relogio: rel);

  Future<void> errarCinco() async {
    for (var i = 0; i < 5; i++) {
      await c.abrirComPin('0000');
    }
  }

  setUp(() async {
    cofre = CofreFalso();
    bio = BiometriaFalsa();
    rel = RelogioFalso();
    c = novo();
    await c.iniciar();
  });

  test(
    'o PIN não é guardado em texto e abre o app depois de reabrir',
    () async {
      await c.criarPin('1234');
      expect(cofre.dados['pin'], isNot(contains('1234')));
      final reaberto = novo();
      await reaberto.iniciar();
      expect(reaberto.bloqueado, isTrue);
      expect(await reaberto.abrirComPin('0000'), isFalse);
      expect(await reaberto.abrirComPin('1234'), isTrue);
      expect(reaberto.bloqueado, isFalse);
    },
  );

  test(
    'bloqueia só depois de 1 minuto fora, escondido enquanto confere',
    () async {
      await c.criarPin('1234');
      c.saiu();
      rel.passar(const Duration(seconds: 59));
      final volta = c.voltou();
      expect(c.verificando, isTrue);
      await volta;
      expect([c.bloqueado, c.verificando], [false, false]);
      c.saiu();
      rel.passar(const Duration(seconds: 60));
      await c.voltou();
      expect(c.bloqueado, isTrue);
    },
  );

  test('religar o aparelho bloqueia', () async {
    await c.criarPin('1234');
    c.saiu();
    rel
      ..boot = 2
      ..ms = 0;
    await c.voltou();
    expect(c.bloqueado, isTrue);
  });

  test('cinco erros fazem esperar, mesmo com o PIN certo', () async {
    await c.criarPin('1234');
    await errarCinco();
    expect(await c.abrirComPin('1234'), isFalse);
    rel.passar(const Duration(seconds: 31));
    expect(await c.abrirComPin('1234'), isTrue);
  });

  test('a espera conta com o app fechado e o aparelho dormindo', () async {
    await c.criarPin('1234');
    await errarCinco();
    rel.passar(const Duration(seconds: 31));
    final outro = novo();
    await outro.iniciar();
    expect(await outro.abrirComPin('1234'), isTrue);
  });

  test('depois de religar, a espera recomeça cheia', () async {
    await c.criarPin('1234');
    await errarCinco();
    rel
      ..boot = 2
      ..ms = 999999;
    expect(await c.espera(), const Duration(seconds: 30));
    expect(await c.abrirComPin('1234'), isFalse);
  });

  test('vindo da versão antiga com 5 erros, a espera é cheia', () async {
    await c.criarPin('1234');
    await cofre.gravar('falhas', '5');
    expect(await c.abrirComPin('1234'), isFalse);
    rel.passar(const Duration(seconds: 31));
    expect(await c.abrirComPin('1234'), isTrue);
  });

  test('biometria só abre quando ligada e aceita', () async {
    await c.criarPin('1234');
    c.bloqueado = true;
    bio.passa = true;
    await c.abrirComBiometria();
    expect(c.bloqueado, isTrue);
    await c.ligarBiometria(true);
    await c.abrirComBiometria();
    expect(c.bloqueado, isFalse);
  });
}
