import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/api_service.dart';
import '../../core/now_playing.dart';
import '../../core/panel.dart';
import '../../core/theme.dart';
import '../../core/updater.dart';
import '../../widgets/cover.dart';
import '../../models/track.dart';
import '../../widgets/mini_player.dart';
import '../../widgets/ui.dart';
import '../cari_tab.dart';
import '../home/home_tab.dart';
import '../library_tab.dart';
import '../player_screen.dart';

/// Kerangka: isi tab (+ halaman album/artis di navigator dalam), mini player menempel (player.html),
/// navbar pil B (home.html .pillnav), dan Now Playing sebagai kartu yang ditarik dari mini player.
class MainWrapper extends StatefulWidget {
  const MainWrapper({super.key});

  @override
  State<MainWrapper> createState() => _MainWrapperState();
}

class _MainWrapperState extends State<MainWrapper> with SingleTickerProviderStateMixin {
  static const _tabs = [(LucideIcons.house, 'Home'), (LucideIcons.compass, 'Browse'), (LucideIcons.library, 'Library')];

  late final AnimationController _ctrl;
  int _current = 0;
  bool _loading = true;
  List<Track> _tracks = [];

  @override
  void initState() {
    super.initState();
    panel.c = _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 380));
    _fetchTracks();
    nowPlaying.loadError.addListener(_loadFailed);
    updater.start();
  }

  void _loadFailed() {
    final why = nowPlaying.loadError.value;
    if (why == null || !mounted) return;
    snack(context, 'Lagu gagal diputar · $why', action: 'Coba lagi', onAction: () {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      nowPlaying.toggle();
    });
  }

  @override
  void dispose() {
    nowPlaying.loadError.removeListener(_loadFailed);
    // Splash bisa membuat MainWrapper baru sebelum yang lama dibuang: jangan hapus milik yang baru.
    if (panel.c == _ctrl) panel.c = null;
    _ctrl.dispose();
    super.dispose();
  }

  /// Back: tutup Now Playing, lalu halaman album/artis, lalu kembali ke Home, baru keluar app.
  void _back() {
    if (panel.isOpen) return panel.close();
    if (innerNav.currentState?.canPop() ?? false) return innerNav.currentState!.pop();
    if (_current != 0) return setState(() => _current = 0);
    SystemNavigator.pop();
  }

  Future<void> _fetchTracks({bool force = false}) async {
    // Tampilkan daftar tersimpan dulu, lalu ganti dengan yang baru dari backend.
    final saved = _loading ? await ApiService().cachedTracks() : null;
    if (saved != null && saved.isNotEmpty && mounted && _loading) {
      nowPlaying.seed(saved);
      setState(() {
        _tracks = saved;
        _loading = false;
      });
    }
    ApiService().checkMaintenance();
    final tracks = await ApiService().getTracks(force: force); // gagal -> daftar tersimpan -> data contoh mockup
    if (!mounted) return;
    nowPlaying.seed(tracks);
    setState(() {
      _tracks = tracks;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(statusBarColor: Colors.transparent),
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _back();
        },
        child: Scaffold(
          body: Stack(children: [
            Column(children: [
              Expanded(
                child: Navigator(
                  key: innerNav,
                  pages: [
                    MaterialPage(
                      key: const ValueKey('tabs'),
                      child: IndexedStack(index: _current, children: [
                        _loading
                            ? const HomeSkeleton()
                            : HomeTab(tracks: _tracks, onRefresh: () => _fetchTracks(force: true), onSeeAll: () => _go(2)),
                        CariTab(tracks: _tracks),
                        LibraryTab(tracks: _tracks, onSearch: () => _go(1)),
                      ]),
                    ),
                  ],
                  onDidRemovePage: (_) {},
                ),
              ),
              _update(context),
              _offline(context),
              const MiniPlayer(),
              _pillNav(context),
            ]),
            _panel(context),
            _maintenance(context),
          ]),
        ),
      ),
    );
  }

  void _go(int i) {
    innerNav.currentState?.popUntil((r) => r.isFirst);
    setState(() => _current = i);
  }

  /// Now Playing naik dari posisi mini player (nilai panel 0..1), memudar masuk di awal geseran.
  Widget _panel(BuildContext context) {
    final u = context.u;
    final h = MediaQuery.sizeOf(context).height;
    // Puncak mini player: navbar (~37u + margin 14u) + mini (42u + margin 6u) dari bawah.
    final from = h - MediaQuery.paddingOf(context).bottom - 99 * u;
    panel.height = from;
    return AnimatedBuilder(
      animation: _ctrl,
      child: const TrackTheme(tint: true, child: PlayerScreen()),
      builder: (_, child) {
        final v = _ctrl.value;
        if (v == 0) return const SizedBox.shrink();
        return Positioned(
          top: (1 - v) * from,
          left: 0,
          right: 0,
          height: h,
          child: Opacity(
            opacity: (v * 3).clamp(0.0, 1.0),
            child: ClipRRect(borderRadius: BorderRadius.circular((1 - v) * 12 * u), child: child),
          ),
        );
      },
    );
  }

  /// Layar penuh saat lament-api maintenance (dicek tiap app dibuka dan tiap Coba lagi).
  Widget _maintenance(BuildContext context) => ValueListenableBuilder(
    valueListenable: ApiService().maintenance,
    builder: (_, msg, _) {
      if (msg == null) return const SizedBox.shrink();
      final u = context.u;
      final s = context.cs;
      return Positioned.fill(
        child: ColoredBox(
          color: s.surface,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 32 * u),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              ic(context, LucideIcons.wrench, color: s.secondary, size: 28),
              SizedBox(height: 14 * u),
              Text('Sedang maintenance', style: AppTheme.ttl(18 * u, color: s.onSurface)),
              SizedBox(height: 6 * u),
              Text(msg, textAlign: TextAlign.center, style: AppTheme.body(11 * u, color: s.secondary)),
              SizedBox(height: 18 * u),
              GestureDetector(
                onTap: () => _fetchTracks(force: true),
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 16 * u, vertical: 8 * u),
                  decoration: BoxDecoration(color: s.surfaceContainerHigh, borderRadius: BorderRadius.circular(99)),
                  child: Text('Coba lagi', style: AppTheme.body(11 * u, color: s.primary, weight: FontWeight.w600)),
                ),
              ),
            ]),
          ),
        ),
      );
    },
  );

  /// .pillnav: margin 0 auto 14, padding 5, jarak 4, latar s2; tab aktif berlatar tinta + label, lainnya ikon saja.
  /// kondisi.html "offline": banner kecil, bukan layar error; data tersimpan tetap tampil. Di atas mini player
  /// supaya terlihat di tab mana pun. Lagu tetap bisa diputar selama CDN terjangkau; yang butuh server
  /// (lirik yang belum tersimpan, cari lirik, lagu mirip) menunggu sampai tersambung lagi.
  Widget _offline(BuildContext context) => ValueListenableBuilder(
    valueListenable: ApiService().offlineNote,
    builder: (_, off, _) => off
        ? _note(context, LucideIcons.wifiOff, 'Server Lament tidak terjangkau', 'Coba lagi', () => _fetchTracks(force: true))
        : const SizedBox.shrink(),
  );

  /// Versi baru di GitHub Releases: tawarkan, tampilkan kemajuan unduhan, lalu pasang.
  Widget _update(BuildContext context) => ListenableBuilder(
    listenable: updater,
    builder: (_, _) {
      final (text, action) = switch (updater.step) {
        UpdateStep.none => (null, null),
        UpdateStep.available => ('Versi ${updater.version} tersedia', 'Update'),
        UpdateStep.downloading => ('Mengunduh versi ${updater.version} · ${updater.percent}%', null),
        UpdateStep.ready => ('Versi ${updater.version} siap dipasang', 'Pasang'),
        UpdateStep.installing => ('Memasang, Lament tertutup sebentar', null),
        UpdateStep.failed => ('Update gagal', 'Coba lagi'),
      };
      return text == null ? const SizedBox.shrink() : _note(context, LucideIcons.download, text, action, updater.update);
    },
  );

  Widget _note(BuildContext context, IconData icon, String text, String? action, VoidCallback onTap) {
    final u = context.u;
    final s = context.cs;
    return Container(
      margin: EdgeInsets.fromLTRB(7 * u, 0, 7 * u, 4 * u),
      padding: EdgeInsets.symmetric(horizontal: 10 * u, vertical: 6 * u),
      decoration: BoxDecoration(color: s.surfaceContainerHigh, borderRadius: BorderRadius.circular(10 * u)),
      child: Row(children: [
        ic(context, icon, color: s.secondary, size: 12),
        SizedBox(width: 7 * u),
        Expanded(
          child: Text(text,
              maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.body(9.5 * u, color: s.onSurface)),
        ),
        if (action != null)
          GestureDetector(
            onTap: onTap,
            child: Text(action, style: AppTheme.body(9.5 * u, color: s.primary, weight: FontWeight.w600)),
          ),
      ]),
    );
  }

  Widget _pillNav(BuildContext context) {
    final u = context.u;
    final s = context.cs;
    return Padding(
      padding: EdgeInsets.only(bottom: 14 * u + MediaQuery.paddingOf(context).bottom),
      child: Container(
        padding: EdgeInsets.all(5 * u),
        decoration: BoxDecoration(color: s.surfaceContainerHigh, borderRadius: BorderRadius.circular(999)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < _tabs.length; i++) ...[
            if (i > 0) SizedBox(width: 4 * u),
            GestureDetector(
              onTap: () => _go(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: const Cubic(.2, .8, .2, 1),
                padding: EdgeInsets.symmetric(horizontal: 12 * u, vertical: 7 * u),
                decoration: BoxDecoration(color: i == _current ? s.onSurface : Colors.transparent, borderRadius: BorderRadius.circular(999)),
                child: AnimatedSize(
                  duration: const Duration(milliseconds: 220),
                  curve: const Cubic(.2, .8, .2, 1),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(_tabs[i].$1, size: 15 * u * AppTheme.iconScale, color: i == _current ? s.surface : s.secondary),
                    if (i == _current) ...[
                      SizedBox(width: 5 * u),
                      Text(_tabs[i].$2, style: AppTheme.body(9.5 * u, color: s.surface)),
                    ],
                  ]),
                ),
              ),
            ),
          ],
        ]),
      ),
    );
  }
}
