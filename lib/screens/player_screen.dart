import 'package:flutter/material.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:just_audio/just_audio.dart';
import '../controllers/player_controller.dart';

class PlayerScreen extends StatelessWidget {
  const PlayerScreen({super.key});

  String _formatDuration(Duration? duration) {
    if (duration == null) return "0:00";
    String minutes = duration.inMinutes.toString().padLeft(2, '0');
    String seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
    return "$minutes:$seconds";
  }

  @override
  Widget build(BuildContext context) {
    final player = PlayerController.instance.audioPlayer;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.keyboard_arrow_down, size: 32),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(icon: const Icon(Icons.equalizer), onPressed: () {}),
          IconButton(icon: const Icon(Icons.more_vert), onPressed: () {}),
        ],
      ),
      body: ValueListenableBuilder<SongModel?>(
        valueListenable: PlayerController.instance.currentSong,
        builder: (context, song, child) {
          if (song == null) {
            return const Center(child: Text('Nenhuma música em reprodução'));
          }

          return Stack(
            children: [
              // 1. TELA PRINCIPAL (Reorganizada com Título abaixo dos controles)
              _buildMainContent(context, player, song),

              // 2. FILA DESLIZANTE (Agora com a alça respondendo perfeitamente aos toques)
              _buildQueueSheet(context, player),
            ],
          );
        }
      ),
    );
  }

  // --- COMPONENTE: PLAYER PRINCIPAL REORGANIZADO ---
  Widget _buildMainContent(BuildContext context, AudioPlayer player, SongModel song) {
    return Padding(
      padding: const EdgeInsets.only(left: 24.0, right: 24.0, bottom: 80.0),
      child: Column(
        children: [
          const Spacer(),
          
          // 1. Capa do Álbum
          Card(
            elevation: 12,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            clipBehavior: Clip.antiAlias,
            child: AspectRatio(
              aspectRatio: 1,
              child: QueryArtworkWidget(
                id: song.id,
                type: ArtworkType.AUDIO,
                artworkWidth: double.infinity,
                artworkHeight: double.infinity,
                size: 1000, 
                nullArtworkWidget: Container(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  child: const Icon(Icons.music_note, size: 120, color: Colors.grey),
                ),
              ),
            ),
          ),
          
          const SizedBox(height: 32),
          
          // 2. Barra de Progresso
          StreamBuilder<Duration>(
            stream: player.positionStream,
            builder: (context, snapshot) {
              final position = snapshot.data ?? Duration.zero;
              final duration = player.duration ?? Duration.zero;

              double sliderValue = position.inMilliseconds.toDouble();
              double sliderMax = duration.inMilliseconds.toDouble();
              if (sliderValue > sliderMax) sliderValue = sliderMax;

              return Column(
                children: [
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 4,
                      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                    ),
                    child: Slider(
                      min: 0.0,
                      max: sliderMax > 0 ? sliderMax : 1.0,
                      value: sliderMax > 0 ? sliderValue : 0.0,
                      onChanged: (value) {
                        player.seek(Duration(milliseconds: value.round()));
                      },
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16.0),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(_formatDuration(position), style: const TextStyle(fontSize: 12)),
                        Text(_formatDuration(duration), style: const TextStyle(fontSize: 12)),
                      ],
                    ),
                  ),
                ],
              );
            }
          ),
          
          const SizedBox(height: 16),
          
          // 3. Botões de Controlo
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              IconButton(
                icon: const Icon(Icons.shuffle),
                onPressed: PlayerController.instance.toggleShuffle,
              ),
              IconButton(
                icon: const Icon(Icons.skip_previous, size: 40),
                onPressed: PlayerController.instance.skipToPrevious,
              ),
              StreamBuilder<PlayerState>(
                stream: player.playerStateStream,
                builder: (context, snapshot) {
                  final playerState = snapshot.data;
                  final processingState = playerState?.processingState;
                  final playing = playerState?.playing;

                  if (processingState == ProcessingState.loading ||
                      processingState == ProcessingState.buffering) {
                    return const Padding(
                      padding: EdgeInsets.all(16.0),
                      child: CircularProgressIndicator(),
                    );
                  } else if (playing != true) {
                    return FloatingActionButton(
                      elevation: 0,
                      onPressed: player.play,
                      child: const Icon(Icons.play_arrow, size: 32),
                    );
                  } else {
                    return FloatingActionButton(
                      elevation: 0,
                      onPressed: player.pause,
                      child: const Icon(Icons.pause, size: 32),
                    );
                  }
                },
              ),
              IconButton(
                icon: const Icon(Icons.skip_next, size: 40),
                onPressed: PlayerController.instance.skipToNext,
              ),
              IconButton(
                icon: const Icon(Icons.repeat),
                onPressed: PlayerController.instance.toggleRepeat,
              ),
            ],
          ),
          
          const SizedBox(height: 32),

          // 4. Nome da Música, Artista e Botão de Favorito
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Este SizedBox vazio serve para manter o texto centralizado, equilibrando o botão da direita
              const SizedBox(width: 48), 
              Expanded(
                child: Column(
                  children: [
                    Text(
                      song.title,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      song.artist ?? 'Artista Desconhecido',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
             ValueListenableBuilder<List<String>>(
                valueListenable: PlayerController.instance.favoritesNotifier,
                builder: (context, favorites, child) {
                  final isFav = favorites.contains(song.id.toString());
                  return IconButton(
                    icon: Icon(
                      isFav ? Icons.favorite : Icons.favorite_border,
                      color: isFav ? Colors.redAccent : null,
                    ),
                    onPressed: () {
                      PlayerController.instance.toggleFavorite(song.id.toString());
                    },
                  );
                },
              ),
            ],
          ),
          
          const Spacer(),
        ],
      ),
    );
  }

  // --- COMPONENTE: FILA DESLIZANTE CORRIGIDA (CustomScrollView) ---
  Widget _buildQueueSheet(BuildContext context, AudioPlayer player) {
    return DraggableScrollableSheet(
      initialChildSize: 0.11, // Altura exata para mostrar apenas a alça e "A SEGUIR"
      minChildSize: 0.11,
      maxChildSize: 0.85,
      snap: true,
      snapSizes: const [0.11, 0.85],
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.3),
                blurRadius: 15,
                offset: const Offset(0, -4),
              ),
            ],
          ),
          child: StreamBuilder<int?>(
            stream: player.currentIndexStream,
            builder: (context, snapshot) {
              final currentIndex = snapshot.data ?? 0;
              final queue = PlayerController.instance.currentQueue;

              // O Segredo: O CustomScrollView engloba TUDO (incluindo a alça),
              // fazendo com que o scrollController ative o deslize de qualquer parte da aba!
              return CustomScrollView(
                controller: scrollController,
                slivers: [
                  // Cabeçalho / Alça
                  SliverToBoxAdapter(
                    child: Column(
                      children: [
                        const SizedBox(height: 16),
                        Container(
                          width: 48,
                          height: 5,
                          decoration: BoxDecoration(
                            color: Colors.grey.withOpacity(0.5),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'A SEGUIR',
                          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.5,
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                    ),
                  ),
                  
                  // Lista de Músicas
                  if (queue.isEmpty)
                    const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.all(32.0),
                        child: Center(child: Text('Fila de reprodução vazia.')),
                      ),
                    )
                  else
                    SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          final qSong = queue[index];
                          final isPlaying = index == currentIndex;

                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
                            leading: QueryArtworkWidget(
                              id: qSong.id,
                              type: ArtworkType.AUDIO,
                              nullArtworkWidget: Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  color: Theme.of(context).colorScheme.surface,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Icon(Icons.music_note, color: Colors.grey),
                              ),
                            ),
                            title: Text(
                              qSong.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontWeight: isPlaying ? FontWeight.bold : FontWeight.normal,
                                color: isPlaying ? Theme.of(context).colorScheme.primary : null,
                              ),
                            ),
                            subtitle: Text(
                              qSong.artist ?? 'Artista Desconhecido',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: isPlaying 
                              ? Icon(Icons.equalizer, color: Theme.of(context).colorScheme.primary)
                              : const Icon(Icons.drag_handle, color: Colors.grey),
                            onTap: () {
                              player.seek(Duration.zero, index: index);
                            },
                          );
                        },
                        childCount: queue.length,
                      ),
                    ),
                ],
              );
            }
          ),
        );
      },
    );
  }
}