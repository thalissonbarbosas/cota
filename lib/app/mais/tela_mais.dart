import 'package:flutter/material.dart';

import '../ajuda.dart';
import '../../data/backup.dart';
import '../campos.dart';
import '../estado.dart';
import '../formato.dart';
import '../seguranca/tela_pin.dart';
import '../tema.dart';
import 'backup_diario.dart';
import 'fluxo_backup.dart';
import 'tela_atualizacao.dart';
import 'tela_categorias.dart';
import 'tela_membros.dart';

class TelaMais extends StatelessWidget {
  const TelaMais({super.key});

  @override
  Widget build(BuildContext context) {
    final e = Escopo.de(context);
    void abrir(Widget tela) =>
        Navigator.push(context, MaterialPageRoute<void>(builder: (_) => tela));
    return Scaffold(
      appBar: AppBar(titleSpacing: 20, title: const Text('Mais')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, folgaDaBarra),
        children: [
          _Grupo('Aparência', [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Row(
                spacing: 16,
                children: [
                  const _Icone(Icons.palette_outlined),
                  Expanded(
                    child: SegmentedButton<ThemeMode>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(
                          value: ThemeMode.light,
                          label: Text('Claro'),
                        ),
                        ButtonSegment(
                          value: ThemeMode.dark,
                          label: Text('Escuro'),
                        ),
                        ButtonSegment(
                          value: ThemeMode.system,
                          label: Text('Sistema'),
                        ),
                      ],
                      selected: {e.tema},
                      onSelectionChanged: (s) => e.mudarTema(s.first),
                    ),
                  ),
                ],
              ),
            ),
            SwitchListTile(
              key: const ValueKey('degrade-geral'),
              secondary: const _Icone(Icons.gradient),
              title: const Text('Efeito degradê'),
              subtitle: const Text(
                'Metas, planos, cartões e painéis em degradê; sem ele, cor lisa.',
              ),
              value: degradeGeral,
              onChanged: e.mudarDegrade,
            ),
          ]),
          _Grupo('Família', [
            CheckboxListTile(
              secondary: const _Icone(Icons.groups_outlined),
              title: const Text('Modo Familiar'),
              subtitle: const Text('Membros + Casa. Trocar não apaga nada.'),
              value: e.familiar,
              onChanged: (v) => e.mudarModo(v ?? true),
            ),
            _Opcao(
              Icons.person_outline,
              'Membros',
              '${e.pessoas.length} pessoas e a Casa',
              () => abrir(const TelaMembros()),
            ),
            _Opcao(
              Icons.sell_outlined,
              'Categorias',
              '${e.categorias.length} categorias',
              () => abrir(const TelaCategorias()),
            ),
          ]),
          _Grupo('Segurança', [
            _Opcao(
              Icons.pin_outlined,
              'Trocar PIN',
              null,
              () => abrir(const _TelaTrocarPin()),
            ),
            ListenableBuilder(
              listenable: e.cadeado,
              builder: (_, _) => CheckboxListTile(
                secondary: const _Icone(Icons.fingerprint),
                title: const Text('Usar biometria'),
                value: e.cadeado.biometriaLigada,
                onChanged: (v) => _biometria(context, e, v ?? false),
              ),
            ),
          ]),
          _Grupo('Backup', [
            _Opcao(
              Icons.upload_file_outlined,
              'Fazer backup',
              'Arquivo .finbackup protegido por senha',
              () => _exportar(context, e),
            ),
            _Opcao(
              Icons.event_repeat_outlined,
              'Backup automático',
              resumoDoBackupDiario(e),
              () => abrirBackupDiario(context, e),
            ),
            _Opcao(
              Icons.table_view_outlined,
              'Exportar CSV',
              'Planilha do mês ou do ano, sem senha',
              () => _csv(context, e),
            ),
            _Opcao(
              Icons.restore_outlined,
              'Restaurar backup',
              'Troca todos os dados do app',
              () => _restaurar(context, e),
            ),
          ], ajuda: Ajuda.backup),
          _Grupo('Ajuda', [
            _Opcao(
              Icons.help_outline,
              'Dúvidas frequentes',
              'Backup, PIN, metas, cartões e mais',
              () => abrir(const TelaPerguntas()),
            ),
          ]),
          if (e.comAtualizador)
            _Grupo('Atualizações', [
              CheckboxListTile(
                key: const ValueKey('procurar-atualizacoes'),
                secondary: const _Icone(Icons.system_update_outlined),
                title: const Text('Procurar atualizações'),
                subtitle: const Text(
                  'Ao abrir, uma vez por dia. Só lê a versão no GitHub; nada seu sai do aparelho.',
                ),
                value: e.procurarAtualizacoes,
                onChanged: (v) => e.mudarProcurarAtualizacoes(v ?? true),
              ),
              _Opcao(
                Icons.refresh,
                'Verificar atualização',
                null,
                () => _verificar(context, e),
              ),
            ]),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Text(
              'Cota · seus dados ficam só neste aparelho',
              textAlign: TextAlign.center,
              style: context.pequeno,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _biometria(BuildContext context, AppEstado e, bool ligar) async {
    final avisos = ScaffoldMessenger.of(context);
    if (ligar && !await e.cadeado.biometria.disponivel()) {
      avisos.showSnackBar(
        const SnackBar(
          content: Text('Nenhuma biometria cadastrada no aparelho.'),
        ),
      );
      return;
    }
    if (ligar && !await e.cadeado.biometria.autenticar()) return;
    await e.cadeado.ligarBiometria(ligar);
  }

  Future<void> _verificar(BuildContext context, AppEstado e) async {
    final r = await e.procurarAtualizacao(forcar: true);
    if (!context.mounted) return;
    if (r.nova case final m?) return abrirAtualizacao(context, m);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            r.leu
                ? 'Você está na versão mais recente.'
                : 'Não consegui ver a versão. Confira a internet.',
          ),
        ),
      );
  }

  Future<void> _exportar(BuildContext context, AppEstado e) async {
    final avisos = ScaffoldMessenger.of(context);
    try {
      await exportarBackup(context, e);
    } catch (erro) {
      debugPrint('Backup falhou: ${erro.runtimeType}');
      avisos.showSnackBar(
        const SnackBar(content: Text('Não consegui fazer o backup.')),
      );
    }
  }

  Future<void> _csv(BuildContext context, AppEstado e) async {
    final avisos = ScaffoldMessenger.of(context);
    final anoTodo = await showModalBottomSheet<bool>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: TituloFolha('Exportar CSV'),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'O arquivo sai sem senha: guarde-o num lugar seguro.',
                style: context.pequeno,
              ),
            ),
            ListTile(
              key: const ValueKey('csv-mes'),
              leading: const Icon(Icons.calendar_view_month_outlined),
              title: Text(nomeDoMes(e.mes)),
              onTap: () => Navigator.pop(c, false),
            ),
            ListTile(
              key: const ValueKey('csv-ano'),
              leading: const Icon(Icons.calendar_today_outlined),
              title: Text('O ano todo de ${e.mes.ano}'),
              onTap: () => Navigator.pop(c, true),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (anoTodo == null) return;
    try {
      await e.exportarCsv(anoTodo: anoTodo);
    } catch (erro) {
      debugPrint('CSV falhou: ${erro.runtimeType}');
      avisos.showSnackBar(
        const SnackBar(content: Text('Não consegui exportar o CSV.')),
      );
    }
  }

  Future<void> _restaurar(BuildContext context, AppEstado e) async {
    final avisos = ScaffoldMessenger.of(context);
    if (!await confirmar(
      context,
      'Restaurar apaga os dados atuais e põe os do backup no lugar.',
      acao: 'Restaurar',
    )) {
      return;
    }
    if (!context.mounted) return;
    try {
      if (await restaurarComSenha(context, e)) {
        avisos.showSnackBar(
          const SnackBar(content: Text('Backup restaurado.')),
        );
      }
    } on BackupInvalido catch (erro) {
      avisos.showSnackBar(SnackBar(content: Text(erro.motivo)));
    } catch (erro) {
      debugPrint('Restauração falhou: ${erro.runtimeType}');
      avisos.showSnackBar(
        const SnackBar(content: Text('Não consegui abrir o arquivo.')),
      );
    }
  }
}

