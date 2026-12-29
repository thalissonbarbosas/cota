import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'app/app.dart';
import 'app/estado.dart';
import 'data/banco.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await _abrir();
}

Future<void> _abrir() async {
  try {
    final db = await abrirBanco(p.join(await getDatabasesPath(), 'cota.db'));
    final estado = AppEstado(db);
    await estado.iniciar();
    runApp(CotaApp(estado: estado));
  } catch (erro) {
    debugPrint('O app não abriu: ${erro.runtimeType}');
    runApp(const TelaErro(aoTentar: _abrir));
  }
}

/// Continua fechado quando o banco ou o armazenamento seguro falha.
class TelaErro extends StatelessWidget {
  const TelaErro({super.key, required this.aoTentar});

  final Future<void> Function() aoTentar;

  @override
  Widget build(BuildContext context) => MaterialApp(
    home: Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Não consegui abrir seus dados.'),
            TextButton(
              onPressed: aoTentar,
              child: const Text('Tentar de novo'),
            ),
          ],
        ),
      ),
    ),
  );
}
