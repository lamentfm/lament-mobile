import '../models/track.dart';

/// Data contoh, diambil dari isi mockup referensi. Dipakai saat API tidak terjangkau.
/// Awalan id "kN-" memilih warna sampul kN dari style.css.
Track _t(String id, String title, String artist, int sec, String album) => Track(
      id: id,
      title: title,
      audioUrl: '',
      coverUrl: '',
      duration: sec,
      albumTitle: album,
      artists: [for (final a in artist.split(', ')) Artist(id: a, name: a)],
    );

final demoTracks = [
  _t('k1-langit', 'Langit Abu-Abu', 'Tulus', 203, 'Monokrom'),
  _t('k2-aku', 'Aku Yang Salah', 'Nuca, Mahalini', 250, 'Aku Yang Salah'),
  _t('k3-berakhir', 'Berakhir di Aku', 'Idgitaf', 237, 'Mengudara'),
  _t('k5-kiss', 'Kiss It Better', 'Rihanna', 253, 'Anti'),
  _t('k6-teh', 'Teh Hijau', 'Tulus', 213, 'Manusia'),
  _t('k8-meu', 'Me & U', 'Tems', 192, 'Born in the Wild'),
  _t('k7-needy', 'needy', 'Ariana Grande', 172, 'thank u, next'),
  _t('k5-maafkan', 'Maafkan Aku', 'Tiara Andini', 226, 'Edelweiss'),
  _t('k3-close', 'Close To Me', 'Swae Lee', 179, 'Close To Me'),
  _t('k2-huwa', 'Huwa Alquran', 'Ahmed Bukhatir', 260, 'Huwa Alquran'),
  _t('k6-pamit', 'Pamit', 'Tulus', 249, 'Monokrom'),
  _t('k1-ruang', 'Ruang Sendiri', 'Tulus', 236, 'Monokrom'),
  _t('k3-tukar', 'Tukar Jiwa', 'Tulus', 221, 'Monokrom'),
  _t('k5-mahakarya', 'Mahakarya', 'Tulus', 245, 'Monokrom'),
  _t('k2-hati', 'Hati-Hati di Jalan', 'Tulus', 242, 'Manusia'),
  _t('k3-interaksi', 'Interaksi', 'Tulus', 195, 'Manusia'),
  _t('k5-lose', 'Lose Control', 'Teddy Swims', 210, 'I\'ve Tried Everything But Therapy'),
  _t('k8-jeje', 'Love Me JeJe', 'Tems', 189, 'Born in the Wild'),
];

/// Lirik contoh (teks mockup lirik.html). Lagu lain: "Lirik belum tersedia".
const demoLyrics = {
  'k1-langit': [
    'Baris yang baru saja lewat',
    'Baris yang sedang dinyanyikan',
    'Baris berikutnya sudah terbaca',
    'Baris yang sangat panjang otomatis mengecil supaya tidak memenuhi setengah layar',
    'Baris setelahnya masih redup',
    'Baris terakhir di layar',
  ],
};

/// Nomor lagu dalam album (data contoh). ponytail: ganti dengan nomor dari API saat tersedia.
const demoTrackNo = {
  'k6-pamit': 1,
  'k1-langit': 2,
  'k1-ruang': 3,
  'k3-tukar': 4,
  'k5-mahakarya': 5,
  'k6-teh': 1,
  'k2-hati': 2,
  'k3-interaksi': 3,
  'k8-meu': 1,
  'k8-jeje': 2,
};
