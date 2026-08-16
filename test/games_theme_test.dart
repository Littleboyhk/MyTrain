// The games section's visual identity, as three claims a restyle can break.
//
// WHY THESE ARE TESTS AND NOT A SCREENSHOT.
//
//  1. THE MESH SEAM. The games hub is also a dock tab, and the dock host paints the
//     app's `MeshBackground` in the same `Positioned.fill` bounds as the tab body.
//     An arcade that does not paint edge to edge lets the app's violet mesh show
//     around it. That was a real risk in this change — the hub used to skip its own
//     background when embedded, on purpose, because glass is meant to let the mesh
//     through. Now it must cover it, and "must cover it" is measurable.
//  2. THE ARCHITECTURAL BOUNDARY. The whole point of `games_theme.dart` is that the
//     games do not reach into the glass system. That is a property of the source,
//     so it is asserted against the source.
//  3. CONTRAST. Each palette pairing was chosen against a computed WCAG ratio.
//     Those numbers are only true until someone nudges a hex, so the ratios are
//     recomputed here rather than trusted to a comment.
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_train/data/language_controller.dart'
    show sharedPreferencesProvider;
import 'package:my_train/l10n/app_localizations.dart';
import 'package:my_train/screens/games/games_hub_screen.dart';
import 'package:my_train/theme/app_colors.dart';
import 'package:my_train/theme/app_theme.dart';
import 'package:my_train/theme/games_theme.dart';
import 'package:my_train/widgets/games/arcade.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A stand-in for the app's mesh, in a colour nothing in the games palette uses —
/// so if any of it survives, it is unmistakable.
const Color kMeshStandIn = Color(0xFFFF00FF);

/// Mimics the dock host: the mesh and the tab body share one `Positioned.fill`.
Future<Widget> dockHost(Widget tab) async {
  SharedPreferences.setMockInitialValues(const {});
  final prefs = await SharedPreferences.getInstance();
  return ProviderScope(
    overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    child: MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: L10n.localizationsDelegates,
      supportedLocales: L10n.supportedLocales,
      theme: AppTheme.themeFor(AppPalette.dark),
      home: Scaffold(
        backgroundColor: Colors.transparent,
        body: Stack(
          children: [
            const Positioned.fill(child: ColoredBox(color: kMeshStandIn)),
            Positioned.fill(child: tab),
          ],
        ),
      ),
    ),
  );
}

// ---------------------------------------------------------------------------
// WCAG
// ---------------------------------------------------------------------------

double _channel(int c) {
  final s = c / 255.0;
  return s <= 0.03928 ? s / 12.92 : pow((s + 0.055) / 1.055, 2.4).toDouble();
}

double luminance(Color c) {
  final r = (c.r * 255).round();
  final g = (c.g * 255).round();
  final b = (c.b * 255).round();
  return 0.2126 * _channel(r) + 0.7152 * _channel(g) + 0.0722 * _channel(b);
}

double contrast(Color a, Color b) {
  final la = luminance(a), lb = luminance(b);
  return (max(la, lb) + 0.05) / (min(la, lb) + 0.05);
}

