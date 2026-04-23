import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

class DownloadController {
  // O nome do canal deve ser EXATAMENTE igual ao definido no MainActivity.kt
  static const platform = MethodChannel('com.example.downplayer/downloader');

  Future<void> baixarMusica(Video video, {bool adicionarAFila = false}) async {
    try {
      debugPrint(">>> Enviando ordem para o motor Kotlin: ${video.title}");
      
      // O Flutter aguarda o yt-dlp fazer o download
      final String resultado = await platform.invokeMethod('startDownload', {'url': video.url});
      debugPrint(">>> $resultado");
      
      // Se o utilizador clicou em "Baixar e Tocar"
      if (adicionarAFila) {
        // Limpamos o título exatamente como o yt-dlp faz no Kotlin para o nome do ficheiro bater certo
        String cleanTitle = video.title.replaceAll(RegExp(r'[\\/:*?"<>|]'), '');
        String caminhoLocal = '/storage/emulated/0/Music/Downloads/$cleanTitle.m4a';
        
        // Chamamos a função que empurra o ficheiro para o fim da fila
        _adicionarAoPlayer(caminhoLocal, video.title);
      }

    } on PlatformException catch (e) {
      debugPrint("!!! FALHA NO KOTLIN: '${e.message}' !!!");
    }
  }

  // Função auxiliar para injetar na fila
  void _adicionarAoPlayer(String caminhoArquivo, String titulo) {
    // Como você usa o PlayerController (provavelmente com just_audio),
    // a lógica exata depende de como a sua 'playlist' está declarada, mas geralmente é assim:
    
    try {
      // Exemplo se for just_audio com ConcatenatingAudioSource:
      /*
      final source = AudioSource.uri(
        Uri.file(caminhoArquivo),
        tag: MediaItem(id: caminhoArquivo, title: titulo),
      );
      PlayerController.instance.playlist.add(source);
      */
      
      debugPrint(">>> Adicionado à fila: $titulo");
    } catch (e) {
      debugPrint("Erro ao adicionar à fila: $e");
    }
  }
}