class _TelaTrocarPin extends StatefulWidget {
  const _TelaTrocarPin();

  @override
  State<_TelaTrocarPin> createState() => _TelaTrocarPinState();
}

class _TelaTrocarPinState extends State<_TelaTrocarPin> {
  bool _conferido = false;
  String _pin = '';
  String _aviso = '';

  Future<void> _conferir() async {
    final cadeado = Escopo.ler(context).cadeado;
    final certo = await cadeado.conferirPin(_pin);
    final aviso = await cadeado.avisoDeErro();
    if (!mounted) return;
    setState(() {
      _conferido = certo;
      _pin = '';
      _aviso = certo ? '' : aviso;
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Trocar PIN')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_conferido)
          CriarPin(
            aoCriar: (pin) async {
              await Escopo.ler(context).cadeado.criarPin(pin);
              if (context.mounted) Navigator.pop(context);
            },
          )
        else ...[
          const Text('PIN atual', textAlign: TextAlign.center),
          TecladoPin(pin: _pin, aoMudar: (p) => setState(() => _pin = p)),
          Text(
            _aviso,
            textAlign: TextAlign.center,
            style: TextStyle(color: context.paleta.alerta),
          ),
          FilledButton(
            onPressed: _pin.length >= 4 ? _conferir : null,
            child: const Text('Continuar'),
          ),
        ],
      ],
    ),
  );
}

/// Seção de ajustes em um cartão, com título e linhas separadas.
class _Grupo extends StatelessWidget {
  const _Grupo(this.titulo, this.filhos, {this.ajuda});

  final String titulo;
  final List<Widget> filhos;
  final Ajuda? ajuda;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(4, 0, 4, ajuda == null ? 8 : 0),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  titulo,
                  style: context.pequeno.copyWith(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ),
              if (ajuda case final a?) BotaoAjuda(a),
            ],
          ),
        ),
        Material(
          color: context.paleta.superficie,
          child: Column(
            children: [
              for (final (i, f) in filhos.indexed) ...[
                if (i > 0) const Divider(indent: 64),
                f,
              ],
            ],
          ),
        ),
      ],
    ),
  );
}

class _Icone extends StatelessWidget {
  const _Icone(this.icone);

  final IconData icone;

  @override
  Widget build(BuildContext context) => Container(
    width: 36,
    height: 36,
    color: context.paleta.campo,
    child: Icon(icone, size: 20, color: context.paleta.texto),
  );
}

class _Opcao extends StatelessWidget {
  const _Opcao(this.icone, this.titulo, this.detalhe, this.aoTocar);

  final IconData icone;
  final String titulo;
  final String? detalhe;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: _Icone(icone),
    title: Text(titulo),
    subtitle: detalhe == null ? null : Text(detalhe!),
    trailing: const Icon(Icons.chevron_right),
    onTap: aoTocar,
  );
}
