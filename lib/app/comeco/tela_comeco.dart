import 'package:flutter/material.dart';

import '../../data/backup.dart';
import '../../data/importador.dart';
import '../../data/planilha.dart';
import '../../domain/modelos.dart';
import '../estado.dart';
import '../formato.dart';
import '../mais/backup_diario.dart';
import '../mais/fluxo_backup.dart';
import '../mais/form_membro.dart';
import '../tema.dart';
import 'passo.dart';

/// Sugestões de categoria no primeiro uso; as marcadas já vêm escolhidas.
const sugestoesDeCategoria = [
  ('Casa', true),
  ('Pessoal', true),
  ('Mercado', false),
  ('Transporte', false),
  ('Família', true),
  ('Lazer', false),
  ('Saúde', false),
  ('Viagem', false),
  ('Investimento', false),
  ('Empresa', false),
];

/// O primeiro uso: boas-vindas, backup, modo e membros, categorias. O PIN
/// vem depois, em [TelaPrimeiroPin].
class TelaComeco extends StatefulWidget {
  const TelaComeco({super.key});

  @override
  State<TelaComeco> createState() => _TelaComecoState();
}

class _TelaComecoState extends State<TelaComeco> {
  late final AppEstado e = Escopo.ler(context);
  bool _familiar = true;
  final List<Membro> _pessoas = [];
  Importacao? _importacao;
  String? _aviso;
  bool _ocupado = false;

  /// 0 boas-vindas, 1 backup, 2 modo e membros, 3 categorias.
  int _passo = 0;
  final _novaCategoria = TextEditingController();
  late final List<(String, int)> _opcoes = [
    for (final (i, (nome, _)) in sugestoesDeCategoria.indexed)
      (nome, coresDeMembro[i % coresDeMembro.length]),
  ];
  late final Set<String> _escolhidas = {
    for (final (nome, marcada) in sugestoesDeCategoria)
      if (marcada) nome,
  };

  @override
  void dispose() {
    _novaCategoria.dispose();
    super.dispose();
  }

  void _ir(int passo) => setState(() {
    _aviso = null;
    _passo = passo;
  });

  void _criarCategoria() {
    final nome = _novaCategoria.text.trim();
    if (nome.isEmpty) return;
    setState(() {
      if (!_opcoes.any((o) => o.$1.toLowerCase() == nome.toLowerCase())) {
        _opcoes.add((
          nome,
          coresDeMembro[_opcoes.length % coresDeMembro.length],
        ));
      }
      _escolhidas.add(
        _opcoes.firstWhere((o) => o.$1.toLowerCase() == nome.toLowerCase()).$1,
      );
      _novaCategoria.clear();
    });
  }

  Future<void> _ligarBackup() async {
    await abrirBackupDiario(context, e);
    if (mounted && e.backupDiario?.erro == null && e.backupDiario != null) {
      _ir(2);
    }
  }

  Future<void> _adicionar([Membro? atual]) async {
    final novo = await abrirFormMembro(
      context,
      membro: atual,
      proximaCor: coresDeMembro[(_pessoas.length + 1) % coresDeMembro.length],
      novoId: e.novoId,
    );
    if (novo == null) return;
    setState(() {
      final i = _pessoas.indexWhere((p) => p.id == novo.id);
      i < 0 ? _pessoas.add(novo) : _pessoas[i] = novo;
    });
  }

  Future<void> _importar() async {
    setState(() => _aviso = null);
    try {
      final bytes = await e.arquivos.escolher();
      if (bytes == null) return;
      final lida = importar(bytes);
      if (mounted) setState(() => _importacao = lida);
    } on PlanilhaInvalida catch (erro) {
      if (mounted) setState(() => _aviso = erro.motivo);
    } catch (erro) {
      debugPrint('Arquivo não aberto: ${erro.runtimeType}');
      if (mounted) setState(() => _aviso = 'Não consegui abrir o arquivo.');
    }
  }

  Future<void> _restaurar() async {
    setState(() => _aviso = null);
    try {
      final ok = await restaurarComSenha(context, e);
      if (ok && mounted && !e.pronto) {
        setState(() => _aviso = 'Esse backup não tem dados para abrir.');
      }
    } on BackupInvalido catch (erro) {
      if (mounted) setState(() => _aviso = erro.motivo);
    } catch (erro) {
      debugPrint('Arquivo não aberto: ${erro.runtimeType}');
      if (mounted) setState(() => _aviso = 'Não consegui abrir o arquivo.');
    }
  }

