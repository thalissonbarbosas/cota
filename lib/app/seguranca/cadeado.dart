import 'dart:convert';
import 'dart:isolate';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

/// Guarda segredos no armazenamento seguro do aparelho.
abstract interface class Cofre {
  Future<String?> ler(String chave);
  Future<void> gravar(String chave, String valor);
}

class CofreDoAparelho implements Cofre {
  const CofreDoAparelho();

  static const _cofre = FlutterSecureStorage(
    aOptions: AndroidOptions(resetOnError: false),
  );

  @override
  Future<String?> ler(String chave) => _cofre.read(key: chave);

  @override
  Future<void> gravar(String chave, String valor) =>
      _cofre.write(key: chave, value: valor);
}

/// Um instante do relógio do sistema que conta o tempo dormindo e que mudar
/// a hora não mexe; [boot] muda a cada vez que o aparelho liga.
typedef Instante = ({int ms, int boot});

abstract interface class Relogio {
  Future<Instante> agora();
}

class RelogioDoAparelho implements Relogio {
  const RelogioDoAparelho();

  static const _canal = MethodChannel('cota/relogio');
  static final _cronometro = Stopwatch()..start();

  @override
  Future<Instante> agora() async {
    try {
      final m = await _canal.invokeMapMethod<String, int>('agora');
      return (ms: m!['ms']!, boot: m['boot']!);
    } on MissingPluginException {
      // Fora do Android (testes, desktop): só o tempo deste processo.
      return (ms: _cronometro.elapsedMilliseconds, boot: -1);
    }
  }
}

abstract interface class Biometria {
  Future<bool> disponivel();
  Future<bool> autenticar();
}

class BiometriaDoAparelho implements Biometria {
  final _auth = LocalAuthentication();

  @override
  Future<bool> disponivel() async {
    try {
      return await _auth.canCheckBiometrics &&
          (await _auth.getAvailableBiometrics()).isNotEmpty;
    } on Exception catch (e) {
      debugPrint('Biometria indisponível: $e');
      return false;
    }
  }

  @override
  Future<bool> autenticar() async {
    try {
      return await _auth.authenticate(
        localizedReason: 'Desbloquear o Cota',
        biometricOnly: true,
      );
    } on Exception catch (e) {
      debugPrint('Biometria falhou: $e');
      return false;
    }
  }
}

/// Bloqueio do app por PIN ou biometria.
class Cadeado extends ChangeNotifier {
  Cadeado({
    required this.cofre,
    required this.biometria,
    this.relogio = const RelogioDoAparelho(),
  });

  final Cofre cofre;
  final Biometria biometria;
  final Relogio relogio;

  static const limite = Duration(minutes: 1);
  static const tentativasLivres = 5;

  bool temPin = false;
  bool bloqueado = true;
  bool biometriaLigada = false;
  Future<Instante>? _saiuEm;

  /// Conferindo, ao voltar, quanto tempo ficou fora: o app fica escondido.
  bool verificando = false;
  bool _autenticando = false;
  bool _conferindo = false;

  Future<void> iniciar() async {
    temPin = await cofre.ler('pin') != null;
    biometriaLigada = await cofre.ler('biometria') == '1';
    bloqueado = temPin;
    notifyListeners();
  }

  Future<void> criarPin(String pin) async {
    final sal = SecretKeyData.random(length: 16).bytes;
    final hash = await _hash(pin, sal);
    await cofre.gravar('pin', '${base64Encode(sal)}:$hash');
    await cofre.gravar('falhas', '0');
    temPin = true;
    bloqueado = false;
    notifyListeners();
  }

  /// Quanto falta para poder tentar de novo, pelo relógio do sistema. Sem
  /// prazo gravado (versão antiga) ou depois de religar, a espera é cheia.
  Future<Duration> espera() async {
    final falhas = int.parse(await cofre.ler('falhas') ?? '0');
    if (falhas < tentativasLivres) return Duration.zero;
    final cheia = _esperaCheia(falhas);
    final r = await relogio.agora();
    final ate = int.tryParse(await cofre.ler('espera.ate') ?? '');
    final boot = int.tryParse(await cofre.ler('espera.boot') ?? '');
    if (ate == null || boot != r.boot) {
      await _gravarPrazo(r, cheia);
      return cheia;
    }
    final resta = Duration(milliseconds: ate - r.ms);
    if (resta <= Duration.zero) return Duration.zero;
    return resta > cheia ? cheia : resta;
  }

  static Duration _esperaCheia(int falhas) =>
      Duration(seconds: 30 * (1 << (falhas - tentativasLivres).clamp(0, 6)));

  Future<void> _gravarPrazo(Instante r, Duration espera) async {
    await cofre.gravar('espera.ate', '${r.ms + espera.inMilliseconds}');
    await cofre.gravar('espera.boot', '${r.boot}');
  }

  Future<bool> conferirPin(String pin) async {
    if (_conferindo) return false;
    _conferindo = true;
    try {
      return await _conferir(pin);
    } finally {
      _conferindo = false;
    }
  }

  Future<bool> _conferir(String pin) async {
    if (await espera() > Duration.zero) return false;
    final guardado = (await cofre.ler('pin'))?.split(':');
    if (guardado == null) return false;
    final certo = await _hash(pin, base64Decode(guardado[0])) == guardado[1];
    if (!certo) {
      final falhas = int.parse(await cofre.ler('falhas') ?? '0') + 1;
      await cofre.gravar('falhas', '$falhas');
      if (falhas >= tentativasLivres) {
        await _gravarPrazo(await relogio.agora(), _esperaCheia(falhas));
      }
      return false;
    }
    await cofre.gravar('falhas', '0');
    return true;
  }

  /// O que dizer depois de um PIN recusado.
  Future<String> avisoDeErro() async {
    final resta = await espera();
    return resta > Duration.zero
        ? 'Muitas tentativas. Espere ${resta.inSeconds + 1} s.'
        : 'PIN errado.';
  }

  Future<bool> abrirComPin(String pin) async {
    if (!await conferirPin(pin)) return false;
    _abrir();
    return true;
  }

  Future<void> abrirComBiometria() async {
    if (!biometriaLigada || _autenticando) return;
    _autenticando = true;
    try {
      if (await biometria.autenticar()) _abrir();
    } finally {
      _autenticando = false;
      _saiuEm = null;
    }
  }

  Future<void> ligarBiometria(bool ligar) async {
    await cofre.gravar('biometria', ligar ? '1' : '0');
    biometriaLigada = ligar;
    notifyListeners();
  }

  void saiu() {
    if (!_autenticando) _saiuEm ??= relogio.agora();
  }

  /// Bloqueia depois de [limite] fora, ou se o aparelho religou.
  Future<void> voltou() async {
    final saiu = _saiuEm;
    _saiuEm = null;
    if (saiu == null || !temPin || bloqueado) return;
    verificando = true;
    notifyListeners();
    try {
      final antes = await saiu;
      final agora = await relogio.agora();
      if (agora.boot != antes.boot ||
          agora.ms - antes.ms >= limite.inMilliseconds) {
        bloqueado = true;
      }
    } finally {
      verificando = false;
      notifyListeners();
    }
  }

  void _abrir() {
    bloqueado = false;
    notifyListeners();
  }

  static Future<String> _hash(String pin, List<int> sal) =>
      Isolate.run(() async {
        final chave = await Pbkdf2.hmacSha256(
          iterations: 50000,
          bits: 256,
        ).deriveKeyFromPassword(password: pin, nonce: sal);
        return base64Encode(await chave.extractBytes());
      });
}
