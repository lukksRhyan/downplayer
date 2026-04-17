import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:on_audio_query/on_audio_query.dart';

class PlayerController {
  static final PlayerController instance = PlayerController._internal();
  factory PlayerController() => instance;

  final AudioPlayer audioPlayer = AudioPlayer();
  final ValueNotifier<SongModel?> currentSong = ValueNotifier<SongModel?>(null);

  // Guarda a fila de reprodução atual para referência
  List<SongModel> currentQueue = [];

  PlayerController._internal() {
    // Este Listener é o coração da fila: sempre que o just_audio muda de música
    // (seja por clique ou porque a anterior acabou), ele atualiza a interface gráfica!
    audioPlayer.currentIndexStream.listen((index) {
      if (index != null && index < currentQueue.length) {
        currentSong.value = currentQueue[index];
      }
    });
  }

  // Agora recebemos a LISTA COMPLETA e o ÍNDICE da música clicada
  Future<void> playQueue(List<SongModel> songs, {int initialIndex = 0}) async {
    currentQueue = songs;

    // Converte os SongModels (nativos do telemóvel) para AudioSources (que o just_audio entende)
    final audioSources = songs.map((song) {
      if (song.uri != null) {
        return AudioSource.uri(Uri.parse(song.uri!));
      } else {
        return AudioSource.file(song.data); // Fallback
      }
    }).toList();

    // Cria a Playlist contínua
    final playlist = ConcatenatingAudioSource(children: audioSources);

    try {
      // Injeta a fila no motor e diz para começar no índice da música que o utilizador clicou
      await audioPlayer.setAudioSource(
        playlist,
        initialIndex: initialIndex,
        initialPosition: Duration.zero,
      );
      audioPlayer.play();
    } catch (e) {
      debugPrint("Erro ao reproduzir fila de áudio: $e");
    }
  }

  // --- CONTROLOS DA FILA ---

  void skipToNext() {
    if (audioPlayer.hasNext) {
      audioPlayer.seekToNext();
    }
  }

  void skipToPrevious() {
    if (audioPlayer.hasPrevious) {
      audioPlayer.seekToPrevious();
    }
  }

  void toggleShuffle() {
    final isShuffle = audioPlayer.shuffleModeEnabled;
    audioPlayer.setShuffleModeEnabled(!isShuffle);
  }

  void toggleRepeat() {
    final currentMode = audioPlayer.loopMode;
    // Alterna entre: Desligado -> Repetir Tudo -> Repetir Uma -> Desligado
    if (currentMode == LoopMode.off) {
      audioPlayer.setLoopMode(LoopMode.all);
    } else if (currentMode == LoopMode.all) {
      audioPlayer.setLoopMode(LoopMode.one);
    } else {
      audioPlayer.setLoopMode(LoopMode.off);
    }
  }
}