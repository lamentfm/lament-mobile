import 'package:flutter_test/flutter_test.dart';
import 'package:lament_mobile/core/api_service.dart';
import 'package:lament_mobile/models/track.dart';
import 'package:lament_mobile/screens/detail_screen.dart';

void main() {
  test('playlist mengikuti urutan admin dan melewati lagu yang belum ada di HP', () {
    Track t(String id) => Track(id: id, title: id, audioUrl: '', coverUrl: '', duration: 0, artists: const []);
    final p = ApiService.parsePlaylists('[{"id":"p","title":"Mix","artists":null,"cover_url":"x.jpg","ids":["c","hilang","a"]}]').single;
    expect(p.head.title, 'Mix');
    expect(p.head.coverUrl, 'x.jpg');
    expect([for (final x in playlistTracks(p, [t('a'), t('b'), t('c')])) x.id], ['c', 'a']);
  });
}
