import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PlayerController {
  static final PlayerController instance = PlayerController._internal();
  factory PlayerController() => instance;

  final AudioPlayer audioPlayer = AudioPlayer();
  final OnAudioQuery _audioQuery = OnAudioQuery();

  final ValueNotifier<SongModel?> currentSong = ValueNotifier<SongModel?>(null);
  final ValueNotifier<List<SongModel>> songsNotifier = ValueNotifier([]);
  
  // --- NOTIFIERS PARA AS PLAYLISTS INTELIGENTES ---
  final ValueNotifier<List<String>> favoritesNotifier = ValueNotifier([]);
  List<String> recentIds = [];
  Map<String, int> playCounts = {};

  List<SongModel> currentQueue = [];
  ConcatenatingAudioSource? _currentPlaylist;

  // Variáveis para a regra dos 5 segundos
  int? _trackedSongId;
  bool _counted5s = false;

  PlayerController._internal() {
    // Escuta a mudança de música
    audioPlayer.currentIndexStream.listen((index) {
      if (index != null && index < currentQueue.length) {
        currentSong.value = currentQueue[index];
        final newId = currentQueue[index].id;
        
        // Se for uma música diferente, regista o histórico imediato
        if (_trackedSongId != newId) {
          _trackedSongId = newId;
          _counted5s = false;
          _addToRecent(newId.toString());
        }
      }
    });

    // Escuta o tempo a passar para validar os 5 segundos
    audioPlayer.positionStream.listen((pos) {
      if (!_counted5s && pos.inSeconds >= 5 && _trackedSongId != null) {
        _counted5s = true;
        _incrementPlayCount(_trackedSongId.toString());
      }
    });
  }

  // ==========================================
  // INICIALIZAÇÃO E PREFERÊNCIAS
  // ==========================================
  Future<void> loadSongs() async {
    try {
      bool hasPermission = await _audioQuery.permissionsStatus();
      if (!hasPermission) hasPermission = await _audioQuery.permissionsRequest();
      if (!hasPermission) return;

      List<SongModel> fetchedSongs = await _audioQuery.querySongs(
        sortType: null,
        orderType: OrderType.ASC_OR_SMALLER,
        uriType: UriType.EXTERNAL,
        ignoreCase: true,
      );

      fetchedSongs = fetchedSongs.where((song) {
        final isMusic = song.isMusic == true;
        final isPodcast = song.isPodcast == true;
        final duration = song.duration ?? 0;
        return (isMusic || isPodcast) || duration > 15000;
      }).toList();

      songsNotifier.value = fetchedSongs;
      
      // Carrega os dados guardados (Favoritos, Histórico, etc.)
      await _loadPreferences();

    } catch (e) {
      debugPrint("Erro ao carregar as músicas: $e");
    }
  }

  Future<void> _loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    favoritesNotifier.value = prefs.getStringList('favorites') ?? [];
    recentIds = prefs.getStringList('recentIds') ?? [];
    
    String? countsJson = prefs.getString('playCounts');
    if (countsJson != null) {
      Map<String, dynamic> decoded = jsonDecode(countsJson);
      playCounts = decoded.map((k, v) => MapEntry(k, v as int));
    }
  }

  // ==========================================
  // LÓGICA DAS PLAYLISTS INTELIGENTES
  // ==========================================

  void toggleFavorite(String id) async {
    final prefs = await SharedPreferences.getInstance();
    final list = List<String>.from(favoritesNotifier.value);
    
    if (list.contains(id)) {
      list.remove(id);
    } else {
      list.add(id);
    }
    
    favoritesNotifier.value = list;
    await prefs.setStringList('favorites', list);
  }

  void _addToRecent(String id) async {
    final prefs = await SharedPreferences.getInstance();
    recentIds.remove(id); // Remove se já existir para colocar no topo
    recentIds.insert(0, id);
    if (recentIds.length > 100) recentIds.removeLast(); // Limita o histórico a 100 músicas
    await prefs.setStringList('recentIds', recentIds);
  }

  void _incrementPlayCount(String id) async {
    final prefs = await SharedPreferences.getInstance();
    playCounts[id] = (playCounts[id] ?? 0) + 1;
    await prefs.setString('playCounts', jsonEncode(playCounts));
    debugPrint(">>> A música $id tocou por 5 segundos! Total de reproduções: ${playCounts[id]}");
  }

  // GETTERS PARA AS LISTAS PRONTAS
  List<SongModel> get favoriteSongs => songsNotifier.value
      .where((s) => favoritesNotifier.value.contains(s.id.toString()))
      .toList();

  List<SongModel> get recentlyPlayedSongs {
    List<SongModel> list = [];
    for (var id in recentIds) {
      final song = songsNotifier.value.where((s) => s.id.toString() == id).firstOrNull;
      if (song != null) list.add(song);
    }
    return list;
  }

  List<SongModel> get mostPlayedSongs {
    var list = songsNotifier.value.where((s) => playCounts.containsKey(s.id.toString())).toList();
    list.sort((a, b) => (playCounts[b.id.toString()] ?? 0).compareTo(playCounts[a.id.toString()] ?? 0));
    return list;
  }

  List<SongModel> get recentlyAddedSongs {
    // O dateAdded do OnAudioQuery geralmente vem em segundos
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final oneDayAgo = now - 86400; // Menos 24 horas (em segundos)
    
    var list = songsNotifier.value.where((s) => (s.dateAdded ?? 0) >= oneDayAgo).toList();
    // Ordena da mais recente para a mais antiga
    list.sort((a, b) => (b.dateAdded ?? 0).compareTo(a.dateAdded ?? 0));
    return list;
  }

  // ==========================================
  // REPRODUÇÃO E CONTROLOS DE FILA
  // ==========================================
  
  Future<void> playQueue(List<SongModel> songs, {int initialIndex = 0}) async {
    // Usamos List.from para desvincular a lista e podermos adicionar itens dinamicamente
    currentQueue = List.from(songs); 
    
    final audioSources = songs.map((song) {
      if (song.uri != null) {
        return AudioSource.uri(Uri.parse(song.uri!), tag: song);
      } else {
        return AudioSource.file(song.data, tag: song);
      }
    }).toList();

    // Guardamos a referência da playlist atual na variável
    _currentPlaylist = ConcatenatingAudioSource(children: audioSources);
    try {
      await audioPlayer.setAudioSource(_currentPlaylist!, initialIndex: initialIndex, initialPosition: Duration.zero);
      audioPlayer.play();
    } catch (e) {
      debugPrint("Erro ao reproduzir fila: $e");
    }
  }

  // NOVO MÉTODO: Injeta uma música no fim da fila sem parar o que está a tocar!
  Future<void> addToQueue(SongModel song) async {
    currentQueue.add(song); // Adiciona na memória da interface
    
    final source = song.uri != null
        ? AudioSource.uri(Uri.parse(song.uri!), tag: song)
        : AudioSource.file(song.data, tag: song);

    // Se já estiver algo a tocar, injetamos silenciosamente
    if (_currentPlaylist != null) {
      await _currentPlaylist!.add(source);
      debugPrint(">>> ${song.title} adicionada ao fim da fila!");
    } else {
      // Se não houver nada a tocar (segurança), começa uma fila nova
      playQueue([song]);
    }
  }

  Future<void> skipToNext() async {
    if (audioPlayer.hasNext) await audioPlayer.seekToNext();
  }

  Future<void> skipToPrevious() async {
    if (audioPlayer.position > const Duration(seconds: 3)) {
      await audioPlayer.seek(Duration.zero);
    } else {
      if (audioPlayer.hasPrevious) {
        await audioPlayer.seekToPrevious();
      } else {
        await audioPlayer.seek(Duration.zero);
      }
    }
  }

  void toggleShuffle() {
    audioPlayer.setShuffleModeEnabled(!audioPlayer.shuffleModeEnabled);
  }

  void toggleRepeat() {
    final currentMode = audioPlayer.loopMode;
    if (currentMode == LoopMode.off) {
      audioPlayer.setLoopMode(LoopMode.all);
    } else if (currentMode == LoopMode.all) {
      audioPlayer.setLoopMode(LoopMode.one);
    } else {
      audioPlayer.setLoopMode(LoopMode.off);
    }
  }
}