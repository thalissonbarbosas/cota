import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'cartoes/tela_cartoes.dart';
import 'mais/tela_mais.dart';
import 'mes/folha_item.dart';
import 'mes/tela_mes.dart';
import 'metas/tela_metas.dart';
import 'estado.dart';
import 'tema.dart';

class Inicio extends StatefulWidget {
  const Inicio({super.key});

  @override
  State<Inicio> createState() => _InicioState();
}

class _InicioState extends State<Inicio> {
  int _indice = 0;

  Widget _aba(
    int indice,
    String nome,
    IconData icone,
    IconData ativo, {
    bool aviso = false,
  }) {
    final aberta = _indice == indice;
    final p = context.paleta;
    return Expanded(
      child: Semantics(
        selected: aberta,
        button: true,
        label: aviso ? '$nome, aportes a confirmar' : nome,
        excludeSemantics: true,
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            setState(() => _indice = indice);
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            color: aberta ? p.texto.withValues(alpha: .08) : Colors.transparent,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                spacing: 4,
                children: [
                  SizedBox(
                    width: 52,
                    height: 28,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Icon(
                          aberta ? ativo : icone,
                          size: 22,
                          color: aberta ? p.texto : p.secundario,
                        ),
                        if (aviso)
                          Positioned(
                            key: ValueKey('aviso-$nome'),
                            top: 1,
                            right: 12,
                            child: Container(
                              width: 9,
                              height: 9,
                              decoration: BoxDecoration(
                                color: Cores.coral,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: p.navegacao,
                                  width: 1.5,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Text(
                    nome,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: aberta ? FontWeight.w600 : FontWeight.w500,
                      color: aberta ? p.texto : p.secundario,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: IndexedStack(
      index: _indice,
      children: const [TelaMes(), TelaMetas(), TelaCartoes(), TelaMais()],
    ),
    bottomNavigationBar: DecoratedBox(
      decoration: BoxDecoration(
        color: context.paleta.navegacao,
        border: Border(top: BorderSide(color: context.paleta.trilho)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 72,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _aba(
                0,
                'Mês',
                Icons.calendar_month_outlined,
                Icons.calendar_month,
              ),
              _aba(
                1,
                'Metas',
                Icons.savings_outlined,
                Icons.savings,
                aviso: Escopo.de(context).temAporteAConfirmar,
              ),
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Material(
                    elevation: 4,
                    shadowColor: const Color(0x8077B82A),
                    shape: const RoundedRectangleBorder(
                      borderRadius: BorderRadius.all(
                        Radius.circular(raioCartao),
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Ink(
                      decoration: BoxDecoration(
                        gradient: gradienteDe(Cores.lima),
                      ),
                      child: InkWell(
                        onTap: () => abrirFolhaItem(context),
                        child: const Tooltip(
                          message: 'Adicionar item',
                          child: SizedBox.square(
                            dimension: 56,
                            child: Icon(
                              Icons.add,
                              size: 30,
                              color: Cores.tinta,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              _aba(2, 'Cartões', Icons.credit_card_outlined, Icons.credit_card),
              _aba(3, 'Mais', Icons.tune_outlined, Icons.tune),
            ],
          ),
        ),
      ),
    ),
  );
}