void main() {
  group('the mesh seam, which is the one thing this restyle could leave broken',
      () {
    testWidgets('the embedded hub paints its background edge to edge',
        (tester) async {
      tester.view.physicalSize = const Size(1200, 2000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(await dockHost(const GamesHubScreen(embedded: true)));
      await tester.pump(const Duration(milliseconds: 400));

      final background = find.byType(ArcadeBackground);
      expect(background, findsOneWidget,
          reason: 'the embedded hub skipped its own background, which puts the '
              'cards straight onto the app mesh');

      // The measurable part: same origin, same size as the host bounds.
      expect(tester.getTopLeft(background), Offset.zero);
      expect(tester.getSize(background), const Size(1200, 2000));
    });

    testWidgets('the pushed hub does too', (tester) async {
      tester.view.physicalSize = const Size(1200, 2000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(await dockHost(const GamesHubScreen()));
      await tester.pump(const Duration(milliseconds: 400));

      expect(tester.getSize(find.byType(ArcadeBackground)),
          const Size(1200, 2000));
    });

    testWidgets('the scaffold under it is ink, not transparent', (tester) async {
      // Belt and braces: even if the background widget were ever removed, the
      // scaffold must not fall back to showing the mesh.
      await tester.pumpWidget(await dockHost(const GamesHubScreen(embedded: true)));
      await tester.pump(const Duration(milliseconds: 400));

      final scaffold = tester.widget<Scaffold>(
        find.descendant(
          of: find.byType(GamesHubScreen),
          matching: find.byType(Scaffold),
        ),
      );
      expect(scaffold.backgroundColor, GamesTheme.ink);
    });
  });

  group('the boundary with the app theme', () {
    test('nothing in the games feature imports the glass system', () {
      // The architectural half of this change: the palettes are only a clean split
      // if the games stop reaching for `GlassTheme` and `AppText` at all. Comments
      // may still discuss them — the ban is on imports.
      final offenders = <String>[];
      for (final directory in const [
        'lib/screens/games',
        'lib/widgets/games',
        'lib/models/games',
      ]) {
        for (final entity in Directory(directory).listSync(recursive: true)) {
          if (entity is! File || !entity.path.endsWith('.dart')) continue;
          for (final line in entity.readAsLinesSync()) {
            if (!line.startsWith('import ')) continue;
            if (line.contains('glass_theme.dart') ||
                line.contains('app_theme.dart') ||
                line.contains('glass_surface.dart') ||
                line.contains('mesh_background.dart')) {
              offenders.add('${entity.path}: $line');
            }
          }
        }
      }
      expect(offenders, isEmpty);
    });

    test('the models import no Flutter at all, restyle or not', () {
      // Unchanged by this work, and worth pinning while the neighbouring files were
      // being rewritten: the rules stay pure Dart.
      final offenders = <String>[];
      for (final entity in Directory('lib/models/games').listSync()) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        for (final line in entity.readAsLinesSync()) {
          if (line.startsWith('import') && line.contains('package:flutter')) {
            offenders.add('${entity.path}: $line');
          }
        }
      }
      expect(offenders, isEmpty);
    });
  });

  group('contrast, recomputed from the palettes themselves', () {
    test('2048 numerals clear the large-text bar on every tile', () {
      for (final entry in Game2048Palette.tiles.entries) {
        final ratio = contrast(Game2048Palette.tileInk, entry.value);
        expect(ratio, greaterThanOrEqualTo(3.0),
            reason: 'the ${entry.key} tile reads at '
                '${ratio.toStringAsFixed(2)}:1');
      }
      // And the dark super tile flips to the light ink.
      expect(
        contrast(Game2048Palette.tileInkOnDark, Game2048Palette.tileSuper),
        greaterThanOrEqualTo(4.5),
      );
    });

    test('2048 chrome clears AA for small text', () {
      expect(contrast(Game2048Palette.text, Game2048Palette.background),
          greaterThanOrEqualTo(4.5));
      expect(contrast(Game2048Palette.onBrown, Game2048Palette.brown),
          greaterThanOrEqualTo(4.5));
    });

    test('tic-tac-toe marks and text clear their bars', () {
      expect(contrast(TicTacToePalette.markX, TicTacToePalette.board),
          greaterThanOrEqualTo(3.0));
      expect(contrast(TicTacToePalette.markO, TicTacToePalette.board),
          greaterThanOrEqualTo(3.0));
      expect(contrast(TicTacToePalette.text, TicTacToePalette.background),
          greaterThanOrEqualTo(4.5));
      expect(contrast(TicTacToePalette.textMuted, TicTacToePalette.background),
          greaterThanOrEqualTo(4.5));
      expect(
        contrast(TicTacToePalette.toggleActiveText, TicTacToePalette.toggleActive),
        greaterThanOrEqualTo(4.5),
      );
    });

    test('the hub chrome clears AA on ink', () {
      expect(contrast(GamesTheme.textOnInk, GamesTheme.ink),
          greaterThanOrEqualTo(4.5));
      expect(contrast(GamesTheme.textMutedOnInk, GamesTheme.ink),
          greaterThanOrEqualTo(4.5));
      expect(contrast(GamesTheme.danger, GamesTheme.ink),
          greaterThanOrEqualTo(4.5));
    });

    test('every game card carries readable ink', () {
      // The three cards' pairings, as the hub builds them.
      expect(contrast(Game2048Palette.tileInk, Game2048Palette.tiles[2048]!),
          greaterThanOrEqualTo(4.5));
      expect(contrast(TicTacToePalette.text, TicTacToePalette.board),
          greaterThanOrEqualTo(4.5));
      expect(contrast(LudoPalette.text, LudoPalette.path),
          greaterThanOrEqualTo(4.5));
    });

    test('the Ludo token outline is what carries the yellow, as designed', () {
      // THE LOAD-BEARING ONE. Yellow on cream is unreadable and no yellow that
      // passes is still yellow, so the outline is the thing that defines a token's
      // shape. If someone ever "simplifies" it away, this fails and says why.
      final yellowOnPath =
          contrast(LudoPalette.seatYellow, LudoPalette.path);
      expect(yellowOnPath, lessThan(3.0),
          reason: 'if yellow ever clears 3:1 on its own, revisit the outline — '
              'but do not remove it on the strength of a different yellow');

      expect(contrast(LudoPalette.tokenOutline, LudoPalette.path),
          greaterThanOrEqualTo(4.5));
      expect(contrast(LudoPalette.tokenOutline, LudoPalette.seatYellow),
          greaterThanOrEqualTo(4.5));
    });

    test('Ludo board text and markings are legible', () {
      expect(contrast(LudoPalette.text, LudoPalette.background),
          greaterThanOrEqualTo(4.5));
      expect(contrast(LudoPalette.textMuted, LudoPalette.background),
          greaterThanOrEqualTo(4.5));
      expect(contrast(LudoPalette.marking, LudoPalette.path),
          greaterThanOrEqualTo(4.5));
      expect(contrast(LudoPalette.dicePip, LudoPalette.diceFace),
          greaterThanOrEqualTo(4.5));
    });

    test('the four seats are four distinct hues, not four shades', () {
      // Four-way distinguishability is the reason hue is structural here, so the
      // seats must not drift towards each other.
      for (var i = 0; i < LudoPalette.seats.length; i++) {
        for (var j = i + 1; j < LudoPalette.seats.length; j++) {
          final a = HSVColor.fromColor(LudoPalette.seats[i]).hue;
          final b = HSVColor.fromColor(LudoPalette.seats[j]).hue;
          final gap = (a - b).abs();
          final separation = gap > 180 ? 360 - gap : gap;
          expect(separation, greaterThan(30),
              reason: 'seats $i and $j are only ${separation.toStringAsFixed(0)}° '
                  'apart in hue');
        }
      }
    });
  });
}