  Future<void> _continuar({bool doZero = false}) async {
    setState(() => _ocupado = true);
    try {
      await e.concluirComeco(
        familiar: _familiar,
        pessoas: _familiar ? _pessoas : [_pessoas.first],
        importacao: _importacao,
        categorias: _importacao != null
            ? null
            : [
                if (!doZero)
                  for (final o in _opcoes)
                    if (_escolhidas.contains(o.$1)) o,
              ],
      );
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _passo == 0,
    onPopInvokedWithResult: (saiu, _) {
      if (!saiu) _ir(_passo - 1);
    },
    child: switch (_passo) {
      0 => _boasVindas(context),
      1 => _backup(context),
      2 => _uso(context),
      _ => _categorias(context),
    },
  );

  Widget? get _avisoNaTela => _aviso == null
      ? null
      : Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(_aviso!, style: TextStyle(color: context.paleta.alerta)),
        );

  Widget _boasVindas(BuildContext context) {
    final p = context.paleta;
    return Passo(
      filhos: [
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
          decoration: decoracaoDoPainel(p),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 54,
                height: 54,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: gradienteDe(Cores.lima),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text('C', style: display(26, cor: Cores.tinta)),
              ),
              const SizedBox(height: 16),
              Text('Bem-vindo ao Cota', style: display(28, cor: Colors.white)),
              const SizedBox(height: 8),
              Text(
                'Seu dinheiro anotado à mão, mês a mês. Sem conectar banco, '
                'sem IA.',
                style: TextStyle(color: p.painelSecundario, height: 1.45),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const Vantagem(
          icone: Icons.phone_android,
          cor: Cores.lima,
          titulo: 'Tudo fica neste aparelho',
          texto: 'Nada vai para a nuvem e nenhum dado seu sai do celular.',
        ),
        const Vantagem(
          icone: Icons.lock_outline,
          cor: Cores.ciano,
          titulo: 'Backup automático e criptografado',
          texto:
              'Um por dia, numa pasta que você escolhe, protegido por senha.',
        ),
        const Vantagem(
          icone: Icons.tune,
          cor: Cores.ambar,
          titulo: 'Você no controle',
          texto: 'Lance gastos, cartões, metas e planos do seu jeito.',
        ),
        ?_avisoNaTela,
      ],
      botoes: [
        FilledButton(
          key: const ValueKey('comecar'),
          onPressed: () => _ir(1),
          child: const Text('Começar'),
        ),
        TextButton(
          key: const ValueKey('ja-tenho-backup'),
          onPressed: _restaurar,
          child: const Text('Já tenho um backup'),
        ),
      ],
    );
  }

