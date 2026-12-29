import 'package:flutter/material.dart';

import 'tema.dart';

typedef Explicacao = ({String titulo, String texto});

/// O que o botão de ajuda de cada tela explica.
enum Ajuda {
  mes('Como funciona o Mês', [
    (
      titulo: 'Abas',
      texto:
          'Casa e cada membro têm a sua aba. Cada aba mostra só o que é dela; '
          'na Casa ficam as contas de todos.',
    ),
    (
      titulo: 'Marcar como pago',
      texto:
          'Toque no círculo para marcar como pago; toque de novo para '
          'desmarcar. Toque no item para editar.',
    ),
    (
      titulo: 'Deslizar',
      texto:
          'Deslize o item para Mover (para outro membro ou para o mês '
          'seguinte; item de cartão só para o mês seguinte) ou Excluir. Ao '
          'excluir, dá para desfazer logo em seguida.',
    ),
    (
      titulo: 'Cartões',
      texto:
          'Compras no cartão aparecem dentro da fatura. Pagar a fatura marca '
          'todos os itens dela como pagos.',
    ),
    (
      titulo: 'Aportes previstos',
      texto:
          'No fim da lista ficam os aportes das metas e dos planos. Marque '
          'quando aportar (tocar de novo desfaz), ou Pular para tirar do mês: '
          'não soma na meta nem conta no investimento.',
    ),
    (
      titulo: 'Mês seguinte',
      texto:
          'Ao criar um mês, os recorrentes são copiados e as parcelas avançam. '
          'Avulsos e a última parcela não passam para o mês seguinte.',
    ),
  ]),
  metas('Como funcionam as Metas', [
    (
      titulo: 'Aporte por mês',
      texto:
          'O resumo soma o aporte de todas as metas da aba, inclusive as que '
          'estão num plano.',
    ),
    (
      titulo: 'Aporte atual e recomendado',
      texto:
          'O aporte a confirmar é o aporte atual da meta, nunca mais do que '
          'falta. Com data, a meta mostra também o recomendado: o que falta '
          'dividido pelos meses até a data. Com aporte zero ou a meta '
          'pausada (botão de pausa na página da meta), não há aporte a '
          'confirmar nem previsto no mês.',
    ),
    (
      titulo: 'Fases do aporte',
      texto:
          'Uma fase são meses com aporte fixo próprio, como 4 meses de '
          'R\$ 500. Com data, os meses depois da última fase dividem o que '
          'falta; sem data, usam o aporte atual. Mês sem fase antes da '
          'última usa o aporte atual. A linha de juntar '
          'de um plano segue a meta, fases incluídas.',
    ),
    (
      titulo: 'Confirmar o aporte',
      texto:
          'O aporte do mês de hoje fica para confirmar. Confirmar soma na meta; '
          'depois disso, o próximo aporte só aparece no mês seguinte.',
    ),
    (
      titulo: 'Valor avulso',
      texto:
          'Na tela da meta, Adicionar valor avulso soma no guardado na hora, '
          'sem mexer no aporte do mês.',
    ),
    (
      titulo: 'Meta num plano',
      texto:
          'O aporte é um só: mudar na meta muda a linha de juntar do plano, e '
          'vice-versa.',
    ),
    (titulo: 'Ordem', texto: 'Segure uma meta e arraste para mudar a ordem.'),
  ]),
  planos('Como funcionam os Planos', [
    (
      titulo: 'O que é um plano',
      texto:
          'Um plano junta linhas (aluguel, parcelas, cartório, uma meta). Os '
          'itens que ele lança são itens normais do mês.',
    ),
    (
      titulo: 'Todo mês',
      texto:
          'Pede o valor do primeiro mês até o último; sem número de meses, não '
          'tem fim.',
    ),
    (titulo: 'Em datas', texto: 'Pede cada valor só no mês marcado.'),
    (
      titulo: 'Juntar',
      texto:
          'Liga o plano a uma meta e usa o aporte dela, até o prazo da meta.',
    ),
    (
      titulo: 'A partir de um item',
      texto:
          'Dá para criar uma linha de um item do mês: parcelado vira Todo mês '
          'com o total, recorrente vira Todo mês sem fim, aporte vira Juntar e '
          'avulso vira Em datas.',
    ),
    (
      titulo: 'Mudar uma linha',
      texto:
          'Vale para os itens dela do mês aberto em diante, não pagos. Meses '
          'passados e itens pagos ficam como estão.',
    ),
  ]),
  cartoes('Como funcionam os Cartões', [
    (
      titulo: 'Em que fatura cai',
      texto:
          'Com dia de fechamento, a compra lançada no mês de hoje depois dele '
          'vai para a fatura seguinte. O item entra no mês em que a fatura '
          'vence.',
    ),
    (
      titulo: 'Total da fatura',
      texto:
          'Sem total digitado, a fatura vale a soma dos itens. Com total, o '
          'que passar dos itens conta no titular do cartão (sem titular, na '
          'Casa).',
    ),
    (
      titulo: 'Pagar a fatura',
      texto: 'Marca todos os itens dela como pagos, de todos os membros.',
    ),
    (
      titulo: 'Limite',
      texto:
          'Com limite, o cartão mostra quanto da fatura do mês usa do limite e '
          'quanto está livre.',
    ),
    (
      titulo: 'Cor',
      texto:
          'Cartão de banco conhecido usa as cores do banco, a não ser que você '
          'escolha outra.',
    ),
  ]),
  cotas('Como funcionam as Cotas', [
    (titulo: 'Receita líquida', texto: 'Receita + extras − impostos.'),
    (
      titulo: 'Cota de cada membro',
      texto:
          'Um valor fixo por mês para cada um. O saldo do membro é a cota '
          'menos os gastos e o investimento dele.',
    ),
    (
      titulo: 'Sobra',
      texto:
          'Receita líquida menos a soma das cotas. Se as cotas passam da '
          'receita, mostra quanto falta.',
    ),
    (
      titulo: 'Próximos meses',
      texto: 'Marque Repetir para usar as mesmas cotas nos meses seguintes.',
    ),
  ]),
  membros('Como funcionam os Membros', [
    (
      titulo: 'Modo Familiar',
      texto:
          'Cada membro tem a sua aba, e a Casa reúne as contas de todos. '
          'Itens podem ser divididos entre os membros.',
    ),
    (
      titulo: 'Modo Pessoal',
      texto: 'Só uma aba, a sua. Trocar de modo em Mais não apaga nada.',
    ),
  ]),
  categorias('Como funcionam as Categorias', [
    (
      titulo: 'Para que servem',
      texto: 'Agrupam os itens no Mês, cada grupo com a sua cor.',
    ),
    (
      titulo: 'Teto por mês',
      texto:
          'Opcional. Compara o gasto da aba aberta na categoria com o teto, '
          'itens no cartão incluídos.',
    ),
    (
      titulo: 'Investimento',
      texto:
          'Não conta como gasto: entra no investimento do mês. É a categoria '
          'dos aportes.',
    ),
  ]),
  backup('Como funciona o Backup', [
    (
      titulo: 'Nada na nuvem',
      texto:
          'Seus dados ficam só neste aparelho. O backup é a sua cópia de '
          'segurança.',
    ),
    (
      titulo: 'Backup automático',
      texto:
          'Um por dia, ao abrir o app, na pasta que você escolher, '
          'protegido pela senha que você criou. Ficam os 7 mais novos. Sem a '
          'senha, não dá para restaurar.',
    ),
    (
      titulo: 'Fazer backup',
      texto:
          'Gera agora um arquivo .finbackup protegido por senha, para guardar '
          'onde quiser.',
    ),
    (
      titulo: 'Restaurar',
      texto:
          'Troca todos os dados do app pelos do arquivo. Pede a senha do '
          'backup.',
    ),
  ]);

