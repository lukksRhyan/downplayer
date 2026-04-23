package com.example.downplayer // Verifique se este é o seu pacote correto!

import android.os.Bundle
import android.os.Environment
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.EventChannel // <-- NOVO IMPORT
import com.yausername.ffmpeg.FFmpeg
import com.yausername.youtubedl_android.YoutubeDL
import com.yausername.youtubedl_android.YoutubeDLRequest
import kotlinx.coroutines.*
import java.io.File

class MainActivity: FlutterActivity() {
    private val CHANNEL = "com.example.downplayer/downloader"
    private val PROGRESS_CHANNEL = "com.example.downplayer/progress" // <-- NOVO CANAL
    private var progressSink: EventChannel.EventSink? = null // <-- TRANSMISSOR

    private val job = Job()
    private val scope = CoroutineScope(Dispatchers.IO + job)

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        
        scope.launch {
            try {
                YoutubeDL.getInstance().init(applicationContext)
                FFmpeg.getInstance().init(applicationContext)
                YoutubeDL.getInstance().updateYoutubeDL(applicationContext)
            } catch (e: Exception) {
                println(">>> yt-dlp Aviso Background: ${e.message}")
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // ==========================================
        // OUVINTE CONTÍNUO PARA O PROGRESSO
        // ==========================================
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, PROGRESS_CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    progressSink = events
                }
                override fun onCancel(arguments: Any?) {
                    progressSink = null
                }
            }
        )

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            if (call.method == "startDownload") {
                val url = call.argument<String>("url")
                val title = call.argument<String>("title") ?: "audio"
                if (url != null) {
                    scope.launch {
                        executeDownload(url, title, result)
                    }
                } else {
                    result.error("URL_INVALIDA", "URL não fornecida", null)
                }
            } else {
                result.notImplemented()
            }
        }
    }

    private suspend fun executeDownload(url: String, title: String, result: MethodChannel.Result) {
        try {
            YoutubeDL.getInstance().init(applicationContext)
            FFmpeg.getInstance().init(applicationContext)

            val musicDir = File(getExternalFilesDir(Environment.DIRECTORY_MUSIC), "Downloads")
            if (!musicDir.exists()) musicDir.mkdirs()

            val request = YoutubeDLRequest(url).apply {
                addOption("-f", "bestaudio/best")
                addOption("-x") 
                addOption("--audio-format", "mp3") 
                addOption("--audio-quality", "0") 
                addOption("--no-mtime")
                addOption("--embed-thumbnail")
                addOption("--add-metadata")    
                addOption("-o", "${musicDir.absolutePath}/${title}.%(ext)s") 
            }

            YoutubeDL.getInstance().execute(request, "FlutterDownload") { progress, _, _ ->
                // ==========================================
                // ENVIA A PERCENTAGEM PARA O FLUTTER!
                // ==========================================
                scope.launch(Dispatchers.Main) {
                    progressSink?.success(progress.toDouble())
                }
            }

            withContext(Dispatchers.Main) {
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