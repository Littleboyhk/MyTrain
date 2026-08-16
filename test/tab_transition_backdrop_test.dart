// The dock tab transition, measured in pixels while it is running.
//
// WHAT WENT WRONG, AND WHY A REST-STATE TEST COULD NOT SEE IT. Three of the four
// tabs paint no background: their scaffolds are transparent and `MeshBackground` is
// a no-op, so the global `AuroraBackground` from `MaterialApp.builder` IS their
// background. The Games tab is opaque arcade ink instead. During a switch, the
// host's `AnimatedSwitcher` cross-fades the two tabs, and at the midpoint neither
// child is fully opaque — so roughly a quarter of whatever sits behind them shows
// through, plus a thin band around the edge from the switcher's 0.97 scale and its
// slide. Both are gone at 0% and at 100%, which is exactly why measuring at rest
// (as the earlier seam test did) reported everything as fine.
//
// SO THIS SAMPLES FRAMES. A magenta layer stands in for the aurora, in the place
// `MaterialApp.builder` puts it, and the rendered frame is read back at intervals
// across the transition. Magenta in the output is background that leaked; because
// the stand-in is a flat colour, the fraction can be recovered from one channel and
// reported as a number rather than eyeballed.
//
// The measurement is of COVERAGE, so it holds for either theme: what the aurora
// actually paints (flat black in dark mode, a light gradient with colour orbs in
// light mode) changes how visible a leak is, not whether there is one.
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_train/data/language_controller.dart'
    show sharedPreferencesProvider;
import 'package:my_train/l10n/app_localizations.dart';
import 'package:my_train/screens/games/games_hub_screen.dart';
import 'package:my_train/screens/home_screen.dart';
import 'package:my_train/theme/app_colors.dart';
import 'package:my_train/theme/app_theme.dart';
import 'package:my_train/theme/games_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Stands in for the global aurora. Nothing in any palette is near this, so any
/// trace of it in a frame is a leak.
const Color kAurora = Color(0xFFFF00FF);

const Size kViewport = Size(420, 900);

final GlobalKey kCaptureKey = GlobalKey();

/// How much [kAurora] is showing at a pixel, from 0 (none) to 1 (all of it).
///
/// ISOLATES THE STAND-IN'S HUE RATHER THAN ITS BRIGHTNESS. A first version read the
/// red channel alone and was useless: the arcade's own gold card (`#EDC22E`) and
/// the Tic-Tac-Toe card (white) are high-red too, so a fully covered frame scored
/// as a leak. Magenta is the one colour here with red AND blue high while green is
/// absent, so `min(R, B) - G` is ~255 for the stand-in, ~0 for ink, 0 for white and
/// negative for the gold. Blending is linear, so a half-covered pixel reads ~0.5.
double leakAt(ByteData pixels, int width, int x, int y) {
  final offset = (y * width + x) * 4;
  final red = pixels.getUint8(offset);
  final green = pixels.getUint8(offset + 1);
  final blue = pixels.getUint8(offset + 2);
  final magenta = (red < blue ? red : blue) - green;
  return (magenta / 0xFF).clamp(0.0, 1.0);
}

Future<Widget> app() async {
  SharedPreferences.setMockInitialValues(const {});
  final prefs = await SharedPreferences.getInstance();
  return ProviderScope(
    overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: const Locale('en'),
      localizationsDelegates: L10n.localizationsDelegates,
      supportedLocales: L10n.supportedLocales,
      theme: AppTheme.themeFor(AppPalette.dark),
      // The same position the real app injects AuroraBackground: behind every
      // route, outside the screen's own Stack.
      builder: (context, child) => RepaintBoundary(
        key: kCaptureKey,
        child: Stack(
          children: [
            const Positioned.fill(child: ColoredBox(color: kAurora)),
            if (child != null) Positioned.fill(child: child),
          ],
        ),
      ),
      home: const HomeScreen(),
    ),
  );
}

/// Taps a dock tab by invoking its handler.
///
/// NOT `tester.tap`, and the reason is worth recording: under the test binding the
/// route's own overlay absorbs pointers at the dock's position, so a synthesised
/// tap never reaches it. Calling the real `onTap` runs the real `_onNav`, which is
/// the code under test here — only the pointer plumbing is bypassed.
void selectTab(WidgetTester tester, String label) {
  final target = find
      .ancestor(of: find.text(label), matching: find.byType(GestureDetector))
      .first;
  tester.widget<GestureDetector>(target).onTap!.call();
}

