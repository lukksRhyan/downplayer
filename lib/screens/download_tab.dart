import 'dart:io';
import 'package:flutter/material.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';
import 'package:on_audio_query/on_audio_query.dart'; 
import '../services/youtube_service.dart';
import '../controllers/player_controller.dart'; 

class DownloadTab extends StatefulWidget {
  const DownloadTab({super.key});

  @override
  State<DownloadTab> createState() => _DownloadTabState();
}

class _DownloadTabState extends State<DownloadTab> {
  final TextEditingController _urlController = TextEditingController();
  final YoutubeService _ytService = YoutubeService();
  
  bool _isLoading = false;
  List<Video> _fetchedVideos = [];
  Set<String> _selectedVideoIds = {};

  // --- VARIÁVEIS DE ESTADO DO DOWNLOAD ---
  bool _isDownloading = false;
  double _downloadProgress = 0.0;
  String _currentDownloadTitle = '';
  int _currentDownloadIndex = 0;
  int _totalDownloads = 0;

  Future<void> _fetchMedia() async {
    final url = _urlController.text.trim();
    if (url.isEmpty) return;

    setState(() {
      _isLoading = true;
      _fetchedVideos.clear();
      _selectedVideoIds.clear();
    });

    final videos = await _ytService.fetchFromUrl(url);

    setState(() {
      _fetchedVideos = videos;
      _selectedVideoIds = videos.map((v) => v.id.value).toSet();
      _isLoading = false;
    });
  }

  // --- MOTOR DE DOWNLOAD REAL ---
  Future<void> _startDownloadProcess() async {
    if (_selectedVideoIds.isEmpty || _isDownloading) return;

    setState(() {
      _isDownloading = true;
      _totalDownloads = _selectedVideoIds.length;
      _currentDownloadIndex = 0;
    });

    // Pega os vídeos na ordem em que aparecem na lista
    List<Video> videosToDownload = _fetchedVideos
        .where((v) => _selectedVideoIds.contains(v.id.value))
        .toList();

    // Define a pasta pública de músicas do Android
    Directory dir = Directory('/storage/emulated/0/Music');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }

    for (int i = 0; i < videosToDownload.length; i++) {
      Video video = videosToDownload[i];
      
      setState(() {
        _currentDownloadIndex = i + 1;
        _currentDownloadTitle = video.title;
        _downloadProgress = 0.0;
      });

      try {
        // Pede os dados de streaming ao YouTube
        var manifest = await _ytService.yt.videos.streamsClient.getManifest(video.id);
        var audioStreamInfo = manifest.audioOnly.withHighestBitrate();
        var stream = _ytService.yt.videos.streamsClient.get(audioStreamInfo);

        // Limpa o nome do arquivo para não ter caracteres inválidos no Windows/Android
        String cleanTitle = video.title.replaceAll(RegExp(r'[\\/:*?"<>|]'), '');
        File file = File('${dir.path}/$cleanTitle.m4a');
        var fileStream = file.openWrite();

        int totalBytes = audioStreamInfo.size.totalBytes;
        int downloadedBytes = 0;

        // Escuta os bytes chegando e atualiza a barra de progresso
        await for (var data in stream) {
          downloadedBytes += data.length;
          fileStream.add(data);
          
          setState(() {
            _downloadProgress = downloadedBytes / totalBytes;
          });
        }
        await fileStream.close();
        
      } catch (e) {
        debugPrint('Erro ao baixar ${video.title}: $e');
      }
    }

