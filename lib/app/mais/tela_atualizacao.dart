import 'package:flutter/material.dart';

import '../../domain/atualizacao.dart';
import '../atualizador.dart';
import '../estado.dart';
import '../tema.dart';

Future<void> abrirAtualizacao(BuildContext context, Manifesto m) =>
    Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => TelaAtualizacao(manifesto: m)),
    );

/// A versão nova: as notas e o botão que baixa, confere e abre o instalador.
class TelaAtualizacao extends StatefulWidget {
  const TelaAtualizacao({super.key, required this.manifesto});

  final Manifesto manifesto;

  @override
  State<TelaAtualizacao> createState() => _TelaAtualizacaoState();
}

class _TelaAtualizacaoState extends State<TelaAtualizacao> {
  double? _progresso;
  bool _baixando = false;
  String? _erro;
  bool _aberto = false;

  Future<void> _instalar() async {
    setState(() {
      _baixando = true;
      _erro = null;
      _progresso = null;
    });
    try {
      await Escopo.ler(context).atualizador.instalar(
        widget.manifesto,
        (v) => mounted ? setState(() => _progresso = v) : null,
      );
      _aberto = true;
    } on ErroDeAtualizacao catch (e) {
      _erro = e.mensagem;
    } on Exception catch (e) {
      debugPrint('Atualização: ${e.runtimeType}');
      _erro = 'Não consegui instalar. Tente de novo.';
    }
    if (mounted) setState(() => _baixando = false);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.paleta;
    final m = widget.manifesto;
    return Scaffold(
      appBar: AppBar(title: const Text('Atualização')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        children: [
          Text('Versão ${m.versionName}', style: display(26)),
          const SizedBox(height: 4),
          Text(
            'Instala por cima da atual. Seus dados continuam no aparelho.',
            style: context.pequeno,
          ),
          const SizedBox(height: 12),
          for (final linha in m.notas.split('\n'))
            if (linha.trim().isNotEmpty) _LinhaDaNota(linha),
        ],
      ),
      bottomNavigationBar: Rodape(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            if (_baixando)
              LinearProgressIndicator(
                key: const ValueKey('progresso-download'),
                value: _progresso,
              ),
            if (_erro != null)
              Text(
                _erro!,
                key: const ValueKey('erro-atualizacao'),
                style: TextStyle(color: p.alerta),
              ),
            if (_aberto && _erro == null)
              Text(
                'Siga o instalador do Android para terminar.',
                style: context.pequeno,
              ),
            FilledButton(
              key: const ValueKey('instalar'),
              onPressed: _baixando ? null : _instalar,
              child: Text(_baixando ? 'Baixando…' : 'Baixar e instalar'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Uma linha das notas em markdown simples: título, item ou texto.
class _LinhaDaNota extends StatelessWidget {
  const _LinhaDaNota(this.linha);

  final String linha;

  @override
  Widget build(BuildContext context) {
    final texto = linha.replaceAll('**', '').trim();
    if (texto.startsWith('#')) {
      return Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 4),
        child: Text(
          texto.replaceFirst(RegExp(r'^#+\s*'), ''),
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
        ),
      );
    }
    final item = texto.startsWith('- ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (item) const Text('•  '),
          Expanded(child: Text(item ? texto.substring(2) : texto)),
        ],
      ),
    );
  }
}

/// Faixa no topo do Mês quando há versão nova.
class AvisoDeVersao extends StatelessWidget {
  const AvisoDeVersao({super.key, required this.manifesto});

  final Manifesto manifesto;

  @override
  Widget build(BuildContext context) {
    final e = Escopo.de(context);
    final p = context.paleta;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Material(
        key: const ValueKey('aviso-versao'),
        color: p.suave,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
          child: Row(
            spacing: 8,
            children: [
              Icon(Icons.system_update_outlined, color: p.sobreSuave),
              Expanded(
                child: Text(
                  'Versão ${manifesto.versionName} disponível',
                  style: TextStyle(
                    color: p.sobreSuave,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              TextButton(
                onPressed: () => abrirAtualizacao(context, manifesto),
                child: const Text('Ver'),
              ),
              IconButton(
                tooltip: 'Dispensar',
                onPressed: e.dispensarVersaoNova,
                icon: Icon(Icons.close, color: p.sobreSuave),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
