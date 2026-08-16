/// The games section's own look, deliberately NOT the app's Liquid Glass.
///
/// WHY THIS FILE EXISTS AT ALL. Everything else in My Train is one visual system:
/// translucent surfaces over a mesh, violet-to-indigo accents, theme-resolved
/// neutrals — see `glass_theme.dart`. The games are the one part of the app that is
/// not the app. They are three games people already know by sight, and dressing
/// 2048 in the same violet glass as a live-tracking card makes it read as a widget
/// inside a train app rather than as 2048. So the Games section gets its own
/// identity: each game wears its own classic colours, and the hub reads as an
/// arcade rather than as another glass screen.
///
/// This is an INTENTIONAL BREAK, not drift. It is kept in its own file, referenced
/// only from `screens/games/` and `widgets/games/`, and it deliberately does not
/// implement [ThemeExtension] — which brings us to the decision worth arguing with:
///
/// THESE PALETTES ARE FIXED, NOT THEME-RESOLVED. [GlassTheme] has a light and a
/// dark resolution of every token because the surrounding app follows the system
/// brightness. These do not: 2048's board is warm cream in both, a Ludo board is
/// bright in both. A physical board does not have a dark mode, and inventing one
/// would put us straight back to a "themed" 2048, which is the thing this change
/// exists to undo. The consequence is real and should be a deliberate choice: the
/// app's light/dark switch will no longer change how the games look.
///
/// CONTRAST IS NOT DECORATIVE HERE. The original 2048 palette fails WCAG badly —
/// its own numerals sit at roughly 1.8:1 on the mid-orange tiles — so the fills are
/// authentic while the INK is not: one dark warm ink is used across the whole ramp,
/// which holds every tile at 3.5:1 or better, and most well past 4.5:1. Each ratio
/// quoted below was computed from the actual hex values, and the numerals these
/// apply to are large and bold (the 3:1 WCAG AA large-text bar), not body text.
library;

import 'package:flutter/material.dart';

// ===========================================================================
// Shared chrome: the hub, and anything framing a game.
// ===========================================================================

/// The arcade the three games sit in.
///
/// Flat, opaque, and hard-edged on purpose: no [BackdropFilter], no glow, no
/// gradient mesh. The whole point is that stepping into Games feels like stepping
/// somewhere else in the app.
class GamesTheme {
  const GamesTheme._();

  /// Deep arcade ink. Near-black but blue-shifted, so it reads as a chosen colour
  /// rather than as the app's true-black glass backdrop.
  static const Color ink = Color(0xFF14161C);

  /// One step up, for panels sitting on [ink].
  static const Color panel = Color(0xFF1D2027);

  /// Two steps up, for a row inside a panel.
  static const Color panelRaised = Color(0xFF262A33);

  /// Hairlines and dividers.
  static const Color line = Color(0xFF333845);

  /// Primary text on [ink] — 18.1:1.
  static const Color textOnInk = Color(0xFFFFFFFF);

  /// Secondary text and section headers on [ink] — 5.9:1.
  static const Color textMutedOnInk = Color(0xFF8A93A5);

  /// The chunky offset block under a card, in place of a soft shadow. An arcade
  /// cabinet has edges, not blur.
  static const Color cardShadow = Color(0xFF0A0B0F);

  /// Destructive text (the "reset records" affordance) — 6.5:1 on [ink].
  static const Color danger = Color(0xFFFF6B5E);

  /// How far a card's solid shadow block is offset.
  static const double cardLift = 4;

  static const double cardRadius = 18;
}

// ===========================================================================
// 2048 — Gabriele Cirulli's original palette.
// ===========================================================================

/// The classic 2048 look: warm cream page, taupe board, tiles climbing from light
/// tan through orange to gold.
///
/// THIS REVERSES AN EARLIER DECISION, and the old reasoning is worth keeping.
/// `tile_2048.dart` deliberately rejected these colours and walked the app's
/// violet/indigo accent ramp instead, so that 2048 would not be "the one warm thing
/// in a glass app". That was correct while the games were meant to belong to the
/// app's visual system. They are now meant not to, so the argument inverts: the
/// warm ramp is the point, and a player should recognise the board before reading a
/// single number.
class Game2048Palette {
  const Game2048Palette._();

  /// Page behind everything — the original's `#faf8ef`.
  static const Color background = Color(0xFFFAF8EF);

  /// The grid itself.
  static const Color board = Color(0xFFBBADA0);

  /// An empty well in the grid.
  static const Color emptyCell = Color(0xFFCDC1B4);

  /// Headings and body text on [background] — 4.7:1.
  static const Color text = Color(0xFF776E65);

  /// Numerals, on every tile up to 2048.
  ///
  /// NOT THE ORIGINAL'S CHOICE, and this is the one deliberate deviation in the
  /// palette. The original prints dark brown on the two lightest tiles and switches
  /// to white from the 8 upwards, which lands at about 1.8:1 on `#f2b179` — a
  /// number worth failing a design review over. One deep warm ink across the whole
  /// ramp keeps the classic look and never drops below 3.5:1.
  static const Color tileInk = Color(0xFF3E3A33);

