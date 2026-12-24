import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/theme.dart';

/// Potongan kelas style.css yang dipakai banyak layar. Semua ukuran dalam satuan mockup (u).

/// .sc svg: ikon 15.
/// Share sheet Android untuk [text] (MainActivity.kt, channel lament/share).
Future<void> shareText(String text) => const MethodChannel('lament/share').invokeMethod('text', text);

Widget ic(BuildContext c, IconData i, {Color? color, double size = 15}) =>
    Icon(i, size: size * c.u * AppTheme.iconScale, color: color ?? c.cs.onSurface);

/// .pad: padding 6 14.
Widget pad(BuildContext c, Widget child, {double top = 6, double bottom = 6, double right = 14}) =>
    Padding(padding: EdgeInsets.fromLTRB(14 * c.u, top * c.u, right * c.u, bottom * c.u), child: child);

/// .ttl
Widget ttl(BuildContext c, String s, {double size = 19}) =>
    Text(s, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.ttl(size * c.u, color: c.cs.onSurface));

/// .sub dengan <small> opsional di kanan.
Widget sub(BuildContext c, String s, {String? small, VoidCallback? onSmall, double size = 12}) => Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Expanded(child: Text(s, style: AppTheme.sub(size * c.u, color: c.cs.onSurface))),
        if (small != null)
          GestureDetector(
            onTap: onSmall,
            child: Text(small, style: AppTheme.body(9.5 * c.u, color: c.cs.secondary)),
          ),
      ],
    );

/// Status bar mockup (.sb) setinggi 27: ruang status bar asli, minimal setinggi mockup.
Widget statusGap(BuildContext c) =>
    SizedBox(height: MediaQuery.paddingOf(c).top > 27 * c.u ? MediaQuery.paddingOf(c).top : 27 * c.u);

/// .chips: chip 4 9, radius penuh, 9.5; .on terbalik.
Widget chips(BuildContext c, List<String> items, int on, ValueChanged<int> onTap) => SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) SizedBox(width: 5 * c.u),
          GestureDetector(
            onTap: () => onTap(i),
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 9 * c.u, vertical: 4 * c.u),
              decoration: BoxDecoration(
                color: i == on ? c.cs.onSurface : c.cs.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(items[i], style: AppTheme.body(9.5 * c.u, color: i == on ? c.cs.surface : c.cs.onSurface)),
            ),
          ),
        ],
      ]),
    );

/// .big: lingkaran aksen, ikon terisi.
Widget big(BuildContext c, {double size = 50, bool playing = false, Color? bg, Color? fg, VoidCallback? onTap}) => GestureDetector(
      onTap: onTap,
      child: Container(
        width: size * c.u * AppTheme.iconScale,
        height: size * c.u * AppTheme.iconScale,
        decoration: BoxDecoration(color: bg ?? c.cs.primary, shape: BoxShape.circle),
        child: Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
            size: size * .52 * c.u, color: fg ?? c.cs.surface), // glyph Material berpadding: .52 lingkaran = segitiga ~ .33 seperti .big svg terisi
      ),
    );

/// .ghost: lingkaran 30 bergaris; .on berlatar aksen 22%.
Widget ghost(BuildContext c, IconData i, {bool on = false, VoidCallback? onTap}) => GestureDetector(
      onTap: onTap,
      child: Container(
        width: 30 * c.u,
        height: 30 * c.u,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: on ? c.cs.primary.withValues(alpha: .22) : null,
          border: on ? null : Border.all(color: c.cs.onSurface.withValues(alpha: .25), width: 1),
        ),
        child: ic(c, i, color: on ? c.cs.primary : null),
      ),
    );

/// .pill
Widget pill(BuildContext c, String s, {Color? bg, Color? fg, EdgeInsets? padding, VoidCallback? onTap}) =>
    GestureDetector(
      onTap: onTap,
      child: Container(
        padding: padding ?? EdgeInsets.symmetric(horizontal: 10 * c.u, vertical: 5 * c.u),
        decoration: BoxDecoration(color: bg ?? c.cs.surfaceContainerHigh, borderRadius: BorderRadius.circular(999)),
        child: Text(s, style: AppTheme.body(9.5 * c.u, color: fg ?? c.cs.onSurface)),
      ),
    );

