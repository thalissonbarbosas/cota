import 'package:flutter/material.dart';

/// Cores fixas da marca (Painel: anéis e cores vivas sobre fundo claro ou grafite).
abstract final class Cores {
  static const lima = Color(0xFFC6F36B);
  static const ciano = Color(0xFF6BD3F3);
  static const coral = Color(0xFFF38B6B);
  static const ambar = Color(0xFFF3C96B);
  static const coralForte = Color(0xFFC4532E);
  static const tinta = Color(0xFF0E1116);
}

/// Cores que mudam entre o tema claro e o escuro.
@immutable
class Paleta extends ThemeExtension<Paleta> {
  const Paleta({
    required this.fundo,
    required this.superficie,
    required this.texto,
    required this.secundario,
    required this.campo,
    required this.trilho,
    required this.contorno,
    required this.suave,
    required this.sobreSuave,
    required this.alerta,
    required this.fundoAlerta,
    required this.positivo,
    required this.navegacao,
    required this.painel,
    required this.painelTexto,
    required this.painelSecundario,
    required this.painelTrilho,
  });

  final Color fundo;
  final Color superficie;
  final Color texto;
  final Color secundario;
  final Color campo;
  final Color trilho;
  final Color contorno;
  final Color suave;
  final Color sobreSuave;
  final Color alerta;
  final Color fundoAlerta;
  final Color positivo;
  final Color navegacao;

  /// O painel escuro do topo das telas, com os anéis; escuro nos dois temas.
  final Color painel;
  final Color painelTexto;
  final Color painelSecundario;
  final Color painelTrilho;

  static const clara = Paleta(
    fundo: Color(0xFFF4F5F7),
    superficie: Colors.white,
    texto: Cores.tinta,
    secundario: Color(0xFF555C6A),
    campo: Color(0xFFECEEF2),
    trilho: Color(0xFFDDE1E7),
    contorno: Color(0xFF7D8492),
    suave: Color(0xFFE6EAF0),
    sobreSuave: Color(0xFF1F2530),
    alerta: Color(0xFFA8401C),
    fundoAlerta: Color(0xFFFCE8E1),
    positivo: Color(0xFF3A6E0B),
    navegacao: Colors.white,
    painel: Color(0xFF0E1116),
    painelTexto: Color(0xFFE9ECF2),
    painelSecundario: Color(0xFF98A0AE),
    painelTrilho: Color(0xFF2A303B),
  );

  static const escura = Paleta(
    fundo: Color(0xFF0E1116),
    superficie: Color(0xFF171B22),
    texto: Color(0xFFE9ECF2),
    secundario: Color(0xFF98A0AE),
    campo: Color(0xFF1E232C),
    trilho: Color(0xFF2A303B),
    contorno: Color(0xFF6E7685),
    suave: Color(0xFF232A35),
    sobreSuave: Color(0xFFDDF9A6),
    alerta: Color(0xFFF7A88E),
    fundoAlerta: Color(0xFF3A231C),
    positivo: Color(0xFFC6F36B),
    navegacao: Color(0xFF171B22),
    painel: Color(0xFF171B22),
    painelTexto: Color(0xFFE9ECF2),
    painelSecundario: Color(0xFF98A0AE),
    painelTrilho: Color(0xFF2A303B),
  );

  @override
  Paleta copyWith() => this;

  @override
  Paleta lerp(Paleta? outra, double t) =>
      outra == null || t < .5 ? this : outra;
}

extension PaletaDoContexto on BuildContext {
  Paleta get paleta => Theme.of(this).extension<Paleta>()!;

  TextStyle get pequeno => TextStyle(fontSize: 13, color: paleta.secundario);
}

/// Texto legível sobre um bloco de cor: branco ou tinta, o de maior contraste.
Color sobre(Color cor) {
  double contraste(Color a, Color b) {
    final la = a.computeLuminance() + .05;
    final lb = b.computeLuminance() + .05;
    return la > lb ? la / lb : lb / la;
  }

  return contraste(Colors.white, cor) >= contraste(Cores.tinta, cor)
      ? Colors.white
      : Cores.tinta;
}

