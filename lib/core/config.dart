/// Alamat backend, dibaca saat build (tanpa file .env di APK). Mobile langsung ke lament-api.
///
/// Isi kunci di config.json (salin dari config.example.json, file ini tidak ikut git), lalu build:
///   flutter build apk --dart-define-from-file=config.json
library;

const apiUrl = String.fromEnvironment('LAMENT_API_URL', defaultValue: 'https://api.lament.rynds.my.id');
const cdnUrl = String.fromEnvironment('LAMENT_CDN_URL', defaultValue: 'https://cdn.lament.rynds.my.id');

/// Web Lament: tujuan link Bagikan dan Referer audio CDN.
const webUrl = 'https://lament.rynds.my.id';

/// Dikirim sebagai x-api-key (endpoint GET lament-api) dan Bearer (stream, nanti).
/// Apa pun yang ikut build bisa dibongkar dari APK: pakai kunci dari tabel api_keys yang bisa dicabut,
/// jangan MASTER_KEY (MASTER_KEY = akses admin penuh).
const apiKey = String.fromEnvironment('LAMENT_API_KEY');