    // Finaliza o estado de download
    setState(() {
      _isDownloading = false;
      _downloadProgress = 0.0;
      _currentDownloadTitle = '';
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Todos os downloads foram concluídos!')),
      );
    }
  }

  void _downloadOnly() {
    _startDownloadProcess();
  }

  void _downloadAndListen() async {
    if (_selectedVideoIds.isEmpty) return;
    
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Preparando streaming e iniciando downloads...')),
    );

    List<Video> selectedVideos = _fetchedVideos.where((v) => _selectedVideoIds.contains(v.id.value)).toList();
    String? firstAudioUrl = await _ytService.getAudioStreamUrl(selectedVideos.first.id);
    
    if (firstAudioUrl != null) {
      // Cria a faixa virtual para o player tocar via internet imediatamente
      SongModel streamSong = SongModel({
        '_id': 9999,
        'title': selectedVideos.first.title,
        'artist': selectedVideos.first.author,
        '_data': firstAudioUrl, 
        'duration': selectedVideos.first.duration?.inMilliseconds ?? 0,
      });

      PlayerController.instance.playSong(streamSong);

      // Enquanto a música toca, o download em segundo plano das selecionadas inicia
      _startDownloadProcess();
    }
  }

  @override
  void dispose() {
    _urlController.dispose();
    _ytService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          // Campo de Busca
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _urlController,
                    decoration: InputDecoration(
                      hintText: 'Cole o link do YouTube aqui...',
                      prefixIcon: const Icon(Icons.link),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      filled: true,
                      fillColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FloatingActionButton(
                  onPressed: _isLoading ? null : _fetchMedia,
                  elevation: 0,
                  child: _isLoading 
                      ? const CircularProgressIndicator() 
                      : const Icon(Icons.search),
                ),
              ],
            ),
          ),

          // Lista de Músicas
          Expanded(
            child: _fetchedVideos.isEmpty && !_isLoading
                ? const Center(child: Text('Nenhuma mídia carregada.', style: TextStyle(color: Colors.grey)))
                : ListView.builder(
                    padding: const EdgeInsets.only(bottom: 16),
                    itemCount: _fetchedVideos.length,
                    itemBuilder: (context, index) {
                      final video = _fetchedVideos[index];
                      final isSelected = _selectedVideoIds.contains(video.id.value);

                      return CheckboxListTile(
                        value: isSelected,
                        // Desativa a checkbox se estiver baixando
                        onChanged: _isDownloading ? null : (bool? value) {
                          setState(() {
                            if (value == true) {
                              _selectedVideoIds.add(video.id.value);
                            } else {
                              _selectedVideoIds.remove(video.id.value);
                            }
                          });
                        },
                        secondary: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.network(
                            video.thumbnails.lowResUrl,
                            width: 60,
                            height: 60,
                            fit: BoxFit.cover,
                          ),
                        ),
                        title: Text(
                          video.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text(
                          '${video.author} • ${video.duration?.inMinutes}:${(video.duration?.inSeconds ?? 0 % 60).toString().padLeft(2, '0')}',
                          style: const TextStyle(fontSize: 12),
                        ),
                      );
                    },
                  ),
          ),
          
          // --- CARD DE PROGRESSO DO DOWNLOAD ---
          if (_isDownloading)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
              padding: const EdgeInsets.all(16.0),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.secondaryContainer,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.2),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Baixando $_currentDownloadIndex de $_totalDownloads',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSecondaryContainer,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        '${(_downloadProgress * 100).toStringAsFixed(0)}%',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.primary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _currentDownloadTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: Theme.of(context).colorScheme.onSecondaryContainer),
                  ),
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: _downloadProgress,
                      minHeight: 8,
                      backgroundColor: Colors.black12,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ],
              ),
            ),

          // Espaço inferior para não conflitar com a barra do player
          const SizedBox(height: 80),
        ],
      ),
      
      // Painel de Botões (Oculto durante o download)
      bottomSheet: _fetchedVideos.isNotEmpty && !_isDownloading ? Container(
        padding: const EdgeInsets.only(left: 16, right: 16, top: 16, bottom: 80),
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          boxShadow: [
            BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 10, offset: const Offset(0, -5))
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _selectedVideoIds.isEmpty ? null : _downloadOnly,
                icon: const Icon(Icons.download),
                label: const Text('Só Baixar'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: ElevatedButton.icon(
                onPressed: _selectedVideoIds.isEmpty ? null : _downloadAndListen,
                icon: const Icon(Icons.play_circle_filled),
                label: const Text('Baixar e Escutar'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
          ],
        ),
      ) : null,
    );
  }
}