/// .seek: rel 3, isi tinta, kenop 9.
class Seek extends StatefulWidget {
  const Seek({super.key, required this.value, this.color, this.onSeek});
  final double value;
  final Color? color;

  /// Diisi = bisa digeser. Posisi baru dikirim saat jari dilepas (player.html), bukan selama diseret.
  final ValueChanged<double>? onSeek;

  @override
  State<Seek> createState() => _SeekState();
}

class _SeekState extends State<Seek> {
  double? _drag; // nilai selama jari menyentuh; null = diam

  @override
  Widget build(BuildContext context) {
    final u = context.u;
    final ink = widget.color ?? context.cs.onSurface;
    return LayoutBuilder(builder: (_, box) {
      final w = box.maxWidth;
      final v = (_drag ?? widget.value).clamp(0.0, 1.0);
      final x = w * v;
      final thick = _drag != null; // .seek.thick: garis 6, kenop jadi batang 4x14
      final bar = SizedBox(
        height: 14 * u,
        child: Stack(alignment: Alignment.centerLeft, clipBehavior: Clip.none, children: [
          AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              height: (thick ? 6 : 3) * u,
              decoration: BoxDecoration(color: ink.withValues(alpha: .18), borderRadius: BorderRadius.circular(3 * u))),
          AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: x,
              height: (thick ? 6 : 3) * u,
              decoration: BoxDecoration(color: ink, borderRadius: BorderRadius.circular(3 * u))),
          Positioned(
            left: x - (thick ? 2 : 4.5) * u,
            child: Container(
                width: (thick ? 4 : 9) * u,
                height: (thick ? 14 : 9) * u,
                decoration: BoxDecoration(color: ink, borderRadius: BorderRadius.circular(5 * u))),
          ),
        ]),
      );
      if (widget.onSeek == null) return SizedBox(height: 9 * u, child: OverflowBox(maxHeight: 14 * u, child: bar));
      void at(double dx) => setState(() => _drag = (dx / w).clamp(0.0, 1.0));
      void done() {
        if (_drag != null) widget.onSeek!(_drag!);
        setState(() => _drag = null);
      }
      // Area sentuh 26u (~46dp) walau garisnya tipis.
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragStart: (d) => at(d.localPosition.dx),
        onHorizontalDragUpdate: (d) => at(d.localPosition.dx),
        onHorizontalDragEnd: (_) => done(),
        onHorizontalDragCancel: done,
        onTapDown: (d) => at(d.localPosition.dx),
        onTapUp: (_) => done(),
        onTapCancel: done,
        child: SizedBox(height: 26 * u, child: Center(child: bar)),
      );
    });
  }
}

/// .snack: latar tinta, teks latar, aksi aksen.
void snack(BuildContext c, String msg, {String? action, VoidCallback? onAction}) {
  final u = c.u;
  ScaffoldMessenger.of(c)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      behavior: SnackBarBehavior.floating,
      margin: EdgeInsets.fromLTRB(10 * u, 0, 10 * u, 110 * u),
      padding: EdgeInsets.symmetric(horizontal: 11 * u, vertical: 9 * u),
      backgroundColor: c.cs.onSurface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10 * u)),
      elevation: 0,
      content: Row(children: [
        Expanded(child: Text(msg, style: AppTheme.body(10 * u, color: c.cs.surface))),
        if (action != null)
          GestureDetector(
            onTap: onAction,
            child: Text(action, style: AppTheme.body(10 * u, color: AppTheme.terracotta, weight: FontWeight.w700)),
          ),
      ]),
    ));
}

/// Bar atas halaman turunan: chevron + aksi kanan.
Widget backRow(BuildContext c, {IconData icon = LucideIcons.chevronLeft, Widget? middle, Widget? right, VoidCallback? onBack}) => pad(
      c,
      Row(children: [
        GestureDetector(onTap: onBack ?? () => Navigator.maybePop(c), child: ic(c, icon)),
        SizedBox(width: 8 * c.u),
        Expanded(child: middle ?? const SizedBox()),
        SizedBox(width: 8 * c.u),
        right ?? const SizedBox(),
      ]),
    );
