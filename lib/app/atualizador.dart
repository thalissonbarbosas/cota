import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../domain/atualizacao.dart';

/// Falha ao baixar ou instalar, com a mensagem para a pessoa.
class ErroDeAtualizacao implements Exception {
  const ErroDeAtualizacao(this.mensagem);
  final String mensagem;
  @override
  String toString() => mensagem;
}

/// A única saída de rede do app: ler o manifesto e baixar o APK do
/// cota. Trocável nos testes.
abstract interface class Atualizador {
  Future<int> versaoInstalada();

  /// Null sem internet ou com manifesto inválido.
  Future<Manifesto?> buscar();

  /// Baixa, confere o sha256 e abre o instalador do Android.
  Future<void> instalar(Manifesto m, void Function(double) progresso);
}

const _limiteDoManifesto = 64 * 1024;
const limiteDoApk = 150 * 1024 * 1024;

/// Grava [dados] em [destino] somando o sha256 no caminho; apaga o arquivo e
/// falha se passar de [limite] bytes ou se a soma não for [sha256].
Future<void> gravarConferindo(
  Stream<List<int>> dados,
  File destino,
  String sha256, {
  int limite = limiteDoApk,
  int total = -1,
  void Function(double)? progresso,
}) async {
  final soma = Sha256().newHashSink();
  final saida = destino.openWrite();
  var recebido = 0;
  var grande = false;
  try {
    await for (final parte in dados) {
      recebido += parte.length;
      if (recebido > limite) {
        grande = true;
        break;
      }
      soma.add(parte);
      saida.add(parte);
      if (total > 0) progresso?.call(recebido / total);
    }
  } on Object {
    await saida.close();
    if (await destino.exists()) await destino.delete();
    rethrow;
  }
  await saida.close();
  soma.close();
  final hex = (await soma.hash()).bytes
      .map((b) => b.toRadixString(16).padLeft(2, '0'))
      .join();
  if (grande || hex != sha256) {
    await destino.delete();
    throw const ErroDeAtualizacao(
      'O arquivo baixado não confere. Tente de novo.',
    );
  }
}

class AtualizadorDoAparelho implements Atualizador {
  const AtualizadorDoAparelho();

  static const _canal = MethodChannel('cota/atualizacao');
  static final _manifesto = Uri.parse(
    'https://github.com/thalissonbarbosas/cota/releases/latest/download/latest.json',
  );

  @override
  Future<int> versaoInstalada() async =>
      await _canal.invokeMethod<int>('versao') ?? 0;

  HttpClient _cliente() => HttpClient()
    ..connectionTimeout = const Duration(seconds: 10)
    ..userAgent = 'Cota';

  @override
  Future<Manifesto?> buscar() async {
    final cliente = _cliente();
    try {
      final r = await (await cliente.getUrl(
        _manifesto,
      )).close().timeout(const Duration(seconds: 15));
      if (r.statusCode != 200 || r.contentLength > _limiteDoManifesto) {
        return null;
      }
      final bytes = BytesBuilder(copy: false);
      await for (final parte in r.timeout(const Duration(seconds: 15))) {
        bytes.add(parte);
        if (bytes.length > _limiteDoManifesto) return null;
      }
      return Manifesto.deJson(jsonDecode(utf8.decode(bytes.takeBytes())));
    } on Exception catch (e) {
      debugPrint('Atualização: ${e.runtimeType}');
      return null;
    } finally {
      cliente.close(force: true);
    }
  }

  @override
  Future<void> instalar(Manifesto m, void Function(double) progresso) async {
    final arquivo = await _baixar(m, progresso);
    if (await _canal.invokeMethod<bool>('podeInstalar') != true) {
      await _canal.invokeMethod<void>('pedirPermissao');
      throw const ErroDeAtualizacao(
        'Permita que o Cota instale apps e toque de novo em Baixar e instalar.',
      );
    }
    try {
      await _canal.invokeMethod<void>('instalar', {
        'caminho': arquivo.path,
        'versao': m.versionCode,
      });
    } on PlatformException catch (e) {
      debugPrint('Atualização: ${e.code}');
      throw ErroDeAtualizacao(
        e.code == 'assinatura'
            ? 'Este arquivo não é uma versão do Cota. A instalação foi cancelada.'
            : 'Não consegui abrir o instalador. Tente de novo.',
      );
    }
  }

  Future<File> _baixar(Manifesto m, void Function(double) progresso) async {
    final pasta = Directory(
      p.join((await getTemporaryDirectory()).path, 'atualizacao'),
    );
    if (await pasta.exists()) await pasta.delete(recursive: true);
    await pasta.create();
    final arquivo = File(p.join(pasta.path, 'cota.apk'));
    final cliente = _cliente();
    try {
      final r = await (await cliente.getUrl(
        m.url,
      )).close().timeout(const Duration(seconds: 30));
      if (r.statusCode != 200 || r.contentLength > limiteDoApk) {
        throw const ErroDeAtualizacao('O download falhou. Tente de novo.');
      }
      await gravarConferindo(
        r.timeout(const Duration(seconds: 30)),
        arquivo,
        m.sha256,
        total: r.contentLength,
        progresso: progresso,
      ).timeout(const Duration(minutes: 10));
      return arquivo;
    } on ErroDeAtualizacao {
      rethrow;
    } on Exception catch (e) {
      debugPrint('Atualização: ${e.runtimeType}');
      throw const ErroDeAtualizacao(
        'Não consegui baixar. Confira a internet e tente de novo.',
      );
    } finally {
      cliente.close(force: true);
    }
  }
}
