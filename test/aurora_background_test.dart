// Guards the dark-mode backdrop against the violet haze that used to sit in the
// middle of the screen.
//
// THE BUG THIS EXISTS FOR. AuroraBackground paints four colour orbs over the
// base mesh. They are anchored near the corners, but each one is 0.8-0.95 of the
// viewport and they all sit behind a single 70-sigma blur, so their tails
// reached well past the centre and summed there into a visible violet glow — on
// a theme whose mesh is declared as pure #000000 and documented as "signature
// pure black". It showed up most clearly as a bloom in the empty area below the
// home screen's search field.
//
// Lowering the per-orb opacity is not a fix, because the haze is the sum of four
// overlapping tails rather than any single orb being too strong. Dark mode
// therefore paints the mesh and nothing over it.
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_train/theme/glass_quality.dart';
import 'package:my_train/theme/glass_theme.dart';
import 'package:my_train/widgets/aurora_background.dart';

const Key _boundaryKey = Key('aurora-boundary');

Widget host({required bool dark}) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      brightness: dark ? Brightness.dark : Brightness.light,
      extensions: <ThemeExtension<dynamic>>[
        dark ? GlassTheme.dark : GlassTheme.light,
      ],
    ),
    // The child is deliberately empty: whatever the backdrop paints is the only
    // thing in the captured image.
    home: const RepaintBoundary(
      key: _boundaryKey,
      child: AuroraBackground(child: SizedBox.expand()),
    ),
  );
}

/// One orb = a circular [DecoratedBox] carrying a [RadialGradient].
int orbCount(WidgetTester tester) {
  return find.byWidgetPredicate((w) {
    if (w is! DecoratedBox) return false;
    final d = w.decoration;
    return d is BoxDecoration &&
        d.shape == BoxShape.circle &&
        d.gradient is RadialGradient;
  }).evaluate().length;
}

/// Rasterises the backdrop so the assertions are about pixels the user sees,
/// not about the widget tree that produced them.
Future<({ByteData bytes, int width, int height})> raster(
  WidgetTester tester,
) async {
  final boundary =
      tester.renderObject<RenderRepaintBoundary>(find.byKey(_boundaryKey));
  final image = (await tester.runAsync(() => boundary.toImage()))!;
  final bytes = (await tester.runAsync(
    () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
  ))!;
  final result = (bytes: bytes, width: image.width, height: image.height);
  image.dispose();
  return result;
}

Color pixelAt(({ByteData bytes, int width, int height}) img, int x, int y) {
  final int offset = (y * img.width + x) * 4;
  return Color.fromARGB(
    img.bytes.getUint8(offset + 3),
    img.bytes.getUint8(offset),
    img.bytes.getUint8(offset + 1),
    img.bytes.getUint8(offset + 2),
  );
}

void main() {
  tearDown(() => GlassQuality.instance.resetForTest());

  test('the dark mesh is the pure black this suite assumes', () {
    // If this ever gains a tint, the pixel assertions below stop meaning
    // "no orbs" and start meaning "no orbs and no mesh colour".
    for (final c in GlassTheme.dark.mesh) {
      expect(c, const Color(0xFF000000));
    }
  });

  group('dark', () {
    testWidgets('the centre of the screen is pure black', (tester) async {
      await tester.pumpWidget(host(dark: true));
      await tester.pump(const Duration(milliseconds: 400));

      final img = await raster(tester);

      // The haze covered a broad area around the middle, so sample a grid over
      // the central 40% rather than a single pixel.
      final int x0 = (img.width * 0.3).round();
      final int x1 = (img.width * 0.7).round();
      final int y0 = (img.height * 0.3).round();
      final int y1 = (img.height * 0.7).round();

      for (int y = y0; y < y1; y += 16) {
        for (int x = x0; x < x1; x += 16) {
          expect(
            pixelAt(img, x, y),
            const Color(0xFF000000),
            reason: 'pixel ($x, $y) is tinted — the aurora is bleeding into '
                'the centre again',
          );
        }
      }
    });

    testWidgets('paints no orbs and no blur pass', (tester) async {
      await tester.pumpWidget(host(dark: true));

      expect(orbCount(tester), 0);
      // The full-screen ImageFilter.blur is the aurora's largest GPU cost and
      // there is nothing left for it to soften on dark.
      expect(find.byType(ImageFiltered), findsNothing);
    });
  });

  group('light', () {
    // The haze was fixed by removing the orbs on dark only. Deleting them
    // everywhere would strip the colour that light-mode glass refracts, so pin
    // that they survive.
    testWidgets('still paints all four blurred orbs', (tester) async {
      await tester.pumpWidget(host(dark: false));

      expect(orbCount(tester), 4);
      expect(find.byType(ImageFiltered), findsOneWidget);

      // Unmount so the repeating drift controller is disposed inside the test.
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('the centre carries colour', (tester) async {
      await tester.pumpWidget(host(dark: false));
      await tester.pump(const Duration(milliseconds: 400));

      final img = await raster(tester);
      final centre =
          pixelAt(img, (img.width * 0.5).round(), (img.height * 0.5).round());

      expect(centre, isNot(const Color(0xFF000000)));
      // Light mode is a luminous lavender backdrop, not a neutral grey one.
      expect(centre.a, 1.0);
      expect(
        centre.r > 0.5 && centre.g > 0.5 && centre.b > 0.5,
        isTrue,
        reason: 'light backdrop went dark: $centre',
      );

      await tester.pumpWidget(const SizedBox.shrink());
    });
  });
}
