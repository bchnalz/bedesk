// BeDesk: tampilan piksel yang sekeluarga dengan LOG-ROK. Hanya dipakai di desktop.
//
// Berkas ini sengaja tidak mengimpor common.dart, supaya common.dart boleh memakainya.
import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import 'ikon_piksel.dart';

class Piksel {
  Piksel._();

  static const bg = Color(0xFF10141F);
  static const pan = Color(0xFF1C2436);
  static const pan2 = Color(0xFF26314A);
  static const edge = Color(0xFF46557A);
  static const gold = Color(0xFFD0A05C);
  static const ink = Color(0xFFF2F3F7);
  static const soft = Color(0xFFB3BDD2);
  static const line = Color(0xFF2C3854);
  static const tepi = Color(0xFF14121C);
  static const tombol = Color(0xFF3B4762);
  static const tombolRedup = Color(0xFF2F3A52);
  static const kenop = Color(0xFF7D8AA8);
  static const sun = Color(0xFFFFCB52);
  static const aktif = Color(0xFFF2B51E);
  static const tintaAktif = Color(0xFF2A1204);
  static const hijau = Color(0xFF8FE0A0);
  static const lampu = Color(0xFF4FCE6C);
  static const lampuKuning = Color(0xFFF2B51E);
  static const lampuMerah = Color(0xFFE0594F);
  static const merah = Color(0xFFC8322A);
  static const latarRemote = Color(0xFF17453A);
  static const tintaRemote = Color(0xFFC5F5DC);

  static const huruf = 'SofiaSansSemiCondensed';

  /// Bayangan tulisan satu tingkat, seperti di LOG-ROK.
  static const bayangan = [
    Shadow(color: Color(0x59000000), offset: Offset(0, 2)),
  ];
}

/// Persegi dengan sudut bertingkat dua langkah.
Path jalurPiksel(Rect r, [double s = 2]) {
  final l = r.left, t = r.top, k = r.right, b = r.bottom, d = s * 2;
  if (r.width < d * 2 || r.height < d * 2) return Path()..addRect(r);
  return Path()
    ..addPolygon([
      Offset(l, t + d),
      Offset(l + s, t + d),
      Offset(l + s, t + s),
      Offset(l + d, t + s),
      Offset(l + d, t),
      Offset(k - d, t),
      Offset(k - d, t + s),
      Offset(k - s, t + s),
      Offset(k - s, t + d),
      Offset(k, t + d),
      Offset(k, b - d),
      Offset(k - s, b - d),
      Offset(k - s, b - s),
      Offset(k - d, b - s),
      Offset(k - d, b),
      Offset(l + d, b),
      Offset(l + d, b - s),
      Offset(l + s, b - s),
      Offset(l + s, b - d),
      Offset(l, b - d),
    ], true);
}

/// Bentuk bersudut piksel untuk panel, tombol bawaan, dialog, dan menu.
class BentukPiksel extends OutlinedBorder {
  const BentukPiksel({super.side});

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.all(side.width);

  @override
  BentukPiksel copyWith({BorderSide? side}) =>
      BentukPiksel(side: side ?? this.side);

  @override
  ShapeBorder scale(double t) => BentukPiksel(side: side.scale(t));

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      jalurPiksel(rect.deflate(side.width));

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) =>
      jalurPiksel(rect);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (side.style == BorderStyle.none || side.width == 0) return;
    canvas.drawPath(
        Path.combine(
            PathOperation.difference, getOuterPath(rect), getInnerPath(rect)),
        Paint()..color = side.color);
  }

  @override
  bool operator ==(Object other) =>
      other is BentukPiksel && other.side == side;

  @override
  int get hashCode => side.hashCode;
}

class _PotongPiksel extends CustomClipper<Path> {
  const _PotongPiksel();

  @override
  Path getClip(Size size) => jalurPiksel(Offset.zero & size);

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

/// Panel berbingkai piksel. Isinya ikut dipotong mengikuti sudutnya.
class PanelPiksel extends StatelessWidget {
  final Widget child;
  final Color bingkai;
  final EdgeInsetsGeometry padding;