  Widget _backup(BuildContext context) {
    final ligado = e.backupDiario != null;
    return Passo(
      numero: 1,
      aoVoltar: () => _ir(0),
      titulo: 'Proteja seus dados',
      texto:
          'Como nada vai para a nuvem, se o celular for perdido ou formatado '
          'os dados vão junto. O backup automático evita isso.',
      filhos: [
        const SizedBox(height: 20),
        const Caixa(
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Column(
            children: [
              Vantagem(
                icone: Icons.folder_outlined,
                cor: Cores.ciano,
                titulo: 'Numa pasta sua',
                texto:
                    'Escolha uma pasta sincronizada (Drive, OneDrive) para '
                    'ter cópia fora do celular.',
              ),
              Vantagem(
                icone: Icons.key_outlined,
                cor: Cores.lima,
                titulo: 'Com senha',
                texto:
                    'Só abre com a senha que você criar. Guarde-a bem: sem '
                    'ela não dá para restaurar.',
              ),
              Vantagem(
                icone: Icons.event_repeat_outlined,
                cor: Cores.ambar,
                titulo: 'Um por dia',
                texto: 'Ao abrir o app. Ficam os 7 mais recentes.',
              ),
            ],
          ),
        ),
        if (ligado)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Text(
              '✓ Backup automático ligado em ${e.backupDiario!.pasta}',
              style: TextStyle(
                color: context.paleta.positivo,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
      ],
      botoes: ligado
          ? [
              FilledButton(
                key: const ValueKey('backup-seguir'),
                onPressed: () => _ir(2),
                child: const Text('Continuar'),
              ),
            ]
          : [
              FilledButton(
                key: const ValueKey('backup-agora'),
                onPressed: _ligarBackup,
                child: const Text('Habilitar agora'),
              ),
              FilledButton(
                key: const ValueKey('backup-depois'),
                style: FilledButton.styleFrom(
                  backgroundColor: context.paleta.campo,
                  foregroundColor: context.paleta.texto,
                ),
                onPressed: () => _ir(2),
                child: const Text('Depois'),
              ),
            ],
    );
  }

  Widget _categorias(BuildContext context) {
    final p = context.paleta;
    final n = _escolhidas.length;
    return Passo(
      numero: 3,
      aoVoltar: () => _ir(2),
      titulo: 'Suas categorias',
      texto:
          'Elas agrupam os gastos do mês. Toque para escolher ou crie a sua.',
      filhos: [
        const SizedBox(height: 16),
        TextField(
          key: const ValueKey('nova-categoria'),
          controller: _novaCategoria,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: 'Nova categoria',
            hintText: 'Mercado',
            suffixIcon: IconButton(
              key: const ValueKey('criar-categoria'),
              tooltip: 'Criar categoria',
              icon: const Icon(Icons.add),
              onPressed: _criarCategoria,
            ),
          ),
          onSubmitted: (_) => _criarCategoria(),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (nome, cor) in _opcoes)
              FilterChip(
                key: ValueKey('sugestao-$nome'),
                avatar: Marca(Color(cor), lado: 10),
                label: Text(nome),
                selected: _escolhidas.contains(nome),
                showCheckmark: false,
                selectedColor: p.texto,
                labelStyle: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: _escolhidas.contains(nome) ? p.fundo : p.texto,
                ),
                onSelected: (sim) => setState(
                  () => sim ? _escolhidas.add(nome) : _escolhidas.remove(nome),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          'Dá para mudar tudo depois em Mais → Categorias.',
          style: context.pequeno,
        ),
      ],
      botoes: [
        FilledButton(
          key: const ValueKey('categorias-continuar'),
          onPressed: n == 0 || _ocupado ? null : _continuar,
          child: Text(n == 1 ? 'Continuar com 1' : 'Continuar com $n'),
        ),
        TextButton(
          key: const ValueKey('do-zero'),
          onPressed: _ocupado ? null : () => _continuar(doZero: true),
          child: const Text('Começar do zero'),
        ),
      ],
    );
  }

  Widget _uso(BuildContext context) {
    final imp = _importacao;
    final pessoas = _familiar ? _pessoas : _pessoas.take(1).toList();
    return Passo(
      numero: 2,
      aoVoltar: () => _ir(1),
      titulo: 'Como você vai usar?',
      filhos: [
        const SizedBox(height: 16),
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: false, label: Text('Pessoal')),
            ButtonSegment(value: true, label: Text('Familiar')),
          ],
          selected: {_familiar},
          onSelectionChanged: (s) => setState(() => _familiar = s.first),
        ),
        const SizedBox(height: 16),
        Text(_familiar ? 'Membros' : 'Você', style: context.pequeno),
        for (final m in pessoas)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Marca(Color(m.cor), lado: 16),
            title: Text(m.nome),
            onTap: () => _adicionar(m),
            trailing: IconButton(
              tooltip: 'Remover ${m.nome}',
              icon: const Icon(Icons.close),
              onPressed: () => setState(() => _pessoas.remove(m)),
            ),
          ),
        if (_familiar || pessoas.isEmpty)
          OutlinedButton(
            onPressed: _adicionar,
            child: const Text('+ Adicionar membro'),
          ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Importar da planilha (opcional)',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                if (imp != null)
                  Text(
                    '✓ ${imp.recorrentes} recorrentes\n'
                    '✓ ${imp.parcelas} parcelas abertas\n'
                    '✓ ${imp.cartoes.length} cartões\n'
                    '✓ ${imp.metas.length} metas',
                  ),
                Text('O app começa em ${nomeDoMes(e.mes)}.'),
                Wrap(
                  children: [
                    TextButton(
                      onPressed: _importar,
                      child: const Text('Escolher .xlsx'),
                    ),
                    if (imp != null)
                      TextButton(
                        onPressed: () => setState(() => _importacao = null),
                        child: const Text('Não importar'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        ?_avisoNaTela,
      ],
      botoes: [
        FilledButton(
          key: const ValueKey('continuar'),
          onPressed: pessoas.isEmpty || _ocupado
              ? null
              : imp != null
              ? _continuar
              : () => _ir(3),
          child: const Text('Continuar'),
        ),
      ],
    );
  }
}
