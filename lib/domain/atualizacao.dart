/// O `latest.json` publicado no cota.
class Manifesto {
  const Manifesto({
    required this.versionCode,
    required this.versionName,
    required this.url,
    required this.sha256,
    this.notas = '',
  });

  final int versionCode;
  final String versionName;
  final Uri url;
  final String sha256;
  final String notas;

  static const _caminho = [
    'thalissonbarbosas',
    'cota',
    'releases',
    'download',
  ];

  /// Só `https://github.com/thalissonbarbosas/cota/releases/download/<tag>/<arquivo>.apk`,
  /// sem segmentos de pasta acima.
  static Uri? _link(Object? url) {
    if (url is! String) return null;
    final u = Uri.tryParse(url);
    if (u == null ||
        u.scheme != 'https' ||
        u.host != 'github.com' ||
        u.hasPort ||
        u.userInfo.isNotEmpty ||
        u.hasQuery ||
        u.hasFragment) {
      return null;
    }
    final s = u.pathSegments;
    final valido = RegExp(r'^[A-Za-z0-9._-]+$');
    if (s.length != 6 ||
        s.any((x) => !valido.hasMatch(x) || x == '.' || x == '..')) {
      return null;
    }
    for (var i = 0; i < _caminho.length; i++) {
      if (s[i] != _caminho[i]) return null;
    }
    return s.last.endsWith('.apk') ? u : null;
  }

  /// Null quando falta campo, o link não é do cota ou o sha256 não
  /// tem 64 dígitos hexadecimais.
  static Manifesto? deJson(Object? json) {
    if (json is! Map) return null;
    final codigo = json['versionCode'];
    final nome = json['versionName'];
    final url = json['url'];
    final sha = json['sha256'];
    final notas = json['notas'];
    if (codigo is! int || codigo <= 0 || nome is! String || nome.isEmpty) {
      return null;
    }
    final link = _link(url);
    if (link == null) return null;
    if (sha is! String || !RegExp(r'^[0-9a-f]{64}$').hasMatch(sha)) {
      return null;
    }
    return Manifesto(
      versionCode: codigo,
      versionName: nome,
      url: link,
      sha256: sha,
      notas: notas is String ? notas : '',
    );
  }
}

/// Se o aviso de versão nova aparece: só para uma versão maior que a
/// instalada e que a pessoa não dispensou.
bool mostrarVersaoNova({
  required int instalada,
  required Manifesto manifesto,
  int? dispensada,
}) => manifesto.versionCode > instalada && manifesto.versionCode != dispensada;

/// Procura de novo só depois de um dia, ou se o relógio voltou.
bool hojeProcura(DateTime? ultima, DateTime agora) =>
    ultima == null ||
    agora.isBefore(ultima) ||
    agora.difference(ultima) >= const Duration(days: 1);
