import 'package:flutter/material.dart';
import 'package:on_audio_query/on_audio_query.dart';
import '../controllers/player_controller.dart'; // Importe o seu controlador

class AlbumsTab extends StatelessWidget {
  const AlbumsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final OnAudioQuery audioQuery = OnAudioQuery();

    return FutureBuilder<List<AlbumModel>>(
      future: audioQuery.queryAlbums(
        sortType: null,
        orderType: OrderType.ASC_OR_SMALLER,
        uriType: UriType.EXTERNAL,
        ignoreCase: true,
      ),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Center(child: Text('Erro ao carregar álbuns: ${snapshot.error}'));
        }

        if (!snapshot.hasData || snapshot.data!.isEmpty) {
          return const Center(child: Text('Nenhum álbum encontrado no dispositivo.'));
        }

        List<AlbumModel> albums = snapshot.data!;

        return GridView.builder(
          padding: const EdgeInsets.only(left: 12, right: 12, top: 12, bottom: 90),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 0.75,
          ),
          itemCount: albums.length,
          itemBuilder: (context, index) {
            AlbumModel album = albums[index];

            return GestureDetector(
              // Transformamos o clique em uma função assíncrona
              onTap: () async {
                // 1. Feedback visual rápido para o usuário
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Tocando álbum: ${album.album}'),
                    duration: const Duration(seconds: 1),
                  ),
                );

                // 2. Busca instantaneamente todas as músicas que pertencem ao ID deste álbum
                List<SongModel> albumSongs = await audioQuery.queryAudiosFrom(
                  AudiosFromType.ALBUM_ID,
                  album.id,
                );

                // 3. Se encontrou músicas, substitui a fila atual por este álbum e dá Play!
                if (albumSongs.isNotEmpty) {
                  PlayerController.instance.playQueue(albumSongs, initialIndex: 0);
                } else {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Nenhuma faixa encontrada neste álbum.')),
                    );
                  }
                }
              },
              child: Card(
                elevation: 4,
                shadowColor: Colors.black38,
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: SizedBox(
                        width: double.infinity,
                        child: QueryArtworkWidget(
                          id: album.id,
                          type: ArtworkType.ALBUM,
                          artworkFit: BoxFit.cover,
                          nullArtworkWidget: Container(
                            color: Theme.of(context).colorScheme.surfaceContainerHighest,
                            child: const Icon(Icons.album, size: 60, color: Colors.grey),
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(12.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            album.album,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            album.artist ?? 'Artista Desconhecido',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: Theme.of(context).colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
