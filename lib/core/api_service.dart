import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_dotenv/flutter_dotenv.dart';
import '../models/track.dart';

import 'dart:io' show Platform;

class ApiService {
  static final ApiService _instance = ApiService._internal();
  factory ApiService() => _instance;
  ApiService._internal();

  String get _baseUrl {
    String url = dotenv.env['LAMENT_API_URL'] ?? '';
    if (url.endsWith('/')) {
      url = url.substring(0, url.length - 1); // Remove trailing slash
    }
    return url;
  }

  String get _cdnUrl {
    String url = dotenv.env['LAMENT_CDN_URL'] ?? 'https://cdn.lament.rynds.my.id';
    if (url.endsWith('/')) {
      url = url.substring(0, url.length - 1);
    }
    return url;
  }

  Map<String, String> get _headers {
    final apiKey = dotenv.env['LAMENT_API_KEY'] ?? '';
    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $apiKey',
      'x-api-key': apiKey,
    };
  }

  String _extractRealUrl(String? url) {
    if (url == null || url.isEmpty) return '';
    if (url.contains('/images/i/')) {
      try {
        final parts = url.split('/images/i/');
        if (parts.length > 1) {
          final base64Str = parts[1];
          // Fix padding if needed
          String normalized = base64Str.replaceAll('-', '+').replaceAll('_', '/');
          while (normalized.length % 4 != 0) {
            normalized += '=';
          }
          final decoded = utf8.decode(base64.decode(normalized));
          return decoded;
        }
      } catch (e) {
        print('Error decoding image url: $e');
      }
    }
    return url;
  }

  Future<List<Track>> getTracks() async {
    try {
      final url = '$_baseUrl/tracks?limit=20';
      final response = await http
          .get(Uri.parse(url), headers: _headers)
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        List jsonResponse = json.decode(response.body);
        return jsonResponse.map((data) {
          Map<String, dynamic> trackData = Map<String, dynamic>.from(data);
          trackData['cover_url'] = _extractRealUrl(trackData['cover_url']?.toString());
          trackData['cover_thumb'] = _extractRealUrl(trackData['cover_thumb']?.toString());
          
          if (trackData['images'] != null) {
            List<dynamic> images = trackData['images'];
            for (var i = 0; i < images.length; i++) {
              images[i]['url'] = _extractRealUrl(images[i]['url']?.toString());
            }
          }
          
          return Track.fromJson(trackData);
        }).toList();
      }
    } catch (e) {
      print('Error fetching tracks: $e');
    }

    // Fallback mock data if API is offline
    return [
      Track(
        id: '1',
        title: 'Until I Found You',
        audioUrl: '',
        coverUrl: '',
        duration: 180,
        albumTitle: 'Album',
        artists: [Artist(id: '1', name: 'Stephen Sanchez')],
      ),
      Track(
        id: '2',
        title: 'Day light',
        audioUrl: '',
        coverUrl: '',
        duration: 200,
        artists: [Artist(id: '2', name: 'Kernin Joki')],
      ),
      Track(
        id: '3',
        title: 'Horizon',
        audioUrl: '',
        coverUrl: '',
        duration: 210,
        artists: [Artist(id: '3', name: 'Kristin')],
      ),
      Track(
        id: '4',
        title: 'Crimson',
        audioUrl: '',
        coverUrl: '',
        duration: 195,
        artists: [Artist(id: '4', name: 'Henry, Arthur')],
      ),
    ];
  }

  Future<List<String>> getWelcomeImages() async {
    final ids = [
      '81db5662', // Adele
      '20b6fae8', // Taylor Swift
    ];
    
    return ids.map((shortId) => '$_cdnUrl/images/artist/artist_${shortId}_large.webp').toList();
  }
  
  Future<String?> getArtistImageUrl(String id) async {
    try {
      final url = '$_baseUrl/artists/${Uri.encodeComponent(id)}';
      final response = await http
          .get(Uri.parse(url), headers: _headers)
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final Map<String, dynamic> artist = json.decode(response.body);
        if (artist['images'] != null && artist['images'].isNotEmpty) {
          String imageUrl = artist['images'][0]['url']?.toString() ?? '';
          return _extractRealUrl(imageUrl);
        }
        return null;
      }
    } catch (e) {
      print('Error fetching artist image: $e');
    }
    return null;
  }
}