  const Ajuda(this.titulo, this.explicacoes);

  final String titulo;
  final List<Explicacao> explicacoes;
}

/// Ícone ⓘ que abre a explicação de [ajuda].
class BotaoAjuda extends StatelessWidget {
  const BotaoAjuda(this.ajuda, {super.key});

  final Ajuda ajuda;

  @override
  Widget build(BuildContext context) => IconButton(
    key: ValueKey('ajuda-${ajuda.name}'),
    tooltip: ajuda.titulo,
    icon: const Icon(Icons.info_outline),
    onPressed: () => abrirAjuda(context, ajuda),
  );
}

Future<void> abrirAjuda(BuildContext context, Ajuda ajuda) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: .6,
        maxChildSize: .9,
        builder: (c, rolagem) => ListView(
          controller: rolagem,
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
          children: [
            Text(
              ajuda.titulo,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
            ),
            for (final x in ajuda.explicacoes) ...[
              const SizedBox(height: 16),
              Text(
                x.titulo,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              Text(x.texto, style: c.pequeno.copyWith(fontSize: 14)),
            ],
          ],
        ),
      ),
    );

/// Perguntas frequentes, em Mais.
const List<Explicacao> perguntasFrequentes = [
  (
    titulo: 'Meus dados vão para a nuvem?',
    texto:
        'Não. Tudo fica só neste aparelho. O app só acessa a internet para '
        'ver se há versão nova e baixá-la, se você pedir; a checagem se '
        'desliga em Mais.',
  ),
  (
    titulo: 'Como levo meus dados para outro celular?',
    texto:
        'Em Mais, Fazer backup gera um arquivo .finbackup (ou use um do backup '
        'automático). No celular novo, instale o Cota, toque em Já tenho um '
        'backup e escolha o arquivo.',
  ),
  (
    titulo: 'Como restauro um backup?',
    texto:
        'Mais → Restaurar backup, escolha o arquivo e digite a senha. Todos os '
        'dados do app são trocados pelos do arquivo.',
  ),
  (
    titulo: 'Esqueci o PIN, e agora?',
    texto:
        'O PIN não pode ser recuperado. Reinstale o app e, na tela de '
        'boas-vindas, toque em Já tenho um backup para restaurar o último. '
        'Sem backup, os dados se perdem.',
  ),
  (
    titulo: 'Como atualizo o app?',
    texto:
        'Com Procurar atualizações ligado, o app avisa ao abrir (uma vez por '
        'dia) quando há versão nova: toque em Ver e depois em Baixar e '
        'instalar. Em Mais, Verificar atualização procura na hora.',
  ),
  (
    titulo: 'Por que o aporte da meta aparece no mês seguinte?',
    texto:
        'Cada meta pede um aporte por mês. Depois de confirmar ou pular o '
        'deste mês, o próximo só aparece no mês seguinte.',
  ),
  (
    titulo: 'O que é pular um aporte?',
    texto:
        'É dizer que este mês não deu. O aporte não soma na meta e sai do '
        'investimento do mês; com data, os meses seguintes pedem um pouco '
        'mais. Desfazer volta atrás.',
  ),
  (
    titulo: 'Qual a diferença entre valor avulso e confirmar o aporte?',
    texto:
        'Confirmar responde o aporte do mês. O valor avulso é um extra: soma '
        'no guardado da meta sem mexer no aporte do mês.',
  ),
  (
    titulo: 'Por que a compra no cartão caiu na fatura do mês que vem?',
    texto:
        'Compras depois do dia de fechamento vão para a fatura seguinte, e o '
        'item entra no mês em que essa fatura vence.',
  ),
  (
    titulo: 'Como funciona a divisão da Casa?',
    texto:
        'Cada membro tem uma cota fixa da receita da Casa. Um item pode ser '
        'dividido entre os membros (÷ Dividir, ao editar): 50/50, 60/40, '
        '70/30, igual entre três ou mais, ou percentuais livres.',
  ),
];

class TelaPerguntas extends StatelessWidget {
  const TelaPerguntas({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Dúvidas frequentes')),
    body: ListView(
      padding: const EdgeInsets.only(bottom: 32),
      children: [
        for (final (i, p) in perguntasFrequentes.indexed)
          ExpansionTile(
            key: ValueKey('pergunta-$i'),
            title: Text(
              p.titulo,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            expandedAlignment: Alignment.centerLeft,
            children: [
              Text(p.texto, style: context.pequeno.copyWith(fontSize: 14)),
            ],
          ),
      ],
    ),
  );
}
