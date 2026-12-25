import 'package:flutter_dotenv/flutter_dotenv.dart';

class Track {
  final String id;
  final String title;
  final String audioUrl;
  final String coverUrl;
  final String? coverThumb;
  final int duration;
  final String? albumTitle;
  final List<Artist> artists;
  /// Loudness lagu dalam LUFS (null = belum diukur); dipakai untuk menyamakan volume antarlagu.
  final double? loudness;

  Track({
    required this.id,
    required this.title,
    required this.audioUrl,
    required this.coverUrl,
    this.coverThumb,
    required this.duration,
    this.albumTitle,
    required this.artists,
    this.loudness,
  });

  String _getVariant(String url, String variant) {
    final cdnHost = Uri.tryParse(dotenv.env['LAMENT_CDN_URL'] ?? '')?.host ?? 'cdn.lament.rynds.my.id';
    if (url.isEmpty || !url.contains(cdnHost)) return url;
    
    // Check if it already has a variant to avoid double appending
    if (url.endsWith('_large.webp') || url.endsWith('_medium.webp') || url.endsWith('_small.webp')) {
      return url.replaceAll(RegExp(r'_(large|medium|small)\.webp$'), '_$variant.webp');
    }
    
    return url.replaceAll(RegExp(r'\.(jpg|jpeg|png|webp|gif)$', caseSensitive: false), '_$variant.webp');
  }

  String get smallImage => _getVariant(coverUrl, 'small');
  String get mediumImage => _getVariant(coverUrl, 'medium');
  String get largeImage => _getVariant(coverUrl, 'large');

  factory Track.fromJson(Map<String, dynamic> json) {
    var artistList = json['artists'] as List? ?? [];
    List<Artist> artists = artistList.map((i) => Artist.fromJson(i)).toList();

    return Track(
      id: json['id'] ?? '',
      title: json['title'] ?? 'Unknown Title',
      audioUrl: json['audio_url'] ?? '',
      coverUrl: json['cover_url'] ?? '',
      coverThumb: json['cover_thumb'],
      duration: json['duration'] ?? 0,
      albumTitle: json['album'] != null ? json['album']['title'] : null,
      artists: artists,
      loudness: (json['loudness'] as num?)?.toDouble(),
    );
  }
}

/// Playlist buatan admin. [head]: judul + sampul sebagai Track, supaya Cover dan warna halaman bisa dipakai ulang.
typedef Playlist = ({Track head, List<String> ids});

class Artist {
  final String id;
  final String name;

  Artist({required this.id, required this.name});

  factory Artist.fromJson(Map<String, dynamic> json) {
    return Artist(
      id: json['id'] ?? '',
      name: json['name'] ?? 'Unknown Artist',
    );
  }
}
