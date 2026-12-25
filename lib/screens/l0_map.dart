import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart' hide Text;

import '../core/embed_env.dart';
import '../core/l10n.dart';
import '../core/theme.dart';
import '../core/tr_text.dart';
import '../services/script_sync.dart';

/// 동네 지도의 장소 하나 — `assets/data/map_places.json`(서버 원고가 있으면 그것).
/// 지도 안 자리(0~1) = 그림 지도용 ix·iy(없으면 x·y). 본보기 = 한국어앱 `features/l0/l0_map.dart`.
class L0Place {
  final String id, name, emoji;
  final double x, y;
  const L0Place(this.id, this.name, this.emoji, this.x, this.y);

  static List<L0Place> parse(String raw) => [
        for (final p in ((jsonDecode(raw) as Map<String, dynamic>)['places'] as List).cast<Map<String, dynamic>>())
          L0Place(p['id'] as String, p['name'] as String, p['emoji'] as String? ?? '📍', ((p['ix'] ?? p['x']) as num).toDouble(), ((p['iy'] ?? p['y']) as num).toDouble()),
      ];

  static Future<List<L0Place>>? _f;
  static int _rev = -1;
  static void clear() => _f = null;
  static Future<List<L0Place>> load() {
    final rev = ScriptSync.instance.shownRev;
    if (rev != _rev) _f = null; // 서버 원고가 늦게 왔으면 다시 읽는다
    _rev = rev;
    return _f ??= ScriptSync.instance.load('map_places.json').then(parse).catchError((Object _) => const <L0Place>[]);
  }
}

/// 지도 비율 3:2(서버 그림 1512×1008).
const double _aspect = 3 / 2;

/// 이보다 좁은 화면에서는 지도를 이 너비로 그리고 옆으로 밀어 본다 — 핀(44pt 이상)과 이름표가 서로 겹치지 않게.
const double kL0MapMinWidth = 520;

/// 핀 크기(터치 영역 44pt 이상).
double l0PinSize(double mapWidth) => (mapWidth / 11).clamp(44.0, 58.0);

/// L0 상황 지도 — 그림 지도(assets/images/map/l0_town.jpg, 나라별 동네 그림) 위에 장소 핀.
/// 그림을 못 읽으면 코드로 그린 동네(_TownPainter)를 깐다. 핀을 누르면 [onTap].
class L0PlaceMap extends StatelessWidget {
  final List<L0Place> places;
  final Map<String, int> done; // 장소별 끝낸 묶음 수
  final Map<String, int> total; // 장소별 묶음 수
  final void Function(L0Place) onTap;
  const L0PlaceMap({super.key, required this.places, required this.done, required this.total, required this.onTap});

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final w = math.max(c.maxWidth, kL0MapMinWidth), h = w / _aspect;
        final map = Container(
          width: w,
          height: h,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), border: Border.all(color: AppColors.line)),
          child: _layer(w, h),
        );
        if (w <= c.maxWidth) return map;
        return SingleChildScrollView(key: const ValueKey('l0-map-scroll'), scrollDirection: Axis.horizontal, child: map);
      });

  Widget _layer(double w, double h) {
    final pin = l0PinSize(w), label = w * 0.17;
    return Stack(clipBehavior: Clip.none, children: [
      Positioned.fill(
        child: Image.asset(assetPath('assets/images/map/l0_town.jpg'), fit: BoxFit.cover, errorBuilder: (_, _, _) => const CustomPaint(painter: _TownPainter())),
      ),
      for (final p in places)
        Positioned(
          left: p.x * w - label / 2,
          top: p.y * h - pin * 0.9,
          width: label,
          child: _Pin(place: p, size: pin, done: done[p.id] ?? 0, total: total[p.id] ?? 0, onTap: () => onTap(p)),
        ),
    ]);
  }
}