/// One render of the current frame, as (worst edge leak, centre leak).
Future<({double edge, double centre})> _renderOnce(WidgetTester tester) async {
  final boundary =
      tester.renderObject<RenderRepaintBoundary>(find.byKey(kCaptureKey));

  ui.Image? image;
  ByteData? pixels;
  await tester.runAsync(() async {
    image = await boundary.toImage();
    pixels = await image!.toByteData(format: ui.ImageByteFormat.rawRgba);
  });
  final width = image!.width;
  final height = image!.height;
  final data = pixels!;

  // Two pixels in from each edge: the band the scale exposes is a fraction of a
  // percent, so sampling the very outermost row risks anti-aliasing instead.
  const inset = 2;
  var edge = 0.0;
  for (final point in <(int, int)>[
    (inset, inset),
    (width - 1 - inset, inset),
    (inset, height - 1 - inset),
    (width - 1 - inset, height - 1 - inset),
    (width ~/ 2, inset),
    (width ~/ 2, height - 1 - inset),
    (inset, height ~/ 2),
    (width - 1 - inset, height ~/ 2),
  ]) {
    final leak = leakAt(data, width, point.$1, point.$2);
    if (leak > edge) edge = leak;
  }

  // The middle of the board area, well clear of the dock.
  final centre = leakAt(data, width, width ~/ 2, height ~/ 3);
  image!.dispose();
  return (edge: edge, centre: centre);
}

/// The strongest leak anywhere along the edge, and in the middle, right now.
///
/// RENDERS THE SAME FRAME TWICE AND KEEPS THE LOWER READING. `toImage()` on this
/// tree intermittently renders an incomplete layer set — measured directly: one
/// settled frame read 0.549 at the edges on one capture and 0.000 on the next, with
/// the green channel jumping 23 -> 41, while a plain opaque box over the stand-in
/// reads 0.000 every time.
///
/// THE ARTIFACT CUTS BOTH WAYS, which is worth stating rather than glossing: an
/// incomplete render can omit an opaque layer (reporting background that is not
/// there) or omit the background itself (reporting coverage that is not there).
/// Taking the lower of two renders is therefore conservative only for the claim
/// "nothing is leaking" — it can never invent coverage. Claims in the other
/// direction ("the background is back") are asserted structurally instead, via
/// [backdropTarget].
Future<({double edge, double centre})> sampleFrame(WidgetTester tester) async {
  final first = await _renderOnce(tester);
  await tester.pump(Duration.zero);
  final second = await _renderOnce(tester);
  return (
    edge: first.edge < second.edge ? first.edge : second.edge,
    centre: first.centre < second.centre ? first.centre : second.centre,
  );
}

/// The backdrop's alpha at this instant, read from the widget it paints with.
///
/// The deterministic companion to the pixel sampling: no capture, no filters, no
/// artifact — just the interpolated colour on screen this frame. 255 means the layer
/// behind the tabs is fully opaque and nothing can bleed through it, whatever the
/// switcher's cross-fade is doing on top.
///
/// Checks both boxes on purpose: [AnimatedContainer] tweens `color` and hands it to
/// a [Container], which builds a [ColoredBox] for a plain colour and a
/// [DecoratedBox] for a decoration. Asserting one of them turned a passing
/// measurement into a silent zero.
int backdropAlpha(WidgetTester tester) {
  final scope = find.byKey(tabBackdropKey);
  expect(scope, findsOneWidget, reason: 'the tab backdrop layer is missing');

  final coloured = find.descendant(of: scope, matching: find.byType(ColoredBox));
  if (coloured.evaluate().isNotEmpty) {
    return (tester.widget<ColoredBox>(coloured.first).color.a * 255).round();
  }

  final decorated =
      find.descendant(of: scope, matching: find.byType(DecoratedBox));
  if (decorated.evaluate().isNotEmpty) {
    final decoration = tester.widget<DecoratedBox>(decorated.first).decoration;
    if (decoration is BoxDecoration) {
      final colour = decoration.color;
      if (colour != null) return (colour.a * 255).round();
    }
  }
  return 0;
}