const _numeros = [FontFeature.tabularFigures()];

/// Números e títulos grandes.
TextStyle display(double tamanho, {Color? cor}) => TextStyle(
  fontFamily: 'Manrope',
  fontSize: tamanho,
  fontWeight: FontWeight.w600,
  letterSpacing: tamanho >= 20 ? -.02 * tamanho : 0,
  height: 1.1,
  color: cor,
  fontFeatures: _numeros,
);

const estiloValor = TextStyle(
  fontSize: 16,
  fontWeight: FontWeight.w600,
  fontFeatures: _numeros,
);

/// Cantos com um toque leve: 6 nos controles, 8 nos cartões e folhas.
const raioLeve = 6.0;
const raioCartao = 8.0;
const _controle = RoundedRectangleBorder(
  borderRadius: BorderRadius.all(Radius.circular(raioLeve)),
);
const _cartao = RoundedRectangleBorder(
  borderRadius: BorderRadius.all(Radius.circular(raioCartao)),
);

/// Sombra suave dos cartões sobre o fundo.
const sombraCartao = [
  BoxShadow(color: Color(0x0D10121A), blurRadius: 2, offset: Offset(0, 1)),
  BoxShadow(color: Color(0x0F10121A), blurRadius: 16, offset: Offset(0, 6)),
];

/// Degradê em todo o app; a chave em Mais → Aparência desliga.
bool degradeGeral = true;

/// Gradiente com brilho a partir de uma cor: mais clara no alto à esquerda.
/// Sem degradê (no item ou no app), a cor lisa.
LinearGradient gradienteDe(Color cor, {bool ligado = true}) =>
    ligado && degradeGeral
    ? LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [clarear(cor, .08), cor, clarear(cor, -.12)],
      )
    : LinearGradient(colors: [cor, cor]);

/// A mesma cor mais clara (ou mais escura, com [d] negativo).
Color clarear(Color cor, double d) {
  final h = HSLColor.fromColor(cor);
  return h.withLightness((h.lightness + d).clamp(0, 1)).toColor();
}

/// Sombra dos elementos que flutuam: menus, folhas, diálogos e avisos.
const _sombra = Color(0x55000000);

