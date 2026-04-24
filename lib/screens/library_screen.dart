import 'package:downplayer/controllers/player_controller.dart';
import 'package:downplayer/screens/albums_tab.dart';
import 'package:downplayer/screens/download_tab.dart';
import 'package:downplayer/screens/playlists_tab.dart';
import 'package:downplayer/screens/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:permission_handler/permission_handler.dart';

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  bool _hasPermission = false;

  // --- VARIÁVEIS DE PESQUISA E ORDENAÇÃO ---
  bool _isSearching = false;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _currentSortOption = 'Data (Mais recentes)'; // Opção padrão

  @override
  void initState() {
    super.initState();
    _checkPermissions();
  }

  Future<void> _checkPermissions() async {
    var status = await Permission.audio.status;
    if (status.isDenied) {
      status = await Permission.audio.request();
    }
    if (status.isDenied || status.isPermanentlyDenied) {
      var storageStatus = await Permission.storage.status;
      if (storageStatus.isDenied) {
        storageStatus = await Permission.storage.request();
      }
      setState(() => _hasPermission = storageStatus.isGranted);
    } else {
      setState(() => _hasPermission = status.isGranted);
    }

    if (_hasPermission) {
      PlayerController.instance.loadSongs();
    }
  }

  // ==========================================
  // MOTOR DE BUSCA E ORDENAÇÃO INTELIGENTE
  // ==========================================

  // 1. Função para remover acentos e deixar minúsculo
  String _normalizeString(String str) {
    const comAcento = 'ÀÁÂÃÄÅàáâãäåÒÓÔÕÕÖØòóôõöøÈÉÊËèéêëðÇçÐÌÍÎÏìíîïÙÚÛÜùúûüÑñŠšŸÿýŽž';
    const semAcento = 'AAAAAAaaaaaaOOOOOOOooooooEEEEeeeeeCcDIIIIiiiiUUUUuuuuNnSsYyyZz';
    String res = str;
    for (int i = 0; i < comAcento.length; i++) {
      res = res.replaceAll(comAcento[i], semAcento[i]);
    }
    return res.toLowerCase().trim();
  }

  // 2. A Mágica do Filtro
  List<SongModel> _processSongs(List<SongModel> allSongs) {
    List<SongModel> processedList = List.from(allSongs);

    // --- LÓGICA DE PESQUISA COM RANKING ---
    if (_isSearching && _searchQuery.isNotEmpty) {
      final queryWords = _normalizeString(_searchQuery).split(' ').where((w) => w.isNotEmpty).toList();
      Map<int, int> scores = {}; // Guarda o "score" de cada música

      for (var song in processedList) {
        String normTitle = _normalizeString(song.title);
        String normArtist = _normalizeString(song.artist ?? '');
        String normAlbum = _normalizeString(song.album ?? '');

        int score = 0;

        // Bónus gigantesco se acertar o nome exato da música (ex: pesquisou "ficar por ficar")
        if (normTitle == _normalizeString(_searchQuery)) score += 50;

        // Distribui pontos por cada palavra encontrada
        for (var word in queryWords) {
          if (normTitle.contains(word)) score += 10; // Título vale mais
          if (normArtist.contains(word)) score += 5; // Artista vale médio
          if (normAlbum.contains(word)) score += 2;  // Álbum vale menos
        }

        // Se marcou algum ponto, entra na lista de resultados
        if (score > 0) {
          scores[song.id] = score;
        }
      }

      // Filtra apenas as que pontuaram e ordena da maior pontuação para a menor
      processedList = processedList.where((s) => scores.containsKey(s.id)).toList();
      processedList.sort((a, b) => scores[b.id]!.compareTo(scores[a.id]!));

      return processedList; // Quando estamos a pesquisar, ignoramos a ordenação normal
    }

    // --- LÓGICA DE ORDENAÇÃO NORMAL ---
    switch (_currentSortOption) {
      case 'Título (A-Z)':
        processedList.sort((a, b) => a.title.compareTo(b.title));
        break;
      case 'Título (Z-A)':
        processedList.sort((a, b) => b.title.compareTo(a.title));
        break;
      case 'Artista':
        processedList.sort((a, b) => (a.artist ?? '').compareTo(b.artist ?? ''));
        break;
      case 'Data (Mais recentes)':
        processedList.sort((a, b) => (b.dateAdded ?? 0).compareTo(a.dateAdded ?? 0));
        break;
      case 'Duração (Maiores)':
        processedList.sort((a, b) => (b.duration ?? 0).compareTo(a.duration ?? 0));
        break;
    }

    return processedList;
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 5,
      child: Scaffold(
        appBar: AppBar(
          // Alterna entre o título normal e a barra de pesquisa
          title: _isSearching
              ? TextField(
                  controller: _searchController,
                  autofocus: true,
                  decoration: const InputDecoration(
                    hintText: 'Música, artista ou álbum...',
                    border: InputBorder.none,
                  ),
                  onChanged: (value) {
                    setState(() {
                      _searchQuery = value;
                    });
                  },
                )
              : const Text('Biblioteca', style: TextStyle(fontWeight: FontWeight.bold)),
          elevation: 0,
          actions: [
            // Botão da Lupa (Abre/Fecha a pesquisa)
            IconButton(
              icon: Icon(_isSearching ? Icons.close : Icons.search),
              onPressed: () {
                setState(() {
                  _isSearching = !_isSearching;
                  if (!_isSearching) {
                    _searchController.clear();
                    _searchQuery = '';
                  }
                });
              },
            ),
            
            // Botão de Ordenação (Oculto durante a pesquisa)
            if (!_isSearching)
              PopupMenuButton<String>(
                icon: const Icon(Icons.sort),
                tooltip: 'Ordenar músicas',
                onSelected: (String result) {
                  setState(() {
                    _currentSortOption = result;
                  });
                },
                itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
                  const PopupMenuItem<String>(value: 'Data (Mais recentes)', child: Text('Data (Mais recentes)')),
                  const PopupMenuItem<String>(value: 'Título (A-Z)', child: Text('Título (A-Z)')),
                  const PopupMenuItem<String>(value: 'Título (Z-A)', child: Text('Título (Z-A)')),
                  const PopupMenuItem<String>(value: 'Artista', child: Text('Artista')),
                  const PopupMenuItem<String>(value: 'Duração (Maiores)', child: Text('Duração (Maiores)')),
                ],
              ),
              
            IconButton(
              icon: const Icon(Icons.more_vert),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const SettingsScreen())),
            ),
          ],
          bottom: const TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(text: 'MÚSICAS'),
              Tab(text: 'ÁLBUNS'),
              Tab(text: 'ARTISTAS'),
              Tab(text: 'PLAYLISTS'),
              Tab(text: 'DOWNLOADS'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _buildSongsList(),
            const AlbumsTab(),
            const Center(child: Text('Artistas')),
            const PlaylistsTab(),
            const DownloadTab(),
          ],
        ),
      ),
    );
  }

  Widget _buildSongsList() {
    if (!_hasPermission) {
      return const Center(
        child: Text('Permissão de armazenamento negada.\nPor favor, permita nas configurações.', textAlign: TextAlign.center),
      );
    }

    return ValueListenableBuilder<List<SongModel>>(
      valueListenable: PlayerController.instance.songsNotifier,
      builder: (context, allSongs, child) {
        if (allSongs.isEmpty) {
          return const Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 16),
                Text('A procurar músicas...'),
              ],
            )
          );
        }

        // Passa a lista bruta para o nosso motor de ordenação/pesquisa
        final displaySongs = _processSongs(allSongs);

        if (displaySongs.isEmpty) {
          return const Center(child: Text('Nenhuma música encontrada com esta pesquisa.'));
        }

        return ListView.builder(
          padding: const EdgeInsets.only(bottom: 80),
          itemCount: displaySongs.length,
          itemBuilder: (context, index) {
            SongModel song = displaySongs[index];

            return ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              leading: QueryArtworkWidget(
                id: song.id,
                type: ArtworkType.AUDIO,
                nullArtworkWidget: Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Icon(Icons.music_note, color: Colors.grey),
                ),
              ),
              title: Text(
                song.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w500),
              ),
              subtitle: Text(
                song.artist ?? 'Artista Desconhecido',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: IconButton(
                icon: const Icon(Icons.more_vert),
                onPressed: () {},
              ),
              onTap: () {
                // Muito importante: Agora passamos a lista processada para a fila!
                PlayerController.instance.playQueue(displaySongs, initialIndex: index);
              },
            );
          },
        );
      },
    );
  }
}