/// 동네 바탕(그림이 없을 때) — 잔디, 큰길 두 줄·골목, 아래쪽 강, 건물 블록, 나무.
class _TownPainter extends CustomPainter {
  const _TownPainter();
  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    canvas.drawRect(Offset.zero & s, Paint()..color = const Color(0xFFEAF4E4));
    final blocks = <(double, double, double, double, int)>[
      (0.04, 0.08, 0.26, 0.30, 0xFFFFF1DC),
      (0.32, 0.06, 0.20, 0.26, 0xFFE3EEFF),
      (0.58, 0.08, 0.20, 0.26, 0xFFFBE4E8),
      (0.80, 0.06, 0.17, 0.28, 0xFFEDE7FB),
      (0.04, 0.50, 0.30, 0.22, 0xFFE6F3F0),
      (0.58, 0.48, 0.22, 0.22, 0xFFFFF1DC),
      (0.82, 0.48, 0.16, 0.24, 0xFFE3EEFF),
    ];
    for (final (x, y, bw, bh, col) in blocks) {
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x * w, y * h, bw * w, bh * h), Radius.circular(w * 0.015)), Paint()..color = Color(col));
    }
    final river = Path()
      ..moveTo(0, h * 0.93)
      ..cubicTo(w * 0.3, h * 0.88, w * 0.6, h * 1.0, w, h * 0.92)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(river, Paint()..color = const Color(0xFFBFE0F2));
    final road = Paint()
      ..color = Colors.white
      ..strokeWidth = h * 0.07
      ..strokeCap = StrokeCap.round;
    final edge = Paint()
      ..color = const Color(0xFFD8DEE6)
      ..strokeWidth = h * 0.07 + 2
      ..strokeCap = StrokeCap.round;
    final lines = <(Offset, Offset)>[
      (Offset(0, h * 0.42), Offset(w, h * 0.42)),
      (Offset(0, h * 0.78), Offset(w, h * 0.78)),
      (Offset(w * 0.30, 0), Offset(w * 0.30, h * 0.9)),
      (Offset(w * 0.56, 0), Offset(w * 0.56, h * 0.9)),
      (Offset(w * 0.79, h * 0.42), Offset(w * 0.79, h * 0.78)),
    ];
    for (final (a, b) in lines) {
      canvas.drawLine(a, b, edge);
    }
    for (final (a, b) in lines) {
      canvas.drawLine(a, b, road);
    }
    final dash = Paint()
      ..color = const Color(0xFFF2C14E)
      ..strokeWidth = 1.5;
    for (var x = 0.0; x < w; x += 14) {
      canvas.drawLine(Offset(x, h * 0.42), Offset(math.min(x + 7, w), h * 0.42), dash);
    }
    final tree = Paint()..color = const Color(0xFF9FD3A1);
    final r = w * 0.018;
    for (final (x, y) in const [(0.08, 0.86), (0.14, 0.84), (0.22, 0.87), (0.44, 0.86), (0.50, 0.84), (0.88, 0.84), (0.95, 0.86), (0.40, 0.66), (0.46, 0.70), (0.26, 0.20), (0.53, 0.30)]) {
      canvas.drawCircle(Offset(x * w, y * h), r, tree);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _Pin extends StatelessWidget {
  final L0Place place;
  final double size;
  final int done, total;
  final VoidCallback onTap;
  const _Pin({required this.place, required this.size, required this.done, required this.total, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final all = total > 0 && done >= total;
    return Semantics(
      button: true,
      label: tr(place.name),
      child: GestureDetector(
        key: ValueKey('l0-pin-${place.id}'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Stack(clipBehavior: Clip.none, children: [
            Container(
              width: size,
              height: size,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(color: all ? AppColors.matcha : AppColors.sumi, width: 2),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.16), blurRadius: 6, offset: const Offset(0, 2))],
              ),
              child: Text(place.emoji, style: TextStyle(fontSize: size * 0.46)),
            ),
            if (total > 0)
              Positioned(
                right: -8,
                top: -5,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: BoxDecoration(color: done > 0 ? AppColors.matcha : AppColors.muted, borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.white, width: 1.5)),
                  child: Text('$done/$total', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Colors.white)),
                ),
              ),
          ]),
          const SizedBox(height: 2),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.92), borderRadius: BorderRadius.circular(8)),
            child: Text(
              tr(place.name),
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              textScaler: TextScaler.noScaling,
              style: const TextStyle(fontSize: 10.5, height: 1.15, fontWeight: FontWeight.w800, color: AppColors.sumi),
            ),
          ),
        ]),
      ),
    );
  }
}
