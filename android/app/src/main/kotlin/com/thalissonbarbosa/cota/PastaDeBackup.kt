package com.thalissonbarbosa.cota

import android.content.ContentResolver
import android.content.Intent
import android.net.Uri
import android.provider.DocumentsContract
import android.util.Log
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/** Lê e grava os backups automáticos numa pasta escolhida pelo usuário. */
class PastaDeBackup(
    private val contentResolver: () -> ContentResolver,
    private val naThreadPrincipal: (Runnable) -> Unit,
    private val abrirSeletor: () -> Unit,
) : MethodChannel.MethodCallHandler {
    private var aguardando: MethodChannel.Result? = null
    private val resolver get() = contentResolver()

    override fun onMethodCall(chamada: MethodCall, resposta: MethodChannel.Result) {
        when (chamada.method) {
            "escolher" -> {
                aguardando?.success(null)
                aguardando = resposta
                abrirSeletor()
            }
            "gravar", "listar", "apagar", "liberar" -> emSegundoPlano(chamada, resposta)
            else -> resposta.notImplemented()
        }
    }

    private fun emSegundoPlano(chamada: MethodCall, resposta: MethodChannel.Result) {
        Thread {
            try {
                val arvore = Uri.parse(chamada.argument<String>("uri") ?: throw IllegalArgumentException("uri"))
                val r: Any? = when (chamada.method) {
                    "gravar" -> {
                        gravar(arvore, nome(chamada), chamada.argument<ByteArray>("bytes") ?: throw IllegalArgumentException("bytes"))
                        null
                    }
                    "listar" -> filhos(arvore).keys.toList()
                    "apagar" -> {
                        filhos(arvore)[nome(chamada)]?.let { DocumentsContract.deleteDocument(resolver, it) }
                        null
                    }
                    else -> {
                        resolver.releasePersistableUriPermission(
                            arvore,
                            Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION,
                        )
                        null
                    }
                }
                naThreadPrincipal { resposta.success(r) }
            } catch (e: Exception) {
                Log.w("Cota", "Pasta de backup: ${e.javaClass.simpleName}")
                naThreadPrincipal { resposta.error("pasta", e.javaClass.simpleName, null) }
            }
        }.start()
    }

    /** Só nomes de backup automático; nada fora deles é gravado ou apagado. */
    private fun nome(chamada: MethodCall): String {
        val nome = chamada.argument<String>("nome") ?: throw IllegalArgumentException("nome")
        if (!Regex("^cota-auto-\\d{4}-\\d{2}-\\d{2}\\.finbackup$").matches(nome)) {
            throw IllegalArgumentException("nome")
        }
        return nome
    }

    /** Resposta do seletor de pastas; guarda o acesso para os próximos dias. */
    fun escolhida(uri: Uri?) {
        val resposta = aguardando ?: return
        aguardando = null
        if (uri == null) {
            resposta.success(null)
            return
        }
        try {
            resolver.takePersistableUriPermission(
                uri,
                Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION,
            )
            resposta.success(mapOf("uri" to uri.toString(), "nome" to nome(uri)))
        } catch (e: Exception) {
            resposta.error("pasta", e.javaClass.simpleName, null)
        }
    }

    private fun raiz(arvore: Uri): Uri = DocumentsContract.buildDocumentUriUsingTree(
        arvore,
        DocumentsContract.getTreeDocumentId(arvore),
    )

    private fun nome(arvore: Uri): String =
        resolver.query(
            raiz(arvore),
            arrayOf(DocumentsContract.Document.COLUMN_DISPLAY_NAME),
            null,
            null,
            null,
        )?.use { if (it.moveToFirst()) it.getString(0) else null } ?: "Pasta"

    private fun filhos(arvore: Uri): Map<String, Uri> {
        val lista = DocumentsContract.buildChildDocumentsUriUsingTree(
            arvore,
            DocumentsContract.getTreeDocumentId(arvore),
        )
        val r = mutableMapOf<String, Uri>()
        resolver.query(
            lista,
            arrayOf(
                DocumentsContract.Document.COLUMN_DOCUMENT_ID,
                DocumentsContract.Document.COLUMN_DISPLAY_NAME,
            ),
            null,
            null,
            null,
        )?.use {
            while (it.moveToNext()) {
                r[it.getString(1)] = DocumentsContract.buildDocumentUriUsingTree(arvore, it.getString(0))
            }
        }
        return r
    }

    /** Grava num temporário e só troca o do dia depois de gravar tudo. */
    private fun gravar(arvore: Uri, nome: String, bytes: ByteArray) {
        val temporario = "$nome.tmp"
        filhos(arvore)[temporario]?.let { DocumentsContract.deleteDocument(resolver, it) }
        val novo = DocumentsContract.createDocument(resolver, raiz(arvore), "application/octet-stream", temporario)
            ?: throw IllegalStateException("createDocument")
        try {
            (resolver.openOutputStream(novo, "w") ?: throw IllegalStateException("openOutputStream"))
                .use { it.write(bytes) }
        } catch (e: Exception) {
            DocumentsContract.deleteDocument(resolver, novo)
            throw e
        }
        filhos(arvore)[nome]?.let { DocumentsContract.deleteDocument(resolver, it) }
        DocumentsContract.renameDocument(resolver, novo, nome) ?: throw IllegalStateException("renameDocument")
    }
}