  const PanelPiksel({
    super.key,
    required this.child,
    this.bingkai = Piksel.edge,
    this.padding = EdgeInsets.zero,
  });

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration:
          ShapeDecoration(color: bingkai, shape: const BentukPiksel()),
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: ClipPath(
          clipper: const _PotongPiksel(),
          child: Material(
            color: Piksel.pan,
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    );
  }
}

/// Bidang cekung untuk ID, kata sandi, dan kolom isian.
class CekungPiksel extends StatelessWidget {
  final Widget child;
  final double? height;
  final bool fokus;
  final EdgeInsetsGeometry padding;

  const CekungPiksel({
    super.key,
    required this.child,
    this.height,
    this.fokus = false,
    this.padding = const EdgeInsets.symmetric(horizontal: 12),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      padding: padding,
      alignment: Alignment.center,
      decoration: ShapeDecoration(
        color: Piksel.bg,
        shape: BentukPiksel(
            side: BorderSide(
                color: fokus ? Piksel.sun : Piksel.bg, width: 2)),
      ),
      child: child,
    );
  }
}

class _PelukisIkon extends CustomPainter {
  final List<int> kisi;
  final Color color;

  const _PelukisIkon(this.kisi, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 12;
    final cat = Paint()
      ..color = color
      ..isAntiAlias = false;
    for (var y = 0; y < kisi.length; y++) {
      var x = 0;
      while (x < 12) {
        if (kisi[y] & (1 << (11 - x)) == 0) {
          x++;
          continue;
        }
        final awal = x;
        while (x < 12 && kisi[y] & (1 << (11 - x)) != 0) {
          x++;
        }
        canvas.drawRect(Rect.fromLTRB(awal * s, y * s, x * s, (y + 1) * s), cat);
      }
    }
  }

  @override
  bool shouldRepaint(_PelukisIkon old) =>
      old.color != color || old.kisi != kisi;
}

class IkonPiksel extends StatelessWidget {
  final String nama;
  final double size;
  final Color color;

  const IkonPiksel(this.nama,
      {super.key, this.size = 12, this.color = Piksel.soft});

  @override
  Widget build(BuildContext context) => CustomPaint(
      size: Size.square(size),
      painter: _PelukisIkon(kIkonPiksel[nama] ?? const [], color));
}

/// Gambar PC piksel: layar hijau bila online, gelap bila tidak.
class PcPiksel extends StatelessWidget {
  final bool online;
  final double width;

  const PcPiksel({super.key, required this.online, this.width = 32});

  @override
  Widget build(BuildContext context) => Image.asset(
        online ? 'assets/pc_on.png' : 'assets/pc_off.png',
        width: width,
        height: width * 14 / 16,
        filterQuality: FilterQuality.none,
        fit: BoxFit.fill,
      );
}

class LampuPiksel extends StatelessWidget {
  final Color color;

  const LampuPiksel({super.key, this.color = Piksel.lampu});

  @override
  Widget build(BuildContext context) => Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(
          color: color,
          boxShadow: [BoxShadow(color: color, blurRadius: 5)],
        ),
      );
}

class _PelukisTombol extends CustomPainter {
  final Color warna;
  final bool ditekan;
  final bool fokus;

