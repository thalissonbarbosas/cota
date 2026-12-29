import 'dart:convert';
import 'dart:developer';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:sqflite/sqflite.dart';

import '../domain/calculos.dart';
import '../domain/modelos.dart';
import 'banco.dart';
import 'cadastros_repositorio.dart';
import 'itens_repositorio.dart';
import 'planos_repositorio.dart';

class BackupInvalido implements Exception {
  const BackupInvalido(this.motivo);

  final String motivo;

  @override
  String toString() => motivo;
}

/// Tabelas do backup, na ordem em que podem ser gravadas.
const tabelasDoBackup = [
  'membros', 'cartoes', 'categorias', 'itens', 'receitas', 'cotas', //
  'metas',
  'fases_meta',
  'aportes_metas',
  'config',
  'meses',
  'faturas',
  'planos',
  'linhas_plano',
];

const _magico = [0x46, 0x49, 0x4E, 0x42, 0x31]; // FINB1
const _tamanhoSal = 16;
const _tamanhoNonce = 12;
const _tamanhoMac = 16;
const _inicioSal = 5 + 4;
const _inicioNonce = _inicioSal + _tamanhoSal;
const _inicio = _inicioNonce + _tamanhoNonce;
const _iteracoes = 210000;
const _maximoIteracoes = 2000000;

Future<Uint8List> criarBackup(
  Database db,
  String senha, {
  int versao = versaoDoBanco,
  List<String> tabelas = tabelasDoBackup,
}) async {
  final dados = await db.transaction(
    (t) async => {
      'versao': versao,
      'tabelas': {for (final nome in tabelas) nome: await t.query(nome)},
    },
  );
  final texto = utf8.encode(jsonEncode(dados));
  return Isolate.run(() => _cifrar(texto, senha));
}

/// Troca todos os dados do app pelos do backup, tudo ou nada.
Future<void> restaurarBackup(Database db, List<int> bytes, String senha) async {
  final texto = await Isolate.run(() => _decifrar(bytes, senha));
  try {
    final dados = jsonDecode(utf8.decode(texto)) as Map<String, dynamic>;
    if ((dados['versao'] as int) > versaoDoBanco) {
      throw const BackupInvalido(
        'Este backup é de uma versão mais nova do app.',
      );
    }
    final tabelas = dados['tabelas'] as Map<String, dynamic>;
    await db.transaction((t) async {
      for (final nome in tabelasDoBackup.reversed) {
        await t.delete(nome);
      }
      for (final nome in tabelasDoBackup) {
        final colunas = {
          for (final c in await t.rawQuery('PRAGMA table_info($nome)'))
            c['name']! as String,
        };
        final antigaSemPlanos =
            (dados['versao'] as int) < 12 &&
                (nome == 'planos' || nome == 'linhas_plano') ||
            (dados['versao'] as int) < 13 && nome == 'aportes_metas' ||
            (dados['versao'] as int) < 18 && nome == 'fases_meta';
        for (final linha
            in (tabelas[nome] as List?) ??
                (antigaSemPlanos ? const [] : tabelas[nome] as List)) {
          final valores = (linha as Map).cast<String, Object?>();
          if (!colunas.containsAll(valores.keys)) {
            throw const BackupInvalido('O backup tem campos desconhecidos.');
          }
          await t.insert(nome, valores);
        }
      }
      if ((dados['versao'] as int) < 13) await aporteFixoDasMetas(t);
      if ((dados['versao'] as int) < 8) {
        await marcarFaturasPagas(t);
        await tirarRestosDeFatura(t);
      }
      for (final v in [6, 7, 9]) {
        if ((dados['versao'] as int) < v) await trocarCoresPadrao(t, v);
      }
      await _conferir(t);
    });
  } on BackupInvalido {
    rethrow;
  } catch (e) {
    log('Backup ilegível: ${e.runtimeType}');
    throw const BackupInvalido('O conteúdo do backup não é válido.');
  }
}