  /// Numerals on [tileSuper], where the tile itself is dark — 10.6:1.
  static const Color tileInkOnDark = Color(0xFFF9F6F2);

  /// The one deep brown, used for both the score boxes and the buttons.
  ///
  /// THE ORIGINAL'S TWO BROWNS COLLAPSED INTO ONE, on contrast grounds. It uses
  /// `#bbada0` behind the score (white on it is 1.75:1) and `#8f7a66` for buttons
  /// (3.79:1 — under AA for a 14px label, which is what these are). This single
  /// deepened brown carries white at 5.2:1 and still reads as the same warm taupe
  /// family as the board.
  static const Color brown = Color(0xFF7C6A58);

  /// Text on [brown] — 5.2:1.
  static const Color onBrown = Color(0xFFFFFFFF);

  /// The win overlay's wash, as in the original.
  static const Color winOverlay = Color(0xCCEDC22E);

  /// Everything past 2048, where the ramp stops climbing and goes dark instead —
  /// so a 4096 does not loop back to looking like a 2.
  static const Color tileSuper = Color(0xFF3C3A32);

  /// Tile fills by value, exactly as the original game.
  ///
  /// Contrast against [tileInk], computed: 2 at 9.0:1, 4 at 8.7:1, 8 at 6.1:1,
  /// 16 at 5.0:1, 32 at 4.3:1, 64 at 3.5:1, and 128 through 2048 between 6.7:1
  /// and 7.4:1. The 64 tile is the worst on the ramp and the only one relying on
  /// the large-text bar.
  static const Map<int, Color> tiles = {
    2: Color(0xFFEEE4DA),
    4: Color(0xFFEDE0C8),
    8: Color(0xFFF2B179),
    16: Color(0xFFF59563),
    32: Color(0xFFF67C5F),
    64: Color(0xFFF65E3B),
    128: Color(0xFFEDCF72),
    256: Color(0xFFEDCC61),
    512: Color(0xFFEDC850),
    1024: Color(0xFFEDC53F),
    2048: Color(0xFFEDC22E),
  };

  /// The fill for [value]; [tileSuper] once the ramp runs out.
  static Color tileFill(int value) {
    if (value <= 0) return emptyCell;
    return tiles[value] ?? tileSuper;
  }

  /// The numeral colour for [value] — dark on the ramp, light on the dark tile.
  static Color inkFor(int value) =>
      tiles.containsKey(value) ? tileInk : tileInkOnDark;
}

// ===========================================================================
// Tic-Tac-Toe — pen on paper.
// ===========================================================================

/// A crisp classic board: paper-white, heavy ink rules, one strong colour each for
/// X and O.
///
/// The two marks are coloured rather than both black for the same reason the
/// original grid test asserts a winning line: at a glance, a player has to see
/// whose row it is. Red and blue are the pairing every paper-and-pen version
/// converges on.
class TicTacToePalette {
  const TicTacToePalette._();

  /// The page — a warm off-white rather than pure white, so the board card can be
  /// pure white and still read as a separate sheet.
  static const Color background = Color(0xFFF4F4F2);

  /// The board itself.
  static const Color board = Color(0xFFFFFFFF);

  /// The board's edge.
  static const Color boardEdge = Color(0xFFE1E1DC);

  /// The four grid rules. Heavy and near-black — a classic board is drawn, not
  /// hairlined.
  static const Color rule = Color(0xFF1F2933);

  /// Text on [background] — 13.4:1.
  static const Color text = Color(0xFF1F2933);

  /// Secondary text — 4.5:1 on [background].
  static const Color textMuted = Color(0xFF667085);

  /// X — 5.0:1 on [board].
  static const Color markX = Color(0xFFD7263D);

  /// O — 5.5:1 on [board].
  static const Color markO = Color(0xFF0B6FA4);

  /// The pill behind the selected mode.
  static const Color toggleActive = Color(0xFF1F2933);
  static const Color toggleActiveText = Color(0xFFFFFFFF);
  static const Color toggleTrack = Color(0xFFE7E7E3);
}

// ===========================================================================
// Ludo — a real board.
// ===========================================================================

/// Bright, saturated, and unmistakably a Ludo board: four primary quadrants, a
/// near-white path, dark ink markings.
///
/// This is where the change matters most. The Phase 1 board took its seat colours
/// from [GlassTheme]'s status tokens, which are tuned to sit quietly inside a glass
/// card — a muted board that happens to have four colours. A Ludo board is the
/// opposite of quiet.
class LudoPalette {
  const LudoPalette._();

  /// The page around the board — a warm board-edge cream.
  static const Color background = Color(0xFFEFE7D6);

  /// Path squares.
  static const Color path = Color(0xFFFFFDF7);

  /// Grid lines between path squares.
  static const Color pathLine = Color(0xFFC9BBA0);

  /// Text on [background] — 10.7:1.
  static const Color text = Color(0xFF33302A);

  /// Secondary text — 4.6:1 on [background].
  static const Color textMuted = Color(0xFF6E675A);

