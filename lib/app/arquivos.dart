import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Maior backup ou planilha que o app abre: acima disso, nem lê o arquivo.
const tamanhoMaximoDoArquivo = 64 * 1024 * 1024;

/// Acesso a arquivos do aparelho, trocável nos testes.
abstract interface class Arquivos {
  Future<Uint8List?> escolher();
  Future<void> compartilhar(String nome, Uint8List bytes);
}

class ArquivosDoAparelho implements Arquivos {
  const ArquivosDoAparelho();

  @override
  Future<Uint8List?> escolher() async {
    try {
      final f = await FilePicker.pickFile();
      if (f == null) return null;
      final tamanho = f.lengthSync() ?? await f.length();
      if (tamanho == null || tamanho > tamanhoMaximoDoArquivo) {
        throw const FileSystemException('Arquivo grande demais.');
      }
      return await f.readAsBytes();
    } finally {
      await FilePicker.clearTemporaryFiles();
    }
  }

  @override
  Future<void> compartilhar(String nome, Uint8List bytes) async {
    final pasta = await getTemporaryDirectory();
    await for (final f in pasta.list(recursive: true, followLinks: false)) {
      if (f is File && RegExp(r'\.(finbackup|csv)$').hasMatch(f.path)) {
        await f.delete();
      }
    }
    final arquivo = File(p.join(pasta.path, nome));
    await arquivo.writeAsBytes(bytes, flush: true);
    await SharePlus.instance.share(ShareParams(files: [XFile(arquivo.path)]));
  }
}