/// Lê tudo como o app lê; qualquer erro aqui desfaz a restauração.
Future<void> _conferir(DatabaseExecutor t) async {
  final c = CadastrosRepositorio(t);
  final tipos = {for (final m in await c.membros()) m.tipo};
  if (!tipos.containsAll(TipoMembro.values)) {
    throw const BackupInvalido('O backup não tem os membros.');
  }
  await c.categorias();
  await c.cartoes();
  for (final m in await c.metas()) {
    if (m.fases.any((f) => f.meses < 1 || f.meses > 600 || f.valor < 0)) {
      throw const FormatException('fase');
    }
  }
  final planos = {for (final p in await PlanosRepositorio(t).planos()) p.id};
  for (final l in await PlanosRepositorio(t).linhas()) {
    if (!planos.contains(l.planoId)) throw const FormatException('linha');
  }
  for (final l in await t.query('meses')) {
    final mes = Competencia.daChave(l['competencia']! as String);
    if (mes.mes < 1 || mes.mes > 12) throw const FormatException('mês');
  }
  for (final l in await t.query('receitas')) {
    await c.receita(Competencia.daChave(l['competencia']! as String));
  }
  for (final l in await t.query('cotas')) {
    await c.cotas(Competencia.daChave(l['competencia']! as String));
  }
  for (final l in await t.query('faturas')) {
    l['total'] as int?;
    l['paga']! as int;
  }
  for (final l in await t.query('config')) {
    final valor = l['valor']! as String;
    if ((l['chave']! as String).startsWith('aporte:')) int.parse(valor);
  }
  for (final i in await ItensRepositorio(t).todos(comExcluidos: true)) {
    final pesos = i.divisao?.values ?? const <int>[];
    final pesosRuins =
        pesos.any((p) => p < 0 || p > pesoMaximo) ||
        (pesos.isNotEmpty && pesos.every((p) => p == 0));
    final p = i.parcela;
    if (pesosRuins || (p != null && (p.atual < 1 || p.atual > p.total))) {
      throw const FormatException('item');
    }
  }
}

Future<SecretKey> _chave(String senha, List<int> sal, int iteracoes) =>
    Pbkdf2.hmacSha256(
      iterations: iteracoes,
      bits: 256,
    ).deriveKeyFromPassword(password: senha, nonce: sal);

Future<Uint8List> _cifrar(List<int> texto, String senha) async {
  final sal = SecretKeyData.random(length: _tamanhoSal).bytes;
  final caixa = await AesGcm.with256bits().encrypt(
    texto,
    secretKey: await _chave(senha, sal, _iteracoes),
  );
  return Uint8List.fromList([
    ..._magico,
    for (var d = 24; d >= 0; d -= 8) (_iteracoes >> d) & 0xFF,
    ...sal,
    ...caixa.nonce,
    ...caixa.cipherText,
    ...caixa.mac.bytes,
  ]);
}

/// O mesmo teto do seletor de arquivos: nada maior é decifrado.
const _tamanhoMaximo = 64 * 1024 * 1024;

Future<List<int>> _decifrar(List<int> bytes, String senha) async {
  final valido =
      bytes.length >= _inicio + _tamanhoMac &&
      bytes.length <= _tamanhoMaximo &&
      _magico.indexed.every((m) => bytes[m.$1] == m.$2);
  if (!valido) {
    throw const BackupInvalido('Este arquivo não é um backup do Cota.');
  }
  final iteracoes = bytes
      .sublist(5, _inicioSal)
      .fold<int>(0, (v, b) => v << 8 | b);
  if (iteracoes < 1 || iteracoes > _maximoIteracoes) {
    throw const BackupInvalido('Este arquivo não é um backup do Cota.');
  }
  final sal = bytes.sublist(_inicioSal, _inicioNonce);
  final fim = bytes.length - _tamanhoMac;
  try {
    return await AesGcm.with256bits().decrypt(
      SecretBox(
        bytes.sublist(_inicio, fim),
        nonce: bytes.sublist(_inicioNonce, _inicio),
        mac: Mac(bytes.sublist(fim)),
      ),
      secretKey: await _chave(senha, sal, iteracoes),
    );
  } on SecretBoxAuthenticationError {
    throw const BackupInvalido('Senha errada ou arquivo danificado.');
  }
}
