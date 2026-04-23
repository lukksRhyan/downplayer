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

  @override
  void initState() {
    super.initState();
    _checkPermissions();
  }

  // Verifica e solicita permissão de armazenamento ao usuário
  Future<void> _checkPermissions() async {
    var status = await Permission.audio.status;
    if (status.isDenied) {
      status = await Permission.audio.request();
    }
    
    // Fallback para Android 12 ou inferior
    if (status.isDenied || status.isPermanentlyDenied) {
      var storageStatus = await Permission.storage.status;
      if (storageStatus.isDenied) {
        storageStatus = await Permission.storage.request();
      }
      setState(() {
        _hasPermission = storageStatus.isGranted;
      });
    } else {
      setState(() {
        _hasPermission = status.isGranted;
      });
    }

    // =========================================================
    // A CORREÇÃO CRUCIAL 1: Alimentar a memória do aplicativo!
    // =========================================================
    if (_hasPermission) {
      PlayerController.instance.loadSongs();
    }
  }

 @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 5, 
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Biblioteca', style: TextStyle(fontWeight: FontWeight.bold)),
          elevation: 0,
          actions: [
            IconButton(icon: const Icon(Icons.search), onPressed: () {}),
            IconButton(icon: const Icon(Icons.sort), onPressed: () {}),
            IconButton(
              icon: const Icon(Icons.more_vert), 
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const SettingsScreen()))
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

  // =========================================================
  // A CORREÇÃO CRUCIAL 2: Lista Reativa (ValueListenableBuilder)
  // =========================================================
  Widget _buildSongsList() {
    if (!_hasPermission) {
      return const Center(
        child: Text(
          'Permissão de armazenamento negada.\nPor favor, permita nas configurações.',
          textAlign: TextAlign.center,
        ),
      );
    }

    // Agora o ecrã fica à escuta do controlador. Se o download acabar, o ecrã atualiza sozinho!
    return ValueListenableBuilder<List<SongModel>>(
      valueListenable: PlayerController.instance.songsNotifier,
      builder: (context, songs, child) {
        // Se a lista estiver vazia, pode estar a carregar ou não haver músicas
        if (songs.isEmpty) {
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

        return ListView.builder(
          padding: const EdgeInsets.only(bottom: 80), // Espaço para o mini player
          itemCount: songs.length,
          itemBuilder: (context, index) {
            SongModel song = songs[index];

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
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.more_vert),
                    onPressed: () {},
                  ),
                ],
              ),
              onTap: () {
                PlayerController.instance.playQueue(songs, initialIndex: index);
              },
            );
          },
        );
      },
    );
  }
}