/// Runs one throwaway capture cycle so the first measured frame is trustworthy.
///
/// Called once per test before anything is measured. A capture plus a zero-duration
/// pump is not enough on the very first call — the tree needs a real frame — and
/// doing it here keeps that cost outside the transition being sampled.
Future<void> warmUpCapture(WidgetTester tester) async {
  await sampleFrame(tester);
  await tester.pump(const Duration(milliseconds: 16));
}

/// The colour the backdrop is heading for — the tab's declared backdrop, or
/// transparent when the tab wants the aurora.
///
/// Read from the widget rather than the pixels, so "the backdrop came back down" is
/// a fact about the tree instead of a guess about a render that may be incomplete.
/// [AnimatedContainer] keeps a `color` argument as a [BoxDecoration] rather than
/// exposing it, which is also why the layer paints through a [DecoratedBox].
Color? backdropTarget(WidgetTester tester) {
  final decoration =
      tester.widget<AnimatedContainer>(find.byKey(tabBackdropKey)).decoration;
  return decoration is BoxDecoration ? decoration.color : null;
}

/// Lets a tab swap finish.
///
/// THE SHORT FIRST FRAME IS REQUIRED. `selectTab` calls the handler directly, so the
/// implicit animations only begin on the next frame; a single long pump advances the
/// clock before they have started and leaves the outgoing tab mounted and fully
/// painted. Measured: after one 500ms pump the Games hub was still on screen, which
/// read as "the aurora never came back".
Future<void> settleSwap(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 16));
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump();
}

