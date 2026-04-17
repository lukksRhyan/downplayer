import 'package:youtube_explode_dart/youtube_explode_dart.dart';

class YoutubeService {
  final YoutubeExplode yt = YoutubeExplode();

  // Analisa o link e retorna uma lista de vídeos (mesmo se for apenas um vídeo)
  Future<List<Video>> fetchFromUrl(String url) async {
    List<Video> videos = [];
    try {
      // Verifica se é uma playlist
      if (PlaylistId.parsePlaylistId(url) != null) {
        var playlist = await yt.playlists.get(url);
        // Pega todos os vídeos da playlist
        await for (var video in yt.playlists.getVideos(playlist.id)) {
          videos.add(video);
        }
      } 
      // Se for apenas um vídeo
      else if (VideoId.parseVideoId(url) != null) {
        var video = await yt.videos.get(url);
        videos.add(video);
      }
    } catch (e) {
      print("Erro ao buscar link: $e");
    }
    return videos;
  }

  // Obtém o link direto (streaming) de áudio na melhor qualidade
  Future<String?> getAudioStreamUrl(VideoId videoId) async {
    try {
      var manifest = await yt.videos.streamsClient.getManifest(videoId);
      var audioStream = manifest.audioOnly.withHighestBitrate();
      return audioStream.url.toString();
    } catch (e) {
      return null;
    }
  }

  void dispose() {
    yt.close();
  }
}