import 'package:flutter/services.dart';

/// Uma pasta escolhida pelo usuário (Android: acesso guardado à pasta).
typedef Pasta = ({String uri, String nome});

abstract interface class PastaDeBackup {
  /// Abre o seletor de pastas; null se cancelar.
  Future<Pasta?> escolher();
  Future<void> gravar(String uri, String nome, Uint8List bytes);
  Future<List<String>> listar(String uri);
  Future<void> apagar(String uri, String nome);

  /// Devolve o acesso guardado à pasta.
  Future<void> liberar(String uri);
}

class PastaDoAparelho implements PastaDeBackup {
  const PastaDoAparelho();

  static const _canal = MethodChannel('cota/pasta');

  @override
  Future<Pasta?> escolher() async {
    final r = await _canal.invokeMapMethod<String, String>('escolher');
    final uri = r?['uri'];
    if (uri == null) return null;
    return (uri: uri, nome: r?['nome'] ?? 'Pasta');
  }

  @override
  Future<void> gravar(String uri, String nome, Uint8List bytes) =>
      _canal.invokeMethod('gravar', {'uri': uri, 'nome': nome, 'bytes': bytes});

  @override
  Future<List<String>> listar(String uri) async =>
      await _canal.invokeListMethod<String>('listar', {'uri': uri}) ?? [];

  @override
  Future<void> apagar(String uri, String nome) =>
      _canal.invokeMethod('apagar', {'uri': uri, 'nome': nome});

  @override
  Future<void> liberar(String uri) =>
      _canal.invokeMethod('liberar', {'uri': uri});
}
