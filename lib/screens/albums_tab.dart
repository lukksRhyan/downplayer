import 'package:flutter/material.dart';
import 'package:on_audio_query/on_audio_query.dart';

class AlbumsTab extends StatelessWidget {
  const AlbumsTab({super.key});

  @override
  Widget build(BuildContext context) {
    // Instanciamos o query para buscar apenas álbuns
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
          // Padding inferior generoso para que a grelha não fique escondida atrás do Mini Player
          padding: const EdgeInsets.only(left: 12, right: 12, top: 12, bottom: 90),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2, // 2 colunas
            crossAxisSpacing: 12, // Espaço horizontal entre os cartões
            mainAxisSpacing: 12, // Espaço vertical entre os cartões
            childAspectRatio: 0.75, // Proporção (altura maior que a largura para caber o texto)
          ),
          itemCount: albums.length,
          itemBuilder: (context, index) {
            AlbumModel album = albums[index];

            return GestureDetector(
              onTap: () {
                // No futuro: Ao clicar, abre uma nova tela listando as músicas DENTRO deste álbum
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Abrir álbum: ${album.album}')),
                );
              },
              child: Card(
                elevation: 4,
                shadowColor: Colors.black38,
                clipBehavior: Clip.antiAlias, // Corta as bordas da imagem para ficarem arredondadas
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Capa do Álbum
                    Expanded(
                      child: SizedBox(
                        width: double.infinity,
                        child: QueryArtworkWidget(
                          id: album.id,
                          type: ArtworkType.ALBUM, // Especificamos que queremos a capa do ÁLBUM
                          artworkFit: BoxFit.cover, // Preenche todo o espaço disponível
                          nullArtworkWidget: Container(
                            color: Theme.of(context).colorScheme.surfaceContainerHighest,
                            child: const Icon(Icons.album, size: 60, color: Colors.grey),
                          ),
                        ),
                      ),
                    ),
                    
                    // Metadados (Nome do Álbum e Artista)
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