  const _PelukisTombol(this.warna, this.ditekan, this.fokus);

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    final w = size.width, h = size.height;
    Paint cat(Color c) => Paint()
      ..color = c
      ..isAntiAlias = false;
    canvas.save();
    canvas.clipPath(jalurPiksel(r));
    canvas.drawRect(r, cat(warna));
    if (ditekan) {
      canvas.drawRect(Rect.fromLTWH(0, 0, w, 4), cat(const Color(0x38000000)));
    } else {
      canvas.drawRect(
          Rect.fromLTWH(0, 0, w, h / 2), cat(const Color(0x21FFFFFF)));
      canvas.drawRect(
          Rect.fromLTWH(0, h - 6, w, 6), cat(const Color(0x3D000000)));
      // garis kilap di kiri dan empat titik di kanan
      if (w >= 48) {
        canvas.drawRect(Rect.fromLTWH(6, 4, (w * .46).clamp(0.0, 90.0), 2),
            cat(const Color(0x66FFFFFF)));
        for (var i = 0; i < 4; i++) {
          canvas.drawRect(Rect.fromLTWH(w - 24 + i * 4, 4, 2, 2),
              cat(const Color(0x73FFFFFF)));
        }
      }
    }
    final garis = cat(fokus ? Piksel.sun : Piksel.tepi);
    canvas.drawPath(
        Path.combine(PathOperation.difference, Path()..addRect(r),
            jalurPiksel(r.deflate(2))),
        garis);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PelukisTombol old) =>
      old.warna != warna || old.ditekan != ditekan || old.fokus != fokus;
}

/// Efek tekan yang selalu terlihat, juga pada klik yang sangat cepat.
///
/// InkWell baru melapor sesudah gestur lain mengalah, jadi penekanan dibaca
/// langsung dari mouse dan ditahan sebentar sesudah tergambar.
mixin TahanTekan<T extends StatefulWidget> on State<T> {
  static const lama = Duration(milliseconds: 110);

  bool tekan = false;
  bool _ditahan = false;
  bool _tertunda = false;
  Timer? _timer;

  void turun() {
    _tertunda = false;
    if (tekan) return;
    _ditahan = true;
    setState(() => tekan = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _timer?.cancel();
      _timer = Timer(lama, () {
        _ditahan = false;
        if (_tertunda) naik();
      });
    });
  }

  void naik() {
    if (_ditahan) {
      _tertunda = true;
      return;
    }
    _tertunda = false;
    if (tekan && mounted) setState(() => tekan = false);
  }

  Widget bacaTekan({required bool aktif, required Widget child}) => Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (e) {
          if (aktif && e.buttons & kPrimaryButton != 0) turun();
        },
        onPointerUp: (_) => naik(),
        onPointerCancel: (_) => naik(),
        child: child,
      );

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

/// Efek tekan untuk tombol bawaan dan menu: isinya turun dan sedikit menggelap.
class TekanPiksel extends StatefulWidget {
  final bool aktif;
  final Widget child;

  const TekanPiksel({super.key, this.aktif = true, required this.child});

  /// Untuk `backgroundBuilder` pada tema tombol.
  static Widget tombol(
          BuildContext context, Set<WidgetState> states, Widget? child) =>
      TekanPiksel(
          aktif: !states.contains(WidgetState.disabled),
          child: child ?? const SizedBox.shrink());

  @override
  State<TekanPiksel> createState() => _TekanPikselState();
}

class _TekanPikselState extends State<TekanPiksel> with TahanTekan {
  @override
  Widget build(BuildContext context) => bacaTekan(
        aktif: widget.aktif,
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
              color: tekan ? const Color(0x33000000) : Colors.transparent),
          child: Transform.translate(
              offset: Offset(0, tekan ? 2 : 0), child: widget.child),
        ),
      );
}

enum RagamTombol { biasa, redup, utama, merah }

/// Tombol lencana piksel, sama dengan tombol di LOG-ROK.
class TombolPiksel extends StatefulWidget {
  final String? label;
  final String? ikon;
  final VoidCallback? onTap;
  final GestureTapDownCallback? onTapDown;
  final RagamTombol ragam;

  /// Tab yang sedang dibuka: dibedakan warnanya saja, letaknya tetap.
  final bool terpilih;
  final double height;
  final double padding;
  final double fontSize;
  final String? tooltip;

  const TombolPiksel({
    super.key,
    this.label,
    this.ikon,
    required this.onTap,
    this.onTapDown,
    this.ragam = RagamTombol.biasa,
    this.terpilih = false,
    this.height = 32,
    this.padding = 12,
    this.fontSize = 15,
    this.tooltip,
  }) : assert(label != null || ikon != null);

