import 'package:cota/app/cartoes/bancos.dart';
import 'package:cota/app/seletor_cor.dart';
import 'package:cota/domain/planos.dart';
import 'package:cota/domain/modelos.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'apoio.dart';

void main() {
  test('reconhece o banco pelo nome, sem acento e sem caixa', () {
    expect(estiloDoBanco('Nubank')?.marca, 'nubank');
    expect(estiloDoBanco('ITAÚ Personnalité')?.marca, 'Itaú');
    expect(estiloDoBanco('banco do brasil')?.marca, 'Banco do Brasil');
    expect(estiloDoBanco('Mercado Pago')?.marca, 'Mercado Pago');
    expect(estiloDoBanco('C6 Bank')?.marca, 'C6');
  });

  test('só palavra inteira: nome parecido não vira banco', () {
    expect(estiloDoBanco('Interbank'), isNull);
    expect(estiloDoBanco('Nuvem'), isNull);
    expect(estiloDoBanco('Banco Azul'), isNull);
    expect(estiloDoBanco(''), isNull);
    expect(estiloDoBanco(null), isNull);
  });

  test(
    'cartão de banco conhecido usa a cor do banco, os outros a escolhida',
    () async {
      final e = await novoEstado();
      const nu = Cartao(
        id: 'nu',
        nome: 'Roxinho',
        banco: 'Nubank',
        cor: 0xFFFF0000,
      );
      const outro = Cartao(
        id: 'o',
        nome: 'Loja',
        banco: 'Loja X',
        cor: 0xFFFF0000,
      );
      expect(e.corDoCartao(nu), const Color(0xFF820AD1));
      expect(e.corDoCartao(outro), const Color(0xFFFF0000));
    },
  );

  test('cor escolhida vence as cores do banco', () async {
    final e = await novoEstado();
    const proprio = Cartao(
      id: 'nu',
      nome: 'Roxinho',
      banco: 'Nubank',
      cor: 0xFF00FF00,
      corDoBanco: false,
    );
    await e.salvarCartao(proprio);
    expect(e.cartoes.single.corDoBanco, isFalse);
    expect(e.corDoCartao(e.cartoes.single), const Color(0xFF00FF00));
  });

  test('código hexadecimal da cor', () {
    expect(hexDaCor(0xFF820AD1), '#820AD1');
    expect(hexDaCor(0xFF00000F), '#00000F');
  });

  test(
    'cartão antigo sem cor mantém a cor padrão ao tirar a do banco',
    () async {
      final e = await novoEstado();
      const velho = Cartao(id: 'x', nome: 'Loja');
      expect(e.corDoCartao(velho.semCorDoBanco()), e.corDoCartao(velho));
    },
  );

  test('cor e degradê do plano e da meta são guardados', () async {
    final e = await novoEstado();
    await e.salvarPlano(
      const Plano(id: 'p', nome: 'Casa', cor: 0xFF123456, degrade: false),
      [],
    );
    expect(e.planos.single.degrade, isFalse);
    expect(e.corDoPlano(e.planos.single), const Color(0xFF123456));
  });

  test('degradê desligado da meta e do cartão é guardado', () async {
    final e = await novoEstado();
    await e.salvarCartao(const Cartao(id: 'c', nome: 'Loja', degrade: false));
    const meta = Meta(
      id: 'm',
      nome: 'Viagem',
      alvo: 100000,
      atual: 0,
      aporte: 0,
      degrade: false,
    );
    await e.salvarMeta(meta);
    expect(e.cartoes.single.degrade, isFalse);
    final salva = e.metas.single;
    expect(salva.degrade, isFalse);
    expect(salva.comAtual(10).degrade, isFalse);
    expect(salva.comPrazo(null).degrade, isFalse);
  });
}
