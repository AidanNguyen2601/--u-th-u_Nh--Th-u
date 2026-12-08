import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/i18n.dart';
import '../core/ui_prefs.dart';

/// La co ve bang code (khong phu thuoc font emoji, Windows khong hien emoji co)
class FlagIcon extends StatelessWidget {
  final String lang;
  final double width;
  const FlagIcon(this.lang, {super.key, this.width = 24});
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(2),
        child: Container(
          decoration: BoxDecoration(border: Border.all(color: Colors.black12, width: 0.5)),
          child: CustomPaint(size: Size(width, width * 2 / 3), painter: lang == 'en' ? _UkFlag() : _VnFlag()),
        ),
      );
}

class _VnFlag extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    c.drawRect(Offset.zero & s, Paint()..color = const Color(0xFFDA251D));
    // Ngoi sao vang 5 canh o giua, ban kinh ~ 0.3 chieu cao
    final cx = s.width / 2, cy = s.height / 2, R = s.height * 0.3, r = R * 0.382;
    final p = Path();
    for (var i = 0; i < 10; i++) {
      final rad = i.isEven ? R : r;
      final a = -math.pi / 2 + i * math.pi / 5;
      final pt = Offset(cx + rad * math.cos(a), cy + rad * math.sin(a));
      i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
    }
    p.close();
    c.drawPath(p, Paint()..color = const Color(0xFFFFFF00));
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

/// Co Vuong quoc Anh (Union Jack), ve tren he toa do 60 x 30 roi co gian
class _UkFlag extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    c.save();
    c.scale(s.width / 60, s.height / 30);
    const blue = Color(0xFF012169), red = Color(0xFFC8102E);
    c.drawRect(const Rect.fromLTWH(0, 0, 60, 30), Paint()..color = blue);
    final white6 = Paint()
      ..color = Colors.white
      ..strokeWidth = 6;
    c.drawLine(Offset.zero, const Offset(60, 30), white6);
    c.drawLine(const Offset(60, 0), const Offset(0, 30), white6);
    final red2 = Paint()
      ..color = red
      ..strokeWidth = 2;
    c.drawLine(Offset.zero, const Offset(60, 30), red2);
    c.drawLine(const Offset(60, 0), const Offset(0, 30), red2);
    c.drawRect(const Rect.fromLTWH(25, 0, 10, 30), Paint()..color = Colors.white);
    c.drawRect(const Rect.fromLTWH(0, 10, 60, 10), Paint()..color = Colors.white);
    c.drawRect(const Rect.fromLTWH(27, 0, 6, 30), Paint()..color = red);
    c.drawRect(const Rect.fromLTWH(0, 12, 60, 6), Paint()..color = red);
    c.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

/// Nut doi ngon ngu: hien co ngon ngu dang dung; bam de chon Tieng Viet / English
class LangSwitch extends StatelessWidget {
  final Color? color;
  const LangSwitch({super.key, this.color});
  @override
  Widget build(BuildContext context) {
    final ui = context.watch<UiPrefs>();
    return PopupMenuButton<String>(
      tooltip: 'Ngôn ngữ'.tr,
      onSelected: (l) => ui.update(lang: l),
      itemBuilder: (_) => [
        for (final e in supportedLangs.entries)
          PopupMenuItem(
            value: e.key,
            child: Row(children: [
              FlagIcon(e.key),
              const SizedBox(width: 10),
              Text(e.value, style: TextStyle(fontWeight: ui.lang == e.key ? FontWeight.w700 : FontWeight.normal)),
              if (ui.lang == e.key) ...[const Spacer(), const Icon(Icons.check, size: 18)],
            ]),
          ),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          FlagIcon(ui.lang),
          const SizedBox(width: 4),
          Text(ui.lang.toUpperCase(), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: color)),
        ]),
      ),
    );
  }
}
