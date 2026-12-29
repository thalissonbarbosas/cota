import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'estado.dart';
import 'comeco/tela_comeco.dart';
import 'comeco/tela_primeiro_pin.dart';
import 'inicio.dart';
import 'mais/backup_diario.dart';
import 'seguranca/portao.dart';
import 'tema.dart';

class CotaApp extends StatelessWidget {
  const CotaApp({super.key, required this.estado});

  final AppEstado estado;

  @override
  Widget build(BuildContext context) {
    return Escopo(
      estado: estado,
      child: VoltarBloqueado(
        cadeado: estado.cadeado,
        child: BackupAoAbrir(
          estado: estado,
          child: ListenableBuilder(
            listenable: estado,
            builder: (context, _) => MaterialApp(
              themeMode: estado.tema,
              title: 'Cota',
              debugShowCheckedModeBanner: false,
              theme: temaCota(Brightness.light),
              darkTheme: temaCota(Brightness.dark),
              locale: const Locale('pt', 'BR'),
              supportedLocales: const [Locale('pt', 'BR')],
              localizationsDelegates: const [
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              builder: (context, child) =>
                  AnnotatedRegion<SystemUiOverlayStyle>(
                    value: Theme.of(context).brightness == Brightness.light
                        ? SystemUiOverlayStyle.dark
                        : SystemUiOverlayStyle.light,
                    child: Portao(cadeado: estado.cadeado, child: child!),
                  ),
              home: const _Raiz(),
            ),
          ),
        ),
      ),
    );
  }
}

class _Raiz extends StatelessWidget {
  const _Raiz();

  @override
  Widget build(BuildContext context) {
    final e = Escopo.de(context);
    if (!e.pronto) return const TelaComeco();
    return ListenableBuilder(
      listenable: e.cadeado,
      builder: (_, _) => e.cadeado.temPin
          ? const Inicio()
          : TelaPrimeiroPin(cadeado: e.cadeado),
    );
  }
}
