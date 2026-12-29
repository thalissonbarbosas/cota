import 'package:cota/domain/atualizacao.dart';
import 'package:flutter_test/flutter_test.dart';

final _sha = 'ab' * 32;
const _url =
    'https://github.com/thalissonbarbosas/cota/releases/download/alpha-10/cota-0.10.0-alpha-arm64.apk';

Map<String, Object?> json({Object? url = _url, Object? sha, Object? codigo}) =>
    {
      'versionCode': codigo ?? 2010,
      'versionName': '0.10.0-alpha',
      'url': url,
      'sha256': sha ?? _sha,
      'notas': '## Cartões',
    };

void main() {
  group('manifesto', () {
    test('lê o latest.json do CI', () {
      final m = Manifesto.deJson(json())!;
      expect(m.versionCode, 2010);
      expect(m.versionName, '0.10.0-alpha');
      expect(m.url.host, 'github.com');
      expect(m.notas, '## Cartões');
    });

    test('recusa link de fora do cota', () {
      for (final url in [
        'http://github.com/thalissonbarbosas/cota/releases/download/a/b.apk',
        'https://github.com/outro/cota/releases/download/a/b.apk',
        'https://evil.com/thalissonbarbosas/cota/releases/download/a/b.apk',
        'https://github.com/thalissonbarbosas/cota/releases/download/../../x.apk',
        'https://github.com/thalissonbarbosas/cota/releases/download/%2e%2e/%2e%2e/%2e%2e/%2E%2E/evil/repo/releases/download/x/a.apk',
        'https://github.com:444/thalissonbarbosas/cota/releases/download/a/b.apk',
        'https://x@github.com/thalissonbarbosas/cota/releases/download/a/b.apk',
        'https://github.com/thalissonbarbosas/cota/releases/download/a/b.apk?x=1',
        'https://github.com/thalissonbarbosas/cota/releases/download/a/b.zip',
        'https://github.com/thalissonbarbosas/cota/releases/download/a/b/c.apk',
        'https://github.com/thalissonbarbosas/cota/releases/download/a%2F..%2F..%2Fx/c.apk',
        'https://github.com/thalissonbarbosas/cota/releases/download/a%5C..%5Cx/c.apk',
        42,
      ]) {
        expect(Manifesto.deJson(json(url: url)), isNull, reason: '$url');
      }
    });

    test('recusa sha256 inválido, versão inválida ou formato errado', () {
      expect(Manifesto.deJson(json(sha: 'AB' * 32)), isNull);
      expect(Manifesto.deJson(json(sha: 'ab')), isNull);
      expect(Manifesto.deJson(json(codigo: '2010')), isNull);
      expect(Manifesto.deJson(json(codigo: 0)), isNull);
      expect(Manifesto.deJson([1, 2]), isNull);
    });

    test('sem notas, fica vazio', () {
      expect(Manifesto.deJson(json()..remove('notas'))!.notas, '');
    });
  });

  test('aviso só para versão maior e não dispensada', () {
    final m = Manifesto.deJson(json())!;
    expect(mostrarVersaoNova(instalada: 2009, manifesto: m), isTrue);
    expect(mostrarVersaoNova(instalada: 2010, manifesto: m), isFalse);
    expect(mostrarVersaoNova(instalada: 2011, manifesto: m), isFalse);
    expect(
      mostrarVersaoNova(instalada: 2009, manifesto: m, dispensada: 2010),
      isFalse,
    );
    expect(
      mostrarVersaoNova(instalada: 2009, manifesto: m, dispensada: 2009),
      isTrue,
    );
  });

  test('procura no máximo uma vez por dia', () {
    final ontem = DateTime(2027, 1, 4, 10);
    expect(hojeProcura(null, DateTime(2027, 1, 5)), isTrue);
    expect(hojeProcura(ontem, DateTime(2027, 1, 5, 9)), isFalse);
    expect(hojeProcura(ontem, DateTime(2027, 1, 5, 10)), isTrue);
    expect(hojeProcura(ontem, DateTime(2027, 1, 3)), isTrue);
  });
}