ThemeData temaCota(Brightness brilho) {
  final p = brilho == Brightness.light ? Paleta.clara : Paleta.escura;
  final esquema =
      ColorScheme.fromSeed(seedColor: Cores.ciano, brightness: brilho).copyWith(
        primary: brilho == Brightness.light
            ? const Color(0xFF1C6E8C)
            : p.sobreSuave,
        surface: p.fundo,
        onSurface: p.texto,
        onSurfaceVariant: p.secundario,
        error: p.alerta,
      );
  final fundoDoChip = WidgetStateProperty.resolveWith(
    (s) => s.contains(WidgetState.selected) ? p.texto : p.campo,
  );
  final textoDoChip = WidgetStateColor.resolveWith(
    (s) => s.contains(WidgetState.selected) ? p.fundo : p.texto,
  );
  final borda = const UnderlineInputBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(raioLeve)),
    borderSide: BorderSide.none,
  );
  return ThemeData(
    useMaterial3: true,
    brightness: brilho,
    fontFamily: 'Manrope',
    extensions: [p],
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {TargetPlatform.android: FadeForwardsPageTransitionsBuilder()},
    ),
    colorScheme: esquema,
    scaffoldBackgroundColor: p.fundo,
    appBarTheme: AppBarTheme(
      backgroundColor: p.fundo,
      scrolledUnderElevation: 0,
      titleSpacing: 4,
      foregroundColor: p.texto,
      titleTextStyle: display(26, cor: p.texto),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Cores.lima,
        foregroundColor: Cores.tinta,
        minimumSize: const Size(64, 54),
        shape: _controle,
        textStyle: const TextStyle(
          fontFamily: 'Manrope',
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        backgroundColor: p.suave,
        foregroundColor: p.sobreSuave,
        side: BorderSide.none,
        minimumSize: const Size(64, 48),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        shape: _controle,
        textStyle: const TextStyle(
          fontFamily: 'Manrope',
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: Cores.lima,
      foregroundColor: Cores.tinta,
      elevation: 4,
      highlightElevation: 8,
      shape: _controle,
    ),
    chipTheme: ChipThemeData(
      color: fundoDoChip,
      side: BorderSide.none,
      shape: _controle,
      showCheckmark: false,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      labelStyle: TextStyle(
        fontFamily: 'Manrope',
        fontSize: 15,
        fontWeight: FontWeight.w500,
        color: textoDoChip,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        shape: _controle,
        textStyle: const TextStyle(
          fontFamily: 'Manrope',
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    iconButtonTheme: const IconButtonThemeData(
      style: ButtonStyle(shape: WidgetStatePropertyAll(_controle)),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        shape: const WidgetStatePropertyAll(_controle),
        side: const WidgetStatePropertyAll(BorderSide.none),
        minimumSize: const WidgetStatePropertyAll(Size(64, 52)),
        backgroundColor: fundoDoChip,
        foregroundColor: textoDoChip,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.campo,
      border: borda,
      enabledBorder: borda,
      focusedBorder: borda.copyWith(
        borderSide: BorderSide(color: esquema.primary, width: 3),
      ),
      errorBorder: borda.copyWith(borderSide: BorderSide(color: p.alerta)),
      labelStyle: TextStyle(color: p.secundario),
    ),
    checkboxTheme: CheckboxThemeData(
      shape: const CircleBorder(),
      side: BorderSide(color: p.contorno, width: 2),
    ),
    cardTheme: CardThemeData(
      color: p.superficie,
      elevation: 0,
      shape: _cartao,
      margin: EdgeInsets.zero,
    ),
    canvasColor: p.superficie,
    shadowColor: _sombra,
    dividerTheme: DividerThemeData(color: p.trilho, thickness: 1, space: 1),
    popupMenuTheme: PopupMenuThemeData(
      color: p.superficie,
      elevation: 8,
      shadowColor: _sombra,
      surfaceTintColor: Colors.transparent,
      shape: _controle,
    ),
    menuTheme: MenuThemeData(
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(p.superficie),
        elevation: const WidgetStatePropertyAll(8),
        shadowColor: const WidgetStatePropertyAll(_sombra),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        shape: const WidgetStatePropertyAll(_controle),
      ),
    ),
    listTileTheme: ListTileThemeData(
      contentPadding: const EdgeInsets.symmetric(horizontal: 20),
      iconColor: p.secundario,
      minLeadingWidth: 28,
      leadingAndTrailingTextStyle: estiloValor.copyWith(
        fontFamily: 'Manrope',
        color: p.texto,
      ),
    ),
    dialogTheme: DialogThemeData(
      titleTextStyle: display(22, cor: p.texto),
      backgroundColor: p.superficie,
      surfaceTintColor: Colors.transparent,
      elevation: 16,
      shadowColor: _sombra,
      shape: _cartao,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.superficie,
      modalBackgroundColor: p.superficie,
      surfaceTintColor: Colors.transparent,
      elevation: 12,
      modalElevation: 12,
      shadowColor: _sombra,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(raioCartao)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: p.painel,
      contentTextStyle: TextStyle(
        fontFamily: 'Manrope',
        fontSize: 15,
        color: p.painelTexto,
      ),
      actionTextColor: Cores.lima,
      elevation: 6,
      shape: _controle,
    ),
  );
}

/// Barra de progresso dos blocos e listas.
class Barra extends StatelessWidget {
  const Barra({
    super.key,
    required this.valor,
    required this.cor,
    required this.trilho,
    this.altura = 8,
  });

  final double valor;
  final Color cor;
  final Color trilho;
  final double altura;

  @override
  Widget build(BuildContext context) => LinearProgressIndicator(
    value: valor.clamp(0, 1).toDouble(),
    minHeight: altura,
    color: cor,
    backgroundColor: trilho,
    borderRadius: BorderRadius.circular(altura / 2),
  );
}

/// Bloco de cor chapada; o texto dentro já sai legível.
class Bloco extends StatelessWidget {
  const Bloco({
    super.key,
    required this.cor,
    required this.child,
    this.aoTocar,
    this.padding = const EdgeInsets.all(20),
  });

  final Color cor;
  final Widget child;
  final VoidCallback? aoTocar;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Material(
    color: cor,
    shape: _cartao,
    clipBehavior: Clip.antiAlias,
    textStyle: Theme.of(
      context,
    ).textTheme.bodyMedium!.copyWith(color: sobre(cor), fontSize: 14),
    child: InkWell(
      onTap: aoTocar,
      child: Padding(padding: padding, child: child),
    ),
  );
}

/// O painel escuro do topo, com um brilho da cor da marca no canto.
BoxDecoration decoracaoDoPainel(Paleta p) => BoxDecoration(
  borderRadius: BorderRadius.circular(raioCartao),
  color: p.painel,
  gradient: !degradeGeral
      ? null
      : RadialGradient(
          center: Alignment.topRight,
          radius: 1.3,
          colors: [
            Color.alphaBlend(Cores.lima.withValues(alpha: .16), p.painel),
            p.painel,
          ],
        ),
  boxShadow: const [
    BoxShadow(color: Color(0x400D0F14), blurRadius: 20, offset: Offset(0, 8)),
  ],
);

/// Cartão branco com cantos leves e sombra suave.
class Caixa extends StatelessWidget {
  const Caixa({
    super.key,
    required this.child,
    this.aoTocar,
    this.padding = const EdgeInsets.fromLTRB(16, 12, 16, 12),
    this.decoracao,
  });

  final Widget child;
  final VoidCallback? aoTocar;
  final EdgeInsets padding;

  /// Fundo no lugar da superfície, como um gradiente.
  final Decoration? decoracao;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      borderRadius: BorderRadius.all(Radius.circular(raioCartao)),
      boxShadow: sombraCartao,
    ),
    child: Material(
      color: decoracao == null ? context.paleta.superficie : Colors.transparent,
      shape: _cartao,
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: decoracao,
        child: InkWell(
          onTap: aoTocar,
          child: Padding(padding: padding, child: child),
        ),
      ),
    ),
  );
}

