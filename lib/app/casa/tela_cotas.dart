import 'package:flutter/material.dart';

import '../ajuda.dart';
import '../../domain/calculos.dart';
import '../../domain/modelos.dart';
import '../campos.dart';
import '../estado.dart';
import '../formato.dart';
import '../tema.dart';
import 'resumo_casa.dart';

class TelaCotas extends StatefulWidget {
  const TelaCotas({super.key});

  @override
  State<TelaCotas> createState() => _TelaCotasState();
}

class _TelaCotasState extends State<TelaCotas> {
  late final AppEstado e = Escopo.ler(context);
  late final _receita = TextEditingController(
    text: textoValor(e.receita.receita),
  );
  late final _extras = TextEditingController(
    text: textoValor(e.receita.extras),
  );
  late final _impostos = TextEditingController(
    text: textoValor(e.receita.impostos),
  );
  late final List<Destino> _destinos = destinosDasCotas(e);
  late final Map<String, TextEditingController> _cotas = {
    for (final d in _destinos)
      d.id: TextEditingController(text: textoValor(e.cotaDe(d.id))),
  };
  bool _repetir = true;
  bool _ocupado = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final r = await e.repetirCotas(e.mes);
      if (mounted) setState(() => _repetir = r);
    });
  }

  @override
  void dispose() {
    for (final c in [_receita, _extras, _impostos, ..._cotas.values]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _valido => [
    _receita,
    _extras,
    _impostos,
    ..._cotas.values,
  ].every((c) => valorOuZero(c.text) != null);

  Receita get _novaReceita => Receita(
    receita: valorOuZero(_receita.text) ?? 0,
    extras: valorOuZero(_extras.text) ?? 0,
    impostos: valorOuZero(_impostos.text) ?? 0,
  );

  List<Cota> get _novasCotas => [
    for (final c in _cotas.entries)
      Cota(destino: c.key, valor: valorOuZero(c.value.text) ?? 0),
  ];

  @override
  Widget build(BuildContext context) {
    final r = _novaReceita;
    final liquida = receitaLiquida(
      receita: r.receita,
      extras: r.extras,
      impostos: r.impostos,
    );
    final sobra = sobraDasCotas(liquida, _novasCotas);
    void mudou() => setState(() {});
    return Scaffold(
      appBar: AppBar(
        title: const Text('Receita e cotas'),
        actions: const [BotaoAjuda(Ajuda.cotas)],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(nomeDoMes(e.mes), style: context.pequeno),
          CampoValor(
            key: const ValueKey('receita'),
            controle: _receita,
            rotulo: 'Receita',
            aoMudar: mudou,
          ),
          CampoValor(controle: _extras, rotulo: 'Extras', aoMudar: mudou),
          CampoValor(controle: _impostos, rotulo: 'Impostos', aoMudar: mudou),
          const SizedBox(height: 12),
          Text(
            'Líquida ${curto(liquida)}',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 12),
          Text('Cotas (valor fixo)', style: context.pequeno),
          for (final d in _destinos)
            Row(
              children: [
                Expanded(
                  child: CampoValor(
                    key: ValueKey('cota-${d.id}'),
                    controle: _cotas[d.id]!,
                    rotulo: d.nome,
                    aoMudar: mudou,
                  ),
                ),
                SizedBox(
                  width: 56,
                  child: Text(
                    '${percentual(valorOuZero(_cotas[d.id]!.text) ?? 0, liquida)}%',
                    textAlign: TextAlign.end,
                  ),
                ),
              ],
            ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            color: sobra < 0
                ? context.paleta.fundoAlerta
                : context.paleta.campo,
            child: Text(
              sobra < 0
                  ? '${textoDaSobra(sobra)}\nAs cotas passam da receita líquida.'
                  : 'Sobra ${curtoComSimbolo(sobra)}',
              style: TextStyle(
                color: sobra < 0
                    ? context.paleta.alerta
                    : context.paleta.positivo,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Repetir estas cotas nos próximos meses'),
            value: _repetir,
            onChanged: (v) => setState(() => _repetir = v ?? false),
          ),
          FilledButton(
            onPressed: _valido && !_ocupado
                ? () async {
                    setState(() => _ocupado = true);
                    await e.salvarReceitaECotas(
                      r,
                      _novasCotas,
                      repetir: _repetir,
                    );
                    if (context.mounted) Navigator.pop(context);
                  }
                : null,
            child: const Text('Salvar cotas'),
          ),
        ],
      ),
    );
  }
}
