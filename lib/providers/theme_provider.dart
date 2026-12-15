import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/now_playing.dart';

/// Isi halaman Pengaturan (kondisi.html), disimpan di shared_preferences.
class ThemeProvider with ChangeNotifier {
  ThemeProvider() {
    SharedPreferences.getInstance().then((p) {
      _p = p;
      _themeMode = ThemeMode.values[p.getInt('theme') ?? ThemeMode.system.index]; // keputusan user: ikut HP
      vinyl = p.getBool('vinyl') ?? false;
      lyricSize = p.getInt('lyricSize') ?? 1;
      autoplay = p.getBool('autoplay') ?? true;
      saveData = p.getBool('saveData') ?? false;
      nowPlaying.autoplay = autoplay;
      setSaveData(saveData);
      notifyListeners();
    });
  }

  SharedPreferences? _p;
  ThemeMode _themeMode = ThemeMode.system;
  bool vinyl = false; // Gaya player: false = Cover persegi, true = Piringan
  int lyricSize = 1; // 0 Kecil, 1 Sedang, 2 Besar
  bool autoplay = true;
  bool saveData = false;

  ThemeMode get themeMode => _themeMode;

  void setThemeMode(ThemeMode mode) {
    _themeMode = mode;
    _p?.setInt('theme', mode.index);
    notifyListeners();
  }

  void toggleVinyl() {
    vinyl = !vinyl;
    _p?.setBool('vinyl', vinyl);
    notifyListeners();
  }

  void cycleLyricSize() {
    lyricSize = (lyricSize + 1) % 3;
    _p?.setInt('lyricSize', lyricSize);
    notifyListeners();
  }

  void toggleAutoplay() {
    autoplay = !autoplay;
    _p?.setBool('autoplay', autoplay);
    nowPlaying.autoplay = autoplay;
    notifyListeners();
  }

  void toggleSaveData() {
    saveData = !saveData;
    _p?.setBool('saveData', saveData);
    setSaveData(saveData);
    notifyListeners();
  }
}