/// Respiro no fim das listas.
const folgaDaBarra = 32.0;

/// Rodapé com a ação da tela; sobe com o teclado.
class Rodape extends StatelessWidget {
  const Rodape({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: SafeArea(
      minimum: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      child: child,
    ),
  );
}

/// Quadradinho da cor do membro.
class Marca extends StatelessWidget {
  const Marca(this.cor, {super.key, this.lado = 12});

  final Color cor;
  final double lado;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: cor,
      borderRadius: BorderRadius.circular(lado / 4),
    ),
    child: SizedBox.square(dimension: lado),
  );
}

/// Conteúdo dos formulários que sobem de baixo.
class FolhaDeBaixo extends StatelessWidget {
  const FolhaDeBaixo({super.key, required this.titulo, required this.filhos});

  final String titulo;
  final List<Widget> filhos;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      20,
      20,
      20,
      20 +
          MediaQuery.viewInsetsOf(context).bottom +
          MediaQuery.viewPaddingOf(context).bottom,
    ),
    child: SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Text(titulo, style: display(22)),
          ...filhos,
        ],
      ),
    ),
  );
}

/// Título das folhas de opções que sobem de baixo.
class TituloFolha extends StatelessWidget {
  const TituloFolha(this.texto, {super.key});

  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
    child: Align(
      alignment: Alignment.centerLeft,
      child: Text(texto, style: display(20)),
    ),
  );
}
