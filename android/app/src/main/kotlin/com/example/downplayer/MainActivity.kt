package com.example.downplayer // Verifique se este é o seu pacote correto!

import android.os.Bundle
import android.os.Environment
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import com.yausername.ffmpeg.FFmpeg
import com.yausername.youtubedl_android.YoutubeDL
import com.yausername.youtubedl_android.YoutubeDLRequest
import kotlinx.coroutines.*
import java.io.File

class MainActivity: FlutterActivity() {
    private val CHANNEL = "com.example.downplayer/downloader"
    private val job = Job()
    private val scope = CoroutineScope(Dispatchers.IO + job)

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        
        // Atualização Silenciosa em Background ao abrir o aplicativo
        scope.launch {
            try {
                // 1. Prepara a base primeiro
                YoutubeDL.getInstance().init(applicationContext)
                FFmpeg.getInstance().init(applicationContext)
                println(">>> yt-dlp: Motor base carregado.")
                
                // 2. Vai à internet buscar as chaves mais recentes (Sem o UpdateChannel)
                YoutubeDL.getInstance().updateYoutubeDL(applicationContext)
                println(">>> yt-dlp: Atualizado com sucesso para a última versão!")
            } catch (e: Exception) {
                println(">>> yt-dlp Aviso Background: ${e.message}")
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            if (call.method == "startDownload") {
                val url = call.argument<String>("url")
                if (url != null) {
                    scope.launch {
                        executeDownload(url, result)
                    }
                } else {
                    result.error("URL_INVALIDA", "URL não fornecida", null)
                }
            } else {
                result.notImplemented()
            }
        }
    }

    private suspend fun executeDownload(url: String, result: MethodChannel.Result) {
        try {
            // ========================================================
            // A BLINDAGEM CONTRA "INSTANCE NOT INITIALIZED"
            // Garante que é fisicamente impossível o motor não estar pronto
            // caso o utilizador clique em "Baixar" muito rápido.
            // ========================================================
            YoutubeDL.getInstance().init(applicationContext)
            FFmpeg.getInstance().init(applicationContext)

            val musicDir = File(getExternalFilesDir(Environment.DIRECTORY_MUSIC), "Downloads")

            if (!musicDir.exists()) musicDir.mkdirs()

            // Opções inspiradas diretamente no ficheiro DownloaderV2 do Seal
            val request = YoutubeDLRequest(url).apply {
                addOption("-f", "bestaudio/best") // Previne Erro de formato ausente (Obrigatório!)
                addOption("-x") // Extrai áudio
                addOption("--audio-format", "m4a") // Formato universal
                addOption("--audio-quality", "0") // Melhor qualidade possível
                addOption("--no-mtime") // Evita erro de permissões na data do ficheiro (Android)
                addOption("-o", "${musicDir.absolutePath}/%(title)s.%(ext)s")
                addOption("--restrict-filenames") // Remove caracteres especiais (emojis/acentos) que baralham a gravação
            }

            YoutubeDL.getInstance().execute(request, "FlutterDownload") { progress, _, _ ->
                println(">>> Kotlin baixando: $progress%") 
            }

           withContext(Dispatchers.Main) {
    // Agora devolvemos APENAS o caminho limpo da pasta para o Flutter saber onde está
    result.success(musicDir.absolutePath)
}
        } catch (e: Exception) {
            withContext(Dispatchers.Main) {
                result.error("ERRO_DOWNLOAD", e.message ?: "Erro desconhecido", null)
            }
        }
    }

    override fun onDestroy() {
        super.onDestroy()
        job.cancel()
    }
}