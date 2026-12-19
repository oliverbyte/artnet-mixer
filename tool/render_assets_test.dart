// Renders the app icon and README/website screenshots.
// Run: flutter test tool/render_assets_test.dart
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:artnet_mixer/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _loadFonts() async {
  final dir = '${Platform.environment['FLUTTER_ROOT'] ?? '/Users/o.baltz/Documents/workspace/flutter'}/bin/cache/artifacts/material_fonts';
  Future<ByteData> b(String f) async => ByteData.view(File('$dir/$f').readAsBytesSync().buffer);
  final roboto = FontLoader('Roboto')
    ..addFont(b('Roboto-Regular.ttf'))
    ..addFont(b('Roboto-Bold.ttf'))
    ..addFont(b('Roboto-Medium.ttf'));
  await roboto.load();
  final icons = FontLoader('MaterialIcons')..addFont(b('MaterialIcons-Regular.otf'));
  await icons.load();
}

Future<void> _savePng(ui.Image img, String path) async {
  final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
  File(path).createSync(recursive: true);
  File(path).writeAsBytesSync(bytes!.buffer.asUint8List());
}

void main() {
  testWidgets('icon', (tester) async {
    await tester.runAsync(() async {
      final rec = ui.PictureRecorder();
      final c = Canvas(rec);
      const s = 1024.0;
      final body = RRect.fromRectAndRadius(const Rect.fromLTWH(100, 100, 824, 824), const Radius.circular(185));
      c.drawRRect(
          body,
          Paint()
            ..shader = ui.Gradient.linear(const Offset(0, 100), const Offset(0, 924),
                [const Color(0xFF2B2F3A), const Color(0xFF0E1016)]));
      c.clipRRect(body);
      final levels = [0.35, 0.75, 0.55, 0.9];
      for (var i = 0; i < 4; i++) {
        final x = 100 + 824 * (i + 1) / 5;
        const top = 230.0, bot = 794.0;
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x - 11, top, 22, bot - top), const Radius.circular(11)),
            Paint()..color = Colors.white12);
        final y = bot - (bot - top) * levels[i];
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(x - 11, y, x + 11, bot), const Radius.circular(11)),
            Paint()..color = const Color(0xFFFFB300).withValues(alpha: 0.55));
        final knob = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(x, y), width: 96, height: 62), const Radius.circular(14));
        c.drawRRect(knob.shift(const Offset(0, 6)), Paint()..color = Colors.black38..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8));
        c.drawRRect(knob, Paint()..color = const Color(0xFFFFC21A));
        c.drawLine(Offset(x - 32, y), Offset(x + 32, y), Paint()..color = const Color(0xFF0E1016)..strokeWidth = 7..strokeCap = StrokeCap.round);
      }
      final img = await rec.endRecording().toImage(s.toInt(), s.toInt());
      await _savePng(img, 'build/assets/icon_1024.png');
    });
  });

  testWidgets('screenshot', (tester) async {
    await _loadFonts();
    tester.view.physicalSize = const Size(2560, 1440);
    tester.view.devicePixelRatio = 2;
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(key: key, child: const MixerApp()));
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 500)));
    await tester.pump();
    for (var ch = 0; ch < 22; ch++) {
      final v = 0.5 + 0.45 * math.sin(ch * 0.55) * math.cos(ch * 0.17);
      final r = tester.getRect(find.descendant(of: find.byType(ChannelFader).at(ch), matching: find.byType(CustomPaint)).last);
      final g = await tester.startGesture(Offset(r.center.dx, r.bottom - r.height * v));
      await g.up();
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pump();
    final ro = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    await tester.runAsync(() async => _savePng(await ro.toImage(pixelRatio: 1), 'build/assets/screenshot.png'));
    await tester.pumpWidget(const SizedBox());
  });
}
