import 'dart:io';
import 'dart:async'; // <-- Necessário para o StreamSubscription
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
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
  
  static const platform = MethodChannel('com.example.downplayer/downloader');
  // NOVO: Canal de receção da percentagem
  static const progressChannel = EventChannel('com.example.downplayer/progress'); 
  StreamSubscription? _progressSubscription;
  
  bool _isLoading = false;
  List<Video> _fetchedVideos = [];
  Set<String> _selectedVideoIds = {};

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

  Future<void> _processDownloads({required bool playAfter}) async {
    if (_selectedVideoIds.isEmpty || _isDownloading) return;

    setState(() {
      _isDownloading = true;
      _totalDownloads = _selectedVideoIds.length;
      _currentDownloadIndex = 0;
    });

    List<Video> videosToDownload = _fetchedVideos
        .where((v) => _selectedVideoIds.contains(v.id.value))
        .toList();

    List<SongModel> downloadedSongs = [];

    for (int i = 0; i < videosToDownload.length; i++) {
      Video video = videosToDownload[i];
      
      setState(() {
        _currentDownloadIndex = i + 1;
        _currentDownloadTitle = video.title;
        _downloadProgress = 0.0; // Zera o progresso da nova música
      });

      // Começa a escutar o progresso do Kotlin
      _progressSubscription = progressChannel.receiveBroadcastStream().listen((progress) {
        if (mounted) {
          setState(() {
            _downloadProgress = (progress as num).toDouble();
          });
        }
      });

      try {
        String cleanTitle = video.title.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');

        final String musicDirPath = await platform.invokeMethod('startDownload', {
          'url': video.url,
          'title': cleanTitle,
        });

        final prefs = await SharedPreferences.getInstance();
        String publicPath = prefs.getString('download_path') ?? '/storage/emulated/0/Music';
        
        File hiddenFile = File('$musicDirPath/$cleanTitle.mp3');
        String finalPath = '$publicPath/$cleanTitle.mp3';
        File publicFile = File(finalPath);

        if (await hiddenFile.exists()) {
          await hiddenFile.copy(publicFile.path); 
          await hiddenFile.delete(); 
        }

        final OnAudioQuery audioQuery = OnAudioQuery();
        await audioQuery.scanMedia(publicFile.path);

        if (playAfter) {
          SongModel newSong = SongModel({
            '_id': video.id.hashCode,
            'title': video.title,
            'artist': video.author,
            '_data': finalPath, 
            'duration': video.duration?.inMilliseconds ?? 0,
          });
          downloadedSongs.add(newSong);
        }
      } catch (e) {
        debugPrint('Erro ao baixar ${video.title}: $e');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Falha ao baixar: ${video.title}')),
          );
        }
      } finally {
        // Cancela a escuta desta música quando terminar (ou falhar)
        await _progressSubscription?.cancel();
      }
    }

    setState(() {
      _isDownloading = false;
      _currentDownloadTitle = '';
      _selectedVideoIds.clear(); 
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Todos os downloads foram concluídos!')),
      );
    }
    
    PlayerController.instance.loadSongs();
    
    if (playAfter && downloadedSongs.isNotEmpty) {
      PlayerController.instance.playQueue(downloadedSongs, initialIndex: 0);
    }
  }

  @override
  void dispose() {
    _urlController.dispose();
    _ytService.dispose();
    _progressSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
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
                        'A transferir $_currentDownloadIndex de $_totalDownloads',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSecondaryContainer,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      // Muda o texto dinamicamente dependendo da fase do download
                      Text(
                        (_downloadProgress > 0 && _downloadProgress < 100) 
                            ? '${_downloadProgress.toStringAsFixed(1)}%'
                            : 'Processando Capa...',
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
                      minHeight: 8,
                      backgroundColor: Colors.black12,
                      color: Theme.of(context).colorScheme.primary,
                      // A LÓGICA MÁGICA: Se estiver entre 0.1 e 99.9%, mostra a barra a encher. 
                      // Se for 100%, volta a ser null e ativa a animação deslizante do Flutter!
                      value: (_downloadProgress > 0.0 && _downloadProgress < 100.0) 
                          ? (_downloadProgress / 100) 
                          : null,
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 80),
        ],
      ),
      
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
                onPressed: _selectedVideoIds.isEmpty 
                    ? null 
                    : () => _processDownloads(playAfter: false),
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
                onPressed: _selectedVideoIds.isEmpty 
                    ? null 
                    : () => _processDownloads(playAfter: true),
                icon: const Icon(Icons.play_circle_filled),
                label: const Text('Baixar e Tocar'),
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