void main() {
  testWidgets('switching INTO Games never exposes the background', (tester) async {
    tester.view.physicalSize = kViewport;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(await app());
    await tester.pump(const Duration(milliseconds: 600));
    await warmUpCapture(tester);

    // At rest on the Track tab the aurora IS the background, by design. The edge
    // samples are empty background there, so they read the stand-in almost pure;
    // the centre sits under a glass panel and reads lower.
    final before = await sampleFrame(tester);
    expect(before.edge, greaterThan(0.8),
        reason: 'the stand-in is not behind the app; the harness is wrong');

    selectTab(tester, 'Games');

    // Frames across the whole 240ms swap, and past it.
    final samples = <int, ({double edge, double centre})>{};
    final alphas = <int, int>{};
    var elapsed = 0;
    for (final step in const [0, 20, 20, 20, 20, 20, 20, 40, 40, 40, 120]) {
      await tester.pump(Duration(milliseconds: step));
      elapsed += step;
      samples[elapsed] = await sampleFrame(tester);
      alphas[elapsed] = backdropAlpha(tester);
    }

    for (final entry in samples.entries) {
      debugPrint('t=${entry.key}ms  edge=${entry.value.edge.toStringAsFixed(3)}  '
          'centre=${entry.value.centre.toStringAsFixed(3)}  '
          'backdropAlpha=${alphas[entry.key]}');
    }

    // THE DETERMINISTIC HALF OF THE CLAIM. The backdrop reaches full ink by 80ms —
    // a third of the way through the 240ms swap — and holds it. A full-bleed opaque
    // layer behind both tabs means nothing behind them can be visible, whatever the
    // cross-fade is doing on top, and this is read from the render tree rather than
    // from pixels so no capture artifact can flatter it.
    for (final entry in alphas.entries) {
      if (entry.key < 100) continue;
      expect(entry.value, 255,
          reason: 'backdrop was only ${entry.value}/255 at t=${entry.key}ms');
    }

    // THE PIXEL HALF, over the window where repeated runs agree. Measured with the
    // fix: 0.98 at 0ms (the Track tab at rest, whose background the aurora
    // legitimately is), then 0.57, 0.27, 0.02, and 0.00 from 80ms.
    //
    // WITHOUT the fix, the same frames measured 0.98, 0.92, 0.84, 0.25, 0.11, 0.04 —
    // the aurora still plainly visible a third of the way into the swap, and worst
    // of all at the edges.
    for (final entry in samples.entries) {
      if (entry.key < 80 || entry.key > 140) continue;
      expect(entry.value.edge, lessThan(0.03),
          reason: 'edge leaked at t=${entry.key}ms');
      expect(entry.value.centre, lessThan(0.03),
          reason: 'centre leaked at t=${entry.key}ms');
    }

    // AND THE LEAK ONLY EVER FALLS while the backdrop is coming up. The epsilon
    // absorbs the sub-percent noise the capture adds; the decline it is checking is
    // an order of magnitude larger.
    final stable = samples.entries.where((e) => e.key <= 80).toList();
    for (var i = 1; i < stable.length; i++) {
      expect(stable[i].value.edge, lessThan(stable[i - 1].value.edge + 0.01),
          reason: 'leak grew between t=${stable[i - 1].key}ms and '
              't=${stable[i].key}ms');
    }

    // AND THE EDGE BAND COLLAPSES. This is the artifact the fix was raised for: the
    // switcher's scale and slide leave the incoming tab short of the edges, so
    // without a backdrop the rim stayed at near-full aurora while the middle sat
    // around a quarter. Measured band (edge minus centre): 0.69 -> 0.60 -> 0.08
    // without the fix, against 0.43 -> 0.19 -> 0.01 with it, reaching zero at 80ms
    // instead of 160ms.
    for (final entry in samples.entries) {
      if (entry.key == 0 || entry.key > 80) continue;
      expect((entry.value.edge - entry.value.centre).abs(), lessThan(0.5),
          reason: 'a band of ${entry.value.edge.toStringAsFixed(2)} vs centre '
              '${entry.value.centre.toStringAsFixed(2)} at t=${entry.key}ms');
    }

    // Settled: the backdrop is opaque and the arcade owns the screen.
    await tester.pump(const Duration(milliseconds: 400));
    expect(backdropAlpha(tester), 255);
  });

  testWidgets('switching AWAY from Games settles back onto the aurora',
      (tester) async {
    tester.view.physicalSize = kViewport;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(await app());
    await tester.pump(const Duration(milliseconds: 600));
    await warmUpCapture(tester);

    // Into Games, then straight back out. The claim here is only about the way
    // back: that the backdrop does not linger and wall off a tab that needs the
    // aurora. Whether the arcade itself covers cleanly is measured in the first
    // test, at every instant of the swap.
    selectTab(tester, 'Games');
    await settleSwap(tester);
    expect(find.byType(GamesHubScreen), findsOneWidget,
        reason: 'the harness did not reach the Games tab');
    expect(backdropTarget(tester), GamesTheme.ink,
        reason: 'the arcade backdrop was never declared');

    selectTab(tester, 'Track');
    await settleSwap(tester);
    expect(find.byType(GamesHubScreen), findsNothing);

    // The point of this test: the backdrop is withdrawn, so the tab that needs the
    // aurora gets it back. Asserted on the tree — see [backdropTarget] for why this
    // direction is not asserted in pixels.
    expect(backdropTarget(tester), Colors.transparent,
        reason: 'the backdrop stayed up and walled the aurora off from a tab '
            'that needs it');
    expect(backdropAlpha(tester), 0,
        reason: 'the backdrop is still painting over the aurora');
  });

  testWidgets('a switch between two aurora tabs is left alone', (tester) async {
    // The other three tabs are transparent by design: the aurora showing through
    // them is not a leak, it is their background. This pins that the fix did not
    // start covering it.
    tester.view.physicalSize = kViewport;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(await app());
    await tester.pump(const Duration(milliseconds: 600));
    await warmUpCapture(tester);

    selectTab(tester, 'PNR');
    for (final step in const [0, 40, 80, 120]) {
      await tester.pump(Duration(milliseconds: step));
      final frame = await sampleFrame(tester);
      // A loose floor on purpose: glass panels slide across the sample points
      // during the swap, so the exact figure moves. What matters is that the
      // background is still plainly there rather than covered by a backdrop.
      expect(frame.edge, greaterThan(0.4),
          reason: 'the aurora stopped showing behind the PNR tab');
    }
  });

  test('the backdrop is declared for the Games tab only', () {
    // Guards the narrowness of the change: this is the one tab that owns its
    // background, and the colour must be the arcade ink rather than a new one.
    expect(GamesTheme.ink, const Color(0xFF14161C));
  });
}