  /// Board markings: the safe-square stars, and the outline around the centre.
  /// 10.0:1 on [path].
  static const Color marking = Color(0xFF4A4034);

  /// The four seats, in [LudoSeat] order: red, green, yellow, blue.
  ///
  /// Contrast on [path], computed: red 4.2:1, green 3.0:1, blue 4.9:1, yellow
  /// 1.6:1. Yellow cannot be fixed by choosing a different yellow — a yellow that
  /// passes on cream is no longer yellow — so every token carries
  /// [tokenOutline] and every yard is filled, which is what actually defines the
  /// shape. That outline is an accessibility requirement, not a style choice: it
  /// reads 14.8:1 against the path and 9.1:1 against the yellow it encloses.
  static const Color seatRed = Color(0xFFE23B2E);
  static const Color seatGreen = Color(0xFF2FA84F);
  static const Color seatYellow = Color(0xFFF5C316);
  static const Color seatBlue = Color(0xFF1F6FD0);

  static const List<Color> seats = [seatRed, seatGreen, seatYellow, seatBlue];

  /// Drawn around every token so its shape survives on a same-coloured square and
  /// so the yellow tokens are visible on cream at all.
  static const Color tokenOutline = Color(0xFF2A2620);

  /// The specular highlight on a token, which is what makes it read as a rounded
  /// piece rather than a flat dot.
  static const Color tokenSheen = Color(0x59FFFFFF);

  /// A yard's inner wells, and the ring around them.
  static const Color yardWell = Color(0xFFFFFDF7);

  /// The die.
  static const Color diceFace = Color(0xFFFFFFFF);
  static const Color diceEdge = Color(0xFFCFC6B4);
  static const Color dicePip = Color(0xFF23282D);

  /// Fill alpha for a seat that is not in this game — the board still shows four
  /// quadrants, but nobody is sitting there.
  static const double idleSeatOpacity = 0.22;
}

// ===========================================================================
// Chess — classic arcade wood & ivory board.
// ===========================================================================

/// Warm wood, cream tiles, and high-contrast inking.
class ChessPalette {
  const ChessPalette._();

  /// The page around the board — a warm cream wood-border tone.
  static const Color background = Color(0xFFEAE4D6);

  /// Light squares — ivory / cream.
  static const Color boardLight = Color(0xFFFFFDF7);

  /// Dark squares — warm walnut / tan.
  static const Color boardDark = Color(0xFFB8A488);

  /// Board outer rim and coordinate labels.
  static const Color boardBorder = Color(0xFF383127);

  /// Primary text on [background].
  static const Color text = Color(0xFF2A2620);

  /// Secondary muted text.
  static const Color textMuted = Color(0xFF6E665A);

  /// White pieces.
  static const Color pieceWhite = Color(0xFFFFFFFF);
  static const Color pieceWhiteOutline = Color(0xFF2A2620);

  /// Black / dark ink pieces.
  static const Color pieceBlack = Color(0xFF24201B);
  static const Color pieceBlackOutline = Color(0xFFF7F4EC);

  /// Selected piece square highlight — arcade gold.
  static const Color squareSelected = Color(0xFFF5C316);

  /// Previous move source and destination tint.
  static const Color squarePrevious = Color(0x66D4C39E);

  /// Legal move target indicator dot.
  static const Color squareLegalDot = Color(0xFF3E362A);

  /// Capture target indicator ring.
  static const Color squareCapture = Color(0xFFD7263D);

  /// In-check warning glow.
  static const Color squareCheck = Color(0xFFE23B2E);
}

// ===========================================================================
// Type
// ===========================================================================

/// Games typography.
///
/// SHAPED LIKE [AppText] BUT WITH ITS OWN COLOURS, because those tokens bake in
/// `AppColors` neutrals that belong to the glass system — using them here means a
/// `copyWith(color:)` at every single call site, which is exactly how a palette
/// leaks back in.
///
/// NO NEW FONT, DELIBERATELY. A chunky rounded face would suit an arcade, and
/// `google_fonts` is already a dependency — but it resolves families over the
/// network on first use, and this is the one feature in the app whose entire
/// premise is working in a dead zone. So games type is the app's own family at
/// games weights and tracking: heavier, tighter, more numeral-led.
class GamesText {
  const GamesText._();

  /// A game's own title, and the hub's.
  static const TextStyle display = TextStyle(
    fontSize: 26,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.6,
    height: 1.05,
  );

  static const TextStyle title = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.2,
  );

  /// Scores, tile values, dice-adjacent counts.
  static const TextStyle numeral = TextStyle(
    fontSize: 28,
    fontWeight: FontWeight.w800,
    letterSpacing: -1.0,
    height: 1.0,
  );

  static const TextStyle body = TextStyle(
    fontSize: 13.5,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.1,
    height: 1.35,
  );

  /// Section headers and micro-labels — uppercase, widely tracked.
  static const TextStyle overline = TextStyle(
    fontSize: 10.5,
    fontWeight: FontWeight.w800,
    letterSpacing: 1.8,
  );

  /// Button and pill text.
  static const TextStyle action = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w800,
    letterSpacing: 0.2,
  );
}