  @override
  State<TombolPiksel> createState() => _TombolPikselState();
}

class _TombolPikselState extends State<TombolPiksel> with TahanTekan {
  bool _hover = false;
  bool _fokus = false;

  @override
  Widget build(BuildContext context) {
    final aktif = widget.onTap != null || widget.onTapDown != null;
    final kuning = widget.terpilih || widget.ragam == RagamTombol.utama;
    var warna = kuning
        ? Piksel.aktif
        : switch (widget.ragam) {
            RagamTombol.merah => Piksel.merah,
            RagamTombol.redup => Piksel.tombolRedup,
            _ => Piksel.tombol,
          };
    if (_hover && aktif && !widget.terpilih) {
      warna = Color.lerp(warna, Colors.white, .12)!;
    }
    final tulisan = kuning
        ? Piksel.tintaAktif
        : widget.ragam == RagamTombol.redup
            ? Piksel.soft
            : Colors.white;
    final ditekan = tekan && aktif;
    final hanyaIkon = widget.label == null;

    Widget isi = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (widget.ikon != null) IkonPiksel(widget.ikon!, color: tulisan),
        if (widget.ikon != null && !hanyaIkon) const SizedBox(width: 8),
        if (!hanyaIkon)
          Flexible(
            child: Text(
              widget.label!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: Piksel.huruf,
                fontSize: widget.fontSize,
                height: 1.2,
                fontWeight: FontWeight.w700,
                color: tulisan,
                shadows: kuning ? null : Piksel.bayangan,
              ),
            ),
          ),
      ],
    );

    isi = CustomPaint(
      painter: _PelukisTombol(warna, ditekan, _fokus),
      child: SizedBox(
        height: widget.height,
        width: hanyaIkon ? widget.height : null,
        child: Padding(
          padding: EdgeInsets.fromLTRB(hanyaIkon ? 0 : widget.padding,
              ditekan ? 2 : 0, hanyaIkon ? 0 : widget.padding, ditekan ? 0 : 2),
          child: Center(widthFactor: 1, child: isi),
        ),
      ),
    );

    isi = Semantics(
      button: true,
      enabled: aktif,
      selected: widget.terpilih,
      label: hanyaIkon ? widget.tooltip : null,
      child: InkWell(
        onTap: widget.onTap ?? (widget.onTapDown == null ? null : () {}),
        onTapDown: widget.onTapDown,
        onHover: (v) => setState(() => _hover = v),
        onHighlightChanged: (v) => v ? turun() : naik(),
        onFocusChange: (v) => setState(() => _fokus = v),
        hoverColor: Colors.transparent,
        focusColor: Colors.transparent,
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        child: bacaTekan(aktif: aktif, child: isi),
      ),
    );
    if (!aktif) isi = Opacity(opacity: .5, child: isi);
    if (widget.tooltip != null) {
      isi = Tooltip(
          message: widget.tooltip!, excludeFromSemantics: true, child: isi);
    }
    return isi;
  }
}

/// Saklar piksel untuk izin di jendela PC yang diremote.
class SaklarPiksel extends StatelessWidget {
  final bool nyala;

  const SaklarPiksel({super.key, required this.nyala});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 42,
      height: 22,
      padding: const EdgeInsets.all(2),
      alignment: nyala ? Alignment.centerRight : Alignment.centerLeft,
      decoration: BoxDecoration(
        color: nyala ? Piksel.aktif : Piksel.bg,
        border: Border.all(color: Piksel.tepi, width: 2),
      ),
      child: Container(
        width: 14,
        height: 14,
        decoration: BoxDecoration(
          color: nyala ? const Color(0xFFFFF6DC) : Piksel.kenop,
          border: const Border(
              bottom: BorderSide(color: Color(0x4D000000), width: 3)),
        ),
      ),
    );
  }
}
