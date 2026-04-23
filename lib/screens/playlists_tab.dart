import 'package:downplayer/controllers/player_controller.dart';
import 'package:downplayer/screens/smart_playlists_screen.dart';
import 'package:flutter/material.dart';
import 'package:on_audio_query/on_audio_query.dart';

class PlaylistsTab extends StatelessWidget {
  const PlaylistsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final OnAudioQuery audioQuery = OnAudioQuery();

    // Definição das nossas Smart Playlists (Fixas no topo)
    final List<Map<String, dynamic>> smartPlaylists = [
      {'title': 'Favoritas', 'icon': Icons.favorite_rounded, 'color': Colors.redAccent},
      {'title': 'Últimas tocadas', 'icon': Icons.history_rounded, 'color': Colors.blueAccent},
      {'title': 'Mais Tocadas', 'icon': Icons.trending_up_rounded, 'color': Colors.green},
      {'title': 'Últimas adicionadas', 'icon': Icons.library_add_rounded, 'color': Colors.orangeAccent},
    ];

    return FutureBuilder<List<PlaylistModel>>(
      future: audioQuery.queryPlaylists(
        sortType: null,
        orderType: OrderType.ASC_OR_SMALLER,
        uriType: UriType.EXTERNAL,
        ignoreCase: true,
      ),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        // Se houver erro ou não houver playlists, a lista userPlaylists fica vazia
        List<PlaylistModel> userPlaylists = [];
        if (snapshot.hasData && snapshot.data!.isNotEmpty) {
          userPlaylists = snapshot.data!;
        }

        // O tamanho total da lista é a soma das Smart Playlists + Playlists do Usuário
        int totalItems = smartPlaylists.length + userPlaylists.length;

        return ListView.builder(
          padding: const EdgeInsets.only(top: 8, bottom: 90), // Espaço para o Mini Player
          itemCount: totalItems,
          itemBuilder: (context, index) {
            
            // --- RENDERIZA AS SMART PLAYLISTS (Índices 0 a 3) ---
            if (index < smartPlaylists.length) {
              final smartItem = smartPlaylists[index];
              return ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                leading: Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    smartItem['icon'], 
                    color: smartItem['color'], 
                    size: 28
                  ),
                ),
                title: Text(
                  smartItem['title'],
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                subtitle: const Text('Playlist Automática'),
                onTap: () {
                  List<SongModel> selectedSongs = [];
                  if (smartItem['title'] == 'Favoritas') {
                    selectedSongs = PlayerController.instance.favoriteSongs;
                  } else if (smartItem['title'] == 'Últimas tocadas') {
                    selectedSongs = PlayerController.instance.recentlyPlayedSongs;
                  } else if (smartItem['title'] == 'Mais Tocadas') {
                    selectedSongs = PlayerController.instance.mostPlayedSongs;
                  } else if (smartItem['title'] == 'Últimas adicionadas') {
                    selectedSongs = PlayerController.instance.recentlyAddedSongs;
                  }

                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => SmartPlaylistScreen(
                        title: smartItem['title'],
                        songs: selectedSongs,
                      ),
                    ),
                  );
                },
              );
            }

            // --- RENDERIZA AS PLAYLISTS NORMAIS DO USUÁRIO (Índices 4 em diante) ---
            
            // Ajustamos o índice para pegar a playlist correta na lista do MediaStore
            final userIndex = index - smartPlaylists.length;
            final playlist = userPlaylists[userIndex];

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Adiciona um divisor visual sutil antes de começar as playlists do usuário
                if (userIndex == 0) ...[
                  const Padding(
                    padding: EdgeInsets.only(left: 16, top: 16, bottom: 8),
                    child: Text(
                      'MINHAS PLAYLISTS',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.2,
                        color: Colors.grey,
                      ),
                    ),
                  ),
                ],
                
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  leading: Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: QueryArtworkWidget(
                      id: playlist.id,
                      type: ArtworkType.PLAYLIST,
                      nullArtworkWidget: const Icon(Icons.queue_music_rounded, color: Colors.grey, size: 32),
                    ),
                  ),
                  title: Text(
                    playlist.playlist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  subtitle: Text(
                    '${playlist.numOfSongs} músicas',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.more_vert),
                    onPressed: () {},
                  ),
                  onTap: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Abrir playlist: ${playlist.playlist}')),
                    );
                  },
                ),
              ],
            );
          },
        );
      },
    );
  }
}