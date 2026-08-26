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
    String url = dotenv.env['LAMENT_API_URL'] ?? 'http://10.0.2.2:3000';
    if (url.endsWith('/')) {
      url = url.substring(0, url.length - 1); // Remove trailing slash
    }
    // Android emulator cannot access localhost directly
    if (Platform.isAndroid && url.contains('localhost')) {
      url = url.replaceAll('localhost', '10.0.2.2');
    }
    return url;
  }

  Map<String, String> get _headers {
    final apiKey = dotenv.env['LAMENT_API_KEY'] ?? dotenv.env['PUBLIC_API_KEY'] ?? '';
    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $apiKey',
      'x-api-key': apiKey, // Sending both just in case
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
    if (Platform.isAndroid && url.contains('localhost')) {
      return url.replaceAll('localhost', '10.0.2.2');
    }
    return url;
  }

  Future<List<Track>> getTracks() async {
    final candidateHosts = [
      '192.168.110.53',
      '192.168.56.1',
      '10.0.2.2',
      '10.0.3.2',
      'localhost',
    ];

    for (final host in candidateHosts) {
      try {
        final url = 'http://$host:3000/tracks?limit=20';
        final response = await http
            .get(Uri.parse(url), headers: _headers)
            .timeout(const Duration(milliseconds: 1200));

        if (response.statusCode == 200) {
          List jsonResponse = json.decode(response.body);
          return jsonResponse.map((data) {
            Map<String, dynamic> trackData = Map<String, dynamic>.from(data);
            trackData['cover_url'] = _extractRealUrl(trackData['cover_url']?.toString());
            trackData['cover_thumb'] = _extractRealUrl(trackData['cover_thumb']?.toString());
            return Track.fromJson(trackData);
          }).toList();
        }
      } catch (e) {
        // Try next candidate host
      }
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

  Future<String?> getArtistImageUrl(String name) async {
    final candidateHosts = [
      '192.168.110.53',
      '192.168.56.1',
      '10.0.2.2',
      '10.0.3.2',
      'localhost',
    ];

    for (final host in candidateHosts) {
      try {
        final url = 'http://$host:3000/search?q=${Uri.encodeComponent(name)}';
        final response = await http
            .get(Uri.parse(url), headers: _headers)
            .timeout(const Duration(milliseconds: 1500));

        if (response.statusCode == 200) {
          final jsonResponse = json.decode(response.body);
          if (jsonResponse['artists'] != null && jsonResponse['artists'].isNotEmpty) {
            String imageUrl = jsonResponse['artists'][0]['image_url']?.toString() ?? '';
            return _extractRealUrl(imageUrl);
          }
          if (jsonResponse['tracks'] != null && jsonResponse['tracks'].isNotEmpty) {
            String coverUrl = jsonResponse['tracks'][0]['cover_url']?.toString() ?? '';
            return _extractRealUrl(coverUrl);
          }
          return null; // found endpoint but no image
        }
      } catch (e) {
        // Try next candidate host
      }
    }
    return null;
  }

  Future<List<String>> getWelcomeImages() async {
    // final artists = ['taylor swift', 'ariana grande', 'adele'];
    final artists = ['niki', 'taylor swift', 'ariana grande'];
    List<String> urls = [];
    for (String artist in artists) {
      String? url = await getArtistImageUrl(artist);
      if (url != null && url.isNotEmpty) {
        urls.add(url);
      }
    }
    return urls;
  }
}
