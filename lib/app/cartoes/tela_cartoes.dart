import 'package:flutter/material.dart';

import '../ajuda.dart';
import '../estado.dart';
import '../tema.dart';
import 'cartao_visual.dart';
import 'form_cartao.dart';
import 'tela_fatura.dart';

class TelaCartoes extends StatelessWidget {
  const TelaCartoes({super.key});

  @override
  Widget build(BuildContext context) {
    final e = Escopo.de(context);
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 20,
        title: const Text('Cartões'),
        actions: [
          const BotaoAjuda(Ajuda.cartoes),
          OutlinedButton(
            onPressed: () => abrirFormCartao(context),
            child: const Text('Novo cartão'),
          ),
          const SizedBox(width: 20),
        ],
      ),
      body: e.cartoes.isEmpty
          ? const Center(child: Text('Nenhum cartão cadastrado.'))
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, folgaDaBarra),
              children: [
                PilhaDeCartoes(
                  cartoes: e.cartoes,
                  aoTocar: (c) => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => TelaFatura(cartao: c),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Text(
                    'Toque num cartão para abrir',
                    textAlign: TextAlign.center,
                    style: context.pequeno,
                  ),
                ),
              ],
            ),
    );
  }
}
