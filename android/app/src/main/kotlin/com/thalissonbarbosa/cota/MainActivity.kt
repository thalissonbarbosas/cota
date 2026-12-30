package com.thalissonbarbosa.cota

import android.content.Intent
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.SystemClock
import android.provider.Settings
import android.view.WindowManager
import androidx.activity.result.ActivityResultLauncher
import androidx.activity.result.contract.ActivityResultContracts
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterFragmentActivity() {
    private val pasta: PastaDeBackup = PastaDeBackup(
        contentResolver = { contentResolver },
        naThreadPrincipal = ::runOnUiThread,
        abrirSeletor = { escolherPasta.launch(null) },
    )
    private val escolherPasta: ActivityResultLauncher<Uri?> =
        registerForActivityResult(ActivityResultContracts.OpenDocumentTree()) { pasta.escolhida(it) }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            setRecentsScreenshotEnabled(false)
        } else {
            // Antes do Android 13 não há como só tirar dos recentes: esconde a tela toda.
            window.setFlags(WindowManager.LayoutParams.FLAG_SECURE, WindowManager.LayoutParams.FLAG_SECURE)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "cota/pasta")
            .setMethodCallHandler(pasta)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "cota/relogio")
            .setMethodCallHandler { _, resposta ->
                resposta.success(
                    mapOf(
                        "ms" to SystemClock.elapsedRealtime(),
                        "boot" to Settings.Global.getInt(contentResolver, Settings.Global.BOOT_COUNT, 0),
                    ),
                )
            }
        if (BuildConfig.COM_ATUALIZADOR) MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "cota/atualizacao")
            .setMethodCallHandler { chamada, resposta ->
                when (chamada.method) {
                    "versao" -> resposta.success(versao())
                    "podeInstalar" -> resposta.success(
                        Build.VERSION.SDK_INT < Build.VERSION_CODES.O ||
                            packageManager.canRequestPackageInstalls(),
                    )
                    "pedirPermissao" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) startActivity(
                            Intent(
                                Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                Uri.parse("package:$packageName"),
                            ),
                        )
                        resposta.success(null)
                    }
                    "instalar" -> {
                        val caminho = chamada.argument<String>("caminho")
                        val esperada = chamada.argument<Number>("versao")?.toLong()
                        val arquivo = caminho?.let(::File)
                        val pasta = File(cacheDir, "atualizacao").canonicalPath + File.separator
                        if (arquivo == null || !arquivo.canonicalPath.startsWith(pasta) || !arquivo.exists()) {
                            resposta.error("arquivo", "APK fora da pasta de atualização", null)
                        } else if (esperada == null) {
                            resposta.error("assinatura", "APK não é do Cota", null)
                        } else {
                            // A conferência lê o APK inteiro: fora da thread principal.
                            Thread {
                                val ok = eDoCota(arquivo, esperada)
                                runOnUiThread {
                                    if (ok) {
                                        instalar(arquivo)
                                        resposta.success(null)
                                    } else {
                                        resposta.error("assinatura", "APK não é do Cota", null)
                                    }
                                }
                            }.start()
                        }
                    }
                    else -> resposta.notImplemented()
                }
            }
    }

    private fun versao(): Long {
        val info = packageManager.getPackageInfo(packageName, 0)
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            info.longVersionCode
        } else {
            @Suppress("DEPRECATION")
            info.versionCode.toLong()
        }
    }

    // Mesmo pacote, mesma versão do manifesto e mesma chave do app instalado.
    private fun eDoCota(arquivo: File, esperada: Long): Boolean {
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            PackageManager.GET_SIGNING_CERTIFICATES
        } else {
            @Suppress("DEPRECATION")
            PackageManager.GET_SIGNATURES
        }
        val novo = packageManager.getPackageArchiveInfo(arquivo.path, flags) ?: return false
        val atual = packageManager.getPackageInfo(packageName, flags)
        val versaoNova = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            novo.longVersionCode
        } else {
            @Suppress("DEPRECATION")
            novo.versionCode.toLong()
        }
        if (novo.packageName != packageName || versaoNova != esperada) return false
        val chaves = assinaturas(novo)
        return chaves.isNotEmpty() && chaves == assinaturas(atual)
    }

    private fun assinaturas(info: PackageInfo): Set<String> {
        val lista = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            info.signingInfo?.apkContentsSigners
        } else {
            @Suppress("DEPRECATION")
            info.signatures
        }
        return lista.orEmpty().map { it.toCharsString() }.toSet()
    }

    private fun instalar(arquivo: File) {
        val uri = FileProvider.getUriForFile(this, "$packageName.atualizacao", arquivo)
        startActivity(
            Intent(Intent.ACTION_VIEW)
                .setDataAndType(uri, "application/vnd.android.package-archive")
                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK),
        )
    }
}
