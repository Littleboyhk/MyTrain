import 'package:flutter/material.dart';

/// Every spacing and sizing number the search-result card uses, in one place,
/// for both the default and the compact density.
///
/// WHY THIS EXISTS RATHER THAN TERNARIES INLINE: the card had eleven hardcoded
/// paddings and gaps spread down a 90-line `build`. A density pass that edits
/// them in place produces a diff nobody can review and a layout nobody can
/// re-tune, because the relationship between the numbers is invisible. Reading
/// the two columns below tells you exactly what compact mode does.
///
/// DIMMING IS TEXT-ONLY. [text] returns a muted *foreground* colour and there is
/// deliberately no equivalent for fills or borders: a departed train stays a
/// fully drawn card with quiet text, not a greyed-out box. Wrapping the card in
/// an `Opacity` would have been one line and would also have faded the glass
/// surface, the platform chip's background and the origin/destination dots —
/// and it would have composed with the list's `FadeInAnimation`, so a departed
/// card would visibly double-fade on entry.
@immutable
class ResultCardStyle {
  const ResultCardStyle({required this.compact, required this.dim});

  /// The user opted into the tighter layout (Settings › Search results).
  final bool compact;

  /// This result's text should render muted — because it already departed, or
  /// because it doesn't run today. See `ResultDimState`.
  final bool dim;

  /// Alpha multiplier applied to text colours when [dim] is true.
  ///
  /// Multiplied into whatever alpha the theme token already carries rather than
  /// replacing it, so the three text tiers stay ordered: a dimmed
  /// `textSecondary` never comes out brighter than a dimmed `textPrimary`.
  static const double dimAlpha = 0.45;

  // --- Which rows exist at all ----------------------------------------------
  //
  // THIS IS WHERE THE DENSITY ACTUALLY COMES FROM, not the font sizes below.
  // The first pass at compact mode shrank every row and kept all of them, which
  // bought about 15% and left the card five rows tall. WIMT's card fits five or
  // six results in the same space because it has THREE content lines, so compact
  // mode drops whole rows rather than trimming each one.
  //
  // Nothing here deletes data: the duration and the route dots both survive on
  // the times line, and platform / live-GPS are still fetched and still shown on
  // the journey the card opens.

  /// The satellite route map (its own opt-in, Settings › Map view).
  ///
  /// Suppressed in compact mode even when the rider enabled it: at 130px it is
  /// taller than the three text rows combined, so honouring both settings at
  /// once would make "compact" the least compact layout in the app.
  bool get showRouteMap => !compact;

  /// Whether the times row is a single line.
  ///
  /// NOT "whether there is a progress bar" — both densities draw the green
  /// origin dot, the gradient track and the red destination dot. What differs is
  /// the duration: stacked above the track at the default density, which makes
  /// that row two lines tall, versus sitting on the track between two segments in
  /// compact mode, which makes it one. See [JourneyDurationBar].
  bool get inlineTimes => compact;
  /// The platform and live-GPS chip row.
  ///
  /// Off in compact mode. Folding "Platform 1" into the header was the other
  /// option and was rejected: the chip is quota-gated, so beyond the first two
  /// cards it reads "Platform TBA" until tapped, and its tap-to-load affordance
  /// cannot survive inside a card whose whole surface navigates away. Carrying
  /// it inline would have cost a row's width to usually say nothing.
  bool get showChipRow => !compact;

  /// Train name line count. One line in compact mode so a long name truncates
  /// instead of silently making the card 18px taller than its neighbours.
  int get nameMaxLines => compact ? 1 : 2;

  // --- Card box -------------------------------------------------------------
  /// Inner padding of the glass surface.
  double get cardPadding => compact ? 12 : 16;

  /// Gap below the card, i.e. the distance between two results.
  double get cardSpacing => compact ? 8 : 12;

  // --- Vertical rhythm inside the card --------------------------------------
  /// Number badge + type row → times row. Compact mode merges those two rows,
  /// so this is only used at the default density.
  double get gapAfterHeader => compact ? 6 : 10;

  /// Times row → train name.
  double get gapAfterTimes => compact ? 6 : 12;

  /// Train name → running-days row.
  double get gapAfterName => compact ? 6 : 12;

  /// Running-days row → platform / live chips. Unused in compact mode, which
  /// has no chip row.
  double get gapAfterDays => compact ? 8 : 12;

  /// Gap between the number badge and the inline times, compact mode only.
  double get badgeToTimesGap => 10;

  // --- Type scale -----------------------------------------------------------
  double get numberTagFontSize => compact ? 12 : 13;
  double get typeFontSize => compact ? 11 : 11.5;
  double get nameFontSize => compact ? 14 : 15;

  /// Line height for the train name. Tighter in compact mode, which is what
  /// actually buys the vertical space back on two-line names.
  double get nameHeight => compact ? 1.15 : 1.25;

  /// Mutes [base] when [dim] is set, preserving its relative alpha.
  Color text(Color base) =>
      dim ? base.withValues(alpha: base.a * dimAlpha) : base;

  @override
  bool operator ==(Object other) =>
      other is ResultCardStyle && other.compact == compact && other.dim == dim;

  @override
  int get hashCode => Object.hash(compact, dim);
}
