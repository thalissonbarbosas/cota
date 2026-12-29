import 'dart:typed_data';

import 'package:cota/app/app.dart';
import 'package:cota/app/arquivos.dart';
import 'package:cota/app/atualizador.dart';
import 'package:cota/app/estado.dart';
import 'package:cota/app/pasta_de_backup.dart';
import 'package:cota/app/seguranca/cadeado.dart';
import 'package:cota/data/banco.dart';
import 'package:cota/domain/atualizacao.dart';
import 'package:cota/domain/modelos.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const jan = Competencia(2027, 1);

class CofreFalso implements Cofre {
  final dados = <String, String>{};

  @override
  Future<String?> ler(String chave) async => dados[chave];

  @override
  Future<void> gravar(String chave, String valor) async => dados[chave] = valor;
}

class PastaFalsa implements PastaDeBackup {
  final arquivos = <String, Uint8List>{};
  Pasta? escolhida = (uri: 'content://pasta', nome: 'Backups');
  bool falha = false;

  @override
  Future<Pasta?> escolher() async => escolhida;

  @override
  Future<void> gravar(String uri, String nome, Uint8List bytes) async {
    if (falha) throw Exception('sem acesso');
    arquivos[nome] = bytes;
  }

  @override
  Future<List<String>> listar(String uri) async => arquivos.keys.toList();

  @override
  Future<void> apagar(String uri, String nome) async => arquivos.remove(nome);

  final liberadas = <String>[];

  @override
  Future<void> liberar(String uri) async => liberadas.add(uri);
}

class BiometriaFalsa implements Biometria {
  bool tem = false;
  bool passa = false;

  @override
  Future<bool> disponivel() async => tem;

  @override
  Future<bool> autenticar() async => passa;
}

class AtualizadorFalso implements Atualizador {
  Manifesto? manifesto;
  int instalada = 2009;
  int buscas = 0;
  Manifesto? instalado;
  ErroDeAtualizacao? erro;

  @override
  Future<int> versaoInstalada() async => instalada;

  @override
  Future<Manifesto?> buscar() async {
    buscas++;
    return manifesto;
  }

  @override
  Future<void> instalar(Manifesto m, void Function(double) progresso) async {
    progresso(.5);
    if (erro case final e?) throw e;
    instalado = m;
  }
}

class ArquivosFalsos implements Arquivos {
  Uint8List? escolhido;
  String? nome;
  Uint8List? compartilhado;

  @override
  Future<Uint8List?> escolher() async => escolhido;

  @override
  Future<void> compartilhar(String nome, Uint8List bytes) async {
    this.nome = nome;
    compartilhado = bytes;
  }
}

/// App recém-instalado, sem membros nem PIN.
Future<AppEstado> estadoVazio({
  DateTime Function()? agora,
  PastaDeBackup? pasta,
  Cofre? cofre,
}) async {
  sqfliteFfiInit();
  final db = await abrirBanco(
    inMemoryDatabasePath,
    fabrica: databaseFactoryFfiNoIsolate,
  );
  final e = AppEstado(
    db,
    agora: agora ?? () => DateTime(2027, 1, 5),
    arquivos: ArquivosFalsos(),
    atualizador: AtualizadorFalso(),
    pasta: pasta ?? PastaFalsa(),
    cadeado: Cadeado(cofre: cofre ?? CofreFalso(), biometria: BiometriaFalsa()),
  );
  await e.iniciar();
  return e;
}

Future<AppEstado> novoEstado({
  DateTime Function()? agora,
  PastaDeBackup? pasta,
  Cofre? cofre,
}) async {
  final e = await estadoVazio(agora: agora, pasta: pasta, cofre: cofre);
  await e.cadastros.salvarMembro(
    const Membro(
      id: idCasa,
      nome: 'Casa',
      cor: 0xFFC6F36B,
      tipo: TipoMembro.casa,
    ),
    ordem: 0,
  );
  await e.cadastros.salvarMembro(
    const Membro(id: 'a', nome: 'Ana', cor: 0xFF6BD3F3),
    ordem: 1,
  );
  await e.cadastros.salvarMembro(
    const Membro(id: 'b', nome: 'Bia', cor: 0xFFF38B6B),
    ordem: 2,
  );
  await e.cadastros.criarMes(jan);
  await e.cadastros.gravarConfig('pronto', '1');
  await e.recarregar();
  e.cadeado.temPin = true;
  return e;
}

Item item(
  String id,
  int valor, {
  String membro = 'a',
  String categoria = 'Pessoal',
  bool pago = false,
  bool recorrente = false,
  Parcela? parcela,
  String? cartao,
  Map<String, int>? divisao,
  int? meta,
}) => Item(
  id: id,
  competencia: jan,
  membroId: membro,
  descricao: 'Item $id',
  categoria: categoria,
  valor: valor,
  pago: pago,
  recorrente: recorrente,
  parcela: parcela,
  cartaoId: cartao,
  divisao: divisao,
  meta: meta,
);

Future<void> abrir(WidgetTester t, AppEstado e) async {
  t.view.physicalSize = const Size(1080, 2400);
  t.view.devicePixelRatio = 2.5;
  addTearDown(t.view.reset);
  await t.pumpWidget(CotaApp(estado: e));
  await assentar(t);
}

/// Deixa o banco responder fora do relógio falso e termina as animações.
Future<void> assentar(WidgetTester t) async {
  for (var i = 0; i < 3; i++) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await t.pump(const Duration(milliseconds: 400));
  }
}

Future<void> tocar(WidgetTester t, Finder f) async {
  await t.tap(f);
  await assentar(t);
}
