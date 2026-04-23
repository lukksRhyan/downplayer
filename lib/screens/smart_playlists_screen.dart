import 'package:flutter/material.dart';
import 'package:on_audio_query/on_audio_query.dart';
import '../controllers/player_controller.dart';

class SmartPlaylistScreen extends StatelessWidget {
  final String title;
  final List<SongModel> songs;

  const SmartPlaylistScreen({super.key, required this.title, required this.songs});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: songs.isEmpty
          ? const Center(child: Text('Nenhuma música encontrada nesta playlist.'))
          : ListView.builder(
              padding: const EdgeInsets.only(bottom: 90),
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
                  onTap: () {
                    PlayerController.instance.playQueue(songs, initialIndex: index);
                  },
                );
              },
            ),
    );
  }
}