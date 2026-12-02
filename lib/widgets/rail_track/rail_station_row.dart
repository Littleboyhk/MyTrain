import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/destination_alarm_service.dart';
import '../../data/station_culinary_service.dart';
import '../../data/train_platform_provider.dart';
import '../../models/station.dart';
import '../../models/station_live_status.dart';
import '../../models/tracking_state.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import '../../theme/glass_theme.dart';
import '../../theme/motion.dart';
import '../../utils/formatters.dart';
import '../../utils/haptics.dart';
import '../glass_container.dart';
import '../platform_vote_dialog.dart';
import 'rail_track_layout.dart';
import 'rail_track_painter.dart';
import 'train_marker.dart';

/// One station on the track, laid out as three columns.
///
///     scheduled arr        │●│  Station Name            scheduled dep
///     actual arr (colour)  │ │  412 km  Platform 3      actual dep (colour)
///
/// The side columns carry the timing story: scheduled on top in a neutral
/// colour, and beneath it the observed time in red when the train was at least
/// [kDelayThresholdMinutes] late, green otherwise. That is why the track bar in
/// the centre gutter is a single flat colour — it does not have to express
/// progress. See design.md section 2.
///
/// WHEN THE ACTUAL ROW IS WITHHELD. Only stations RailKit reports as `passed` or
/// `current` get a coloured actual row. For anything still ahead of the train the
/// row is omitted entirely rather than filled with an estimate, because RailKit
/// publishes no example of an upcoming stoppage and so the meaning of its
/// `actual` field before arrival is undocumented — it could be an ETA, an echo of
/// the scheduled time, or empty. Painting a station green on that basis would be
/// inventing an observation. The existing projected-time caption still covers
/// upcoming stations when a train-level delay is known.
class RailStationRow extends ConsumerStatefulWidget {
  const RailStationRow({
    super.key,
    required this.item,
    required this.rowTop,
    required this.trainNumber,
    required this.delayMinutes,
    this.markerOffset,
    this.markerStationName = '',
    this.markerArrived = false,
    this.hiddenAfterCount = 0,
    this.hiddenArePassThrough = false,
    this.localsExpanded = false,
    this.onToggleLocals,
  });

  final RailStationItem item;

  /// Distance from the top of the track to this row, from
  /// [RailTrackLayout.offsetOfItem]. Lets the row decide on its own whether it
  /// holds the train marker, which is what keeps the list lazily buildable.
  final double rowTop;

  /// Needed for the platform lookup, which is keyed by train + station.
  final String trainNumber;

  /// The single train-level delay figure, used for the projected time on
  /// upcoming stations where no observed actual exists.
  final int delayMinutes;

  /// Animated marker position in track space (pixels from the top of the track).
  /// Null when no marker should be drawn.
  final Animation<double>? markerOffset;

  final String markerStationName;
  final bool markerArrived;

  /// How many collapsible stations sit in the run immediately after this one.
  /// Non-zero only for a significant station that owns a hidden run; drives the
  /// "+N" cue and makes this row's tap toggle that run instead of its own card.
  final int hiddenAfterCount;

  /// Whether that run is stations the train passes without stopping, rather than
  /// brief halts. Only affects the spoken label — see [_localsSpeech] — because
  /// the visual distinction is already carried by the revealed rows' tint.
  final bool hiddenArePassThrough;

  /// Whether this station's hidden run is currently revealed. Only meaningful
  /// when [hiddenAfterCount] > 0; rotates the chevron and flips the tap intent
  /// from "show" to "hide".
  final bool localsExpanded;

  /// Toggles this station's hidden run. The parent owns that state (and its
  /// haptics/rebuild), because revealing the run inserts rows the parent builds.
  final VoidCallback? onToggleLocals;

  @override
  ConsumerState<RailStationRow> createState() => _RailStationRowState();
}

class _RailStationRowState extends ConsumerState<RailStationRow> {
  /// Per-row and independent, so expanding one station never collapses another.
  /// Survives live rebuilds because the sliver keys rows by station code.
  bool _expanded = false;

  static const double _dotBox = 28;

  /// Vertical centre of a pass-through row's dot, measured from the row top.
  ///
  /// NOW SHARED WITH THE LAYOUT MODEL — see [RailMetrics.minorPipCenterY] for why
  /// it had to move: the train marker anchors on this value too, and while it was
  /// private here the model anchored on [RailMetrics.pipCenterY] instead.
  static const double _minorPipCenterY = RailMetrics.minorPipCenterY;

  /// Where this row's dot sits, measured from the row top.
  double get _pipCenterY =>
      _isGapOrLocal ? _minorPipCenterY : RailMetrics.pipCenterY;

  /// Fill marking a station the train passes without stopping.
  ///
  /// DELIBERATELY STRONG, AND THE EDGE IT CREATES IS ACCEPTED. These were briefly
  /// a ~4% overlay to remove the visible seam where a tinted row meets an untinted
  /// one. That was reversed on purpose: scanning a long route, the band is what
  /// lets you see at a glance which stations are skipped, and a 4% wash was too
  /// faint to do that job. The seam is now a known, accepted tradeoff rather than a
  /// bug — do not "fix" it back to a low-contrast wash without changing
  /// `pass-through rows read as clearly distinct from stops` in
  /// rail_track_seam_test.dart, which now asserts a MINIMUM step.
  ///
  /// The dark value is the original. The light value is NOT: the original
  /// `0xFFDFE6ED` measured only 14 levels away from the light aurora mesh
  /// (`0xFFECEAFB`), so on light it barely registered while dark measured 72.
  /// Darkened into the same blue-grey family as `railBar` to bring it to 41, which
  /// puts both themes clearly above the threshold where a band reads as a band.
  ///
  /// STILL OPAQUE, STILL BEHIND THE RAIL. An opaque fill is exactly what used to
  /// cut the rail in half, so the ordering in [build] is load-bearing: this paints
  /// as a `Positioned.fill` *underneath* the gutter, never as an ancestor of it.
  static const Color _passTintDark = Color(0xFF2D3C48);
  static const Color _passTintLight = Color(0xFFC3CEDB);

  /// How far the row tint overruns the bottom of its row, so consecutive tinted
  /// rows overlap instead of abutting. See the [build] comment on the tint's
  /// [Positioned] for why an opaque fill needs this.
  ///
  /// THIS IS ONLY CORRECT WHILE THE TINT IS OPAQUE. An overlap of opaque paint is
  /// invisible; an overlap of a TRANSLUCENT wash applies it twice and doubles its
  /// alpha, which is a visible band in its own right. Verified: pairing the old ~4%
  /// overlay with this bleed fails `no hairline between consecutive tints` in both
  /// themes at every pixel ratio. If the tint ever goes translucent again, set this
  /// to zero in the same change.
  static const double _tintSeamBleed = 1.0;

  Station get _s => widget.item.station;
  StationLiveStatus? get _live => _s.live;
  bool get _isCurrent => widget.item.progress == StationProgress.current;
  bool get _isPassed => widget.item.progress == StationProgress.passed;
  bool get _isGapOrLocal => _s.isPassThrough;

  bool get _hasActiveAlarm {
    final alarm = ref.watch(destinationAlarmProvider);
    return alarm.state == DestinationAlarmState.armed &&
        alarm.stationCode == _s.code;
  }

  /// True when this station owns a collapsed run of local stops.
  bool get _hasLocals => widget.hiddenAfterCount > 0;

  /// True when the detail card would actually hold something: a platform lookup
  /// (platform unknown), a halt duration, or a note. Arrival and departure no
  /// longer count — those live in the side time columns — so a plain station
  /// with a known platform and no halt or note has an empty card and is not
  /// worth expanding.
  bool get _hasDetails =>
      (_staticPlatform == null && !_s.isPassThrough) ||
      _haltLabel != null ||
      _s.note != null;

  /// Whether tapping this row does anything at all.
  bool get _tappable => _hasLocals || _hasDetails;

  /// A station that owns a hidden run toggles that run on tap; otherwise the tap
  /// opens this station's own detail card — but only when that card has content
  /// (see [_hasDetails]). A run-owning station deliberately does *not* open its
  /// card, and one tap doing one thing keeps the gesture honest (design.md
  /// section 6.2).
  void _handleTap() {
    if (_hasLocals) {
      // The parent owns the run's expand state and does its own haptics/rebuild.
      widget.onToggleLocals?.call();
      return;
    }
    if (!_hasDetails) return; // nothing extra to show — no empty card
    Haptics.selection();
    setState(() => _expanded = !_expanded);
  }

  String get _localsSpeech {
    if (!_hasLocals) return '';
    final n = widget.hiddenAfterCount;
    final plural = n == 1 ? 'station' : 'stations';

    // TWO WORDINGS, BECAUSE THE TWO RUNS ARE DIFFERENT THINGS. A pass-through run
    // is stations the train goes past; a RailKit-only run is stations it briefly
    // stops at. The tint already draws that distinction on screen, and RailGapRow
    // used to speak it ("passes 3 stations, expand to show them on the track") —
    // but that row is inert now, so this label is the only channel left. Calling a
    // run of pass-through points "local stations" would be plainly wrong.
    if (widget.hiddenArePassThrough) {
      return widget.localsExpanded
          ? ', showing $n $plural the train passes, tap to hide'
          : ', passes $n $plural without stopping, tap to show';
    }
    return widget.localsExpanded
        ? ', showing $n local $plural, tap to hide'
        : ', $n local $plural hidden, tap to show';
  }

  @override
  Widget build(BuildContext context) {
    // A Stack — NOT IntrinsicHeight — so the gutter stretches to whatever height
    // the content currently has. Carried over from the widget this replaced: the
    // expand animation changes the real height every frame, and an intrinsic
    // measurement cannot see a value mid-flight, which overflowed the row by
    // exactly the height of the detail block on collapse.
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final rowBg = _isGapOrLocal
        ? (isDark ? _passTintDark : _passTintLight)
        : Colors.transparent;

    final body = Stack(
      clipBehavior: Clip.none,
      children: [
        // THE ROW TINT IS A SIBLING BEHIND THE RAIL, NOT AN ANCESTOR OF IT.
        //
        // This used to be an AnimatedContainer wrapping the whole row, carrying
        // `color: rowBg` AND `padding: symmetric(vertical: 1)`, with the gutter
        // Positioned inside it. Two things went wrong on every pass-through row,
        // and both apply whenever rowBg is opaque, which it is again:
        //
        //   1. The gutter inherited the padding, so the bar slice was inset 1px
        //      at the top and bottom while rowBg painted across the row's full
        //      height — a 1px stripe of background straight through the rail at
        //      both edges of every "Passes" row.
        //   2. Rows paint in sliver index order, so that same rowBg also painted
        //      over the previous row's RailTrackPainter.seamBleed, taking out the
        //      one overlap that hides the fractional-height join.
        //
        // Result: a visible break above and below every non-stop station. Keeping
        // the tint as a Positioned.fill *behind* the gutter fixes both — the bar
        // now spans y=0..height of the real row box and is painted after (on top
        // of) the tint, so nothing can interrupt it.
        //
        // rowBg is fully opaque again (see [_passTintDark]), so case 2 is live once
        // more and this ordering is the only thing holding the rail together on a
        // tinted row. The rail must never be composited underneath anything the row
        // paints.
        //
        // Do not reintroduce padding on this row: any vertical inset here insets
        // the bar and breaks the rail again, and a HORIZONTAL one puts back the
        // untinted strips down the outside of the row that
        // [RailMetrics.trackInsetLeft] documents. Space the content with the
        // Padding below instead.
        Positioned(
          // FULL BLEED, AND IT ONLY WORKS BECAUSE THE ROW IS FULL WIDTH.
          //
          // left/right 0 is the row's own box, so the tint is exactly as wide as
          // the row — which is the screen, now the horizontal inset lives inside
          // the row rather than in a SliverPadding above it. See
          // [RailMetrics.trackInsetLeft] for the strips that inset used to leave.
          left: 0,
          right: 0,
          top: 0,
          // ONE PIXEL OF BLEED, DOWNWARD ONLY — the same trick as
          // RailTrackPainter.seamBleed, and needed for the same reason.
          //
          // Row heights carry the proportional distance spacing, so they are
          // fractional. Two opaque bands abutting on a fractional boundary each
          // antialias against the background over the shared device pixel, and two
          // partial coverages do not composite back to full: the boundary pixel
          // ends up under-covered and reads as a thin stripe. Measured at 18 levels
          // on dark and 10 on light, at every internal boundary of a run of
          // pass-through rows — a line through the middle of the block, which is a
          // different artifact from the accepted step at a stop/pass boundary.
          //
          // Bleeding one whole logical pixel puts the join inside solid paint. Safe
          // because the overlap is the same opaque colour on both sides, and a
          // no-op on stop rows, where rowBg is transparent.
          //
          // DOWNWARD ONLY, DELIBERATELY. Sliver children paint in index order, so a
          // downward bleed lands on a row that has not painted yet and cannot cover
          // anything. An upward bleed would paint over the previous row's already
          // drawn content.
          bottom: -_tintSeamBleed,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOutCubic,
            color: rowBg,
          ),
        ),
        Positioned(
          left: RailMetrics.gutterLeft(context),
          top: 0,
          bottom: 0,
          width: RailMetrics.gutterWidth,
          child: _gutter(),
        ),
        Padding(
          // The horizontal inset the host's SliverPadding used to apply. It lives
          // here so the row box — and therefore the tint above — reaches the
          // screen edges; see [RailMetrics.trackInsetLeft].
          //
          // 5, not 4, on top: absorbs the 1px of outer padding this row used to
          // have, so the text sits exactly where it did before.
          padding: EdgeInsets.only(
            left: RailMetrics.trackInsetLeft,
            right: RailMetrics.trackInsetRight,
            top: _isGapOrLocal ? 5.0 : 6.0,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: RailMetrics.timeColWidth(context),
                child: _timeColumn(context, isArrival: true),
              ),
              const SizedBox(width: RailMetrics.gutterWidth),
              Expanded(child: _centre(context)),
              SizedBox(
                width: RailMetrics.timeColWidth(context),
                child: _timeColumn(context, isArrival: false),
              ),
            ],
          ),
        ),
      ],
    );

    // THE WHOLE ROW IS THE TRIGGER, NOT JUST THE CENTRE COLUMN.
    //
    // This wrapper used to sit inside [_centre], so only the name/subtitle block
    // was tappable: the two time columns, the gutter, and — because the content
    // Row is `crossAxisAlignment: start` — the tall empty stretch below the
    // content on a proportionally-spaced row all missed. Out here the whole row
    // box is the target, which matters more than it used to: expanding a collapsed
    // run is this row's job alone now, because the run's own stretch of track is
    // inert (see [RailGapRow]).
    //
    // Opaque, so the parts of the row that paint nothing still take the tap. The
    // platform pill inside the subtitle keeps its own GestureDetector and still
    // wins, because hit testing resolves the deepest recognizer first — `the
    // platform pill still wins over the row gesture` covers that.
    //
    // The semantics node moved out with the gesture, so the announced button and
    // the real target are the same rectangle. One consequence: the time columns
    // sit inside this container now rather than beside it, so a screen reader
    // reads the row's label before them.
    return Semantics(
      container: true,
      button: _tappable,
      label: '${Fmt.stationTitle(_s.name)}, $_stateWord'
          '${_delaySpeech()}$_localsSpeech',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _tappable ? _handleTap : null,
        child: body,
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Gutter: the station dot and the train marker
  // ---------------------------------------------------------------------------

  Widget _gutter() {
    final item = widget.item;
    // No track above the origin, none past the terminus — the bar stops at the
    // dot rather than running off the end of the route.
    final startY = item.isFirst ? RailMetrics.pipCenterY : 0.0;
    final endY = item.isLast ? RailMetrics.pipCenterY : null;

    return _gutterStack(startY: startY, endY: endY);
  }

  Widget _gutterStack({
    required double startY,
    required double? endY,
  }) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: RailTrackPaint(
            startY: startY,
            endY: endY,
            rowTop: widget.rowTop,
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: _pipCenterY - _dotBox / 2,
          height: _dotBox,
          child: Center(child: RailStationDot(minor: widget.item.minor)),
        ),
        // Decides for itself whether this row owns the marker, and animates
        // without rebuilding the bar or the dot. The identical slot sits in
        // RailGapRow and RailDayDividerRow, because ownership is by the marker's
        // bottom edge and therefore routinely lands on one of them.
        TrainMarkerSlot(
          offset: widget.markerOffset,
          rowTop: widget.rowTop,
          rowHeight: widget.item.height,
          stationName: widget.markerStationName,
          arrived: widget.markerArrived,
          isTrackStart: widget.item.isFirst,
          isTrackEnd: widget.item.isLast,
        ),
        if (_hasActiveAlarm)
          Positioned(
            left: -8,
            right: -8,
            top: _pipCenterY - 14,
            height: 28,
            child: Center(
              child: Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: const Color(0xFF0284C7),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF0284C7).withValues(alpha: 0.50),
                      blurRadius: 8,
                      spreadRadius: 1,
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.notifications_active_rounded,
                  size: 13,
                  color: Colors.white,
                ),
              ),
            ),
          ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Side columns: scheduled over actual
  // ---------------------------------------------------------------------------

  Widget _timeColumn(BuildContext context, {required bool isArrival}) {
    final g = context.glass;
    final leg = isArrival ? _live?.arrival : _live?.departure;
    final observed = _live?.canShowActual ?? false;

    // Origin has no arrival: show "Start" over "---".
    final isStartEndpoint = isArrival &&
        (widget.item.isFirst || (leg?.isTerminusSentinel ?? false));

    // Terminus has no departure: show "End" over "---".
    final isEndEndpoint = !isArrival &&
        (widget.item.isLast || (leg?.isTerminusSentinel ?? false));

    if (isStartEndpoint) {
      return Padding(
        padding: const EdgeInsets.only(top: 2, right: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Start',
              maxLines: 1,
              softWrap: false,
              style: AppText.label.copyWith(
                color: _isPassed ? g.textSecondary : g.textPrimary,
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 1),
            Text(
              '---',
              maxLines: 1,
              softWrap: false,
              style: AppText.label.copyWith(
                color: g.textMuted,
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    }

    if (isEndEndpoint) {
      return Padding(
        padding: const EdgeInsets.only(top: 2, left: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'End',
              maxLines: 1,
              softWrap: false,
              style: AppText.label.copyWith(
                color: _isPassed ? g.textSecondary : g.textPrimary,
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 1),
            Text(
              '---',
              maxLines: 1,
              softWrap: false,
              style: AppText.label.copyWith(
                color: g.textMuted,
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    }

    // Scheduled comes from the route (RailRadar/RailKit static), which is always
    // present, and falls back to RailKit's live copy if the route lacks it.
    final scheduled =
        (isArrival ? _s.scheduledArrival : _s.scheduledDeparture) ??
            leg?.scheduled;

    if (scheduled == null) return const SizedBox.shrink();

    final second = _secondLine(context, leg, observed, scheduled, isArrival);

    return Padding(
      padding: EdgeInsets.only(
        top: 3,
        left: isArrival ? 0 : 8,
        right: isArrival ? 8 : 0,
      ),
      child: Column(
        crossAxisAlignment:
            isArrival ? CrossAxisAlignment.start : CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            Fmt.hhmm(scheduled),
            // One line, always. A wrapped '4:38 / AM' was the most visible
            // symptom of the fixed-width time column on a narrow phone, and it
            // also silently broke the row-height contract by growing the column.
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.visible,
            style: AppText.label.copyWith(
              color: _isPassed ? g.textSecondary : g.textPrimary,
              fontSize: 11.0,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (second != null) ...[
            const SizedBox(height: 2),
            // Last-resort guard: the column width already grows with the text
            // scale, but a long localised string must shrink rather than overflow.
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment:
                  isArrival ? Alignment.centerLeft : Alignment.centerRight,
              child: second,
            ),
          ],
        ],
      ),
    );
  }

  /// The lower line of a time column: an observed actual where one exists, else a
  /// clearly-captioned projection, else nothing.
  Widget? _secondLine(
    BuildContext context,
    StationLegStatus? leg,
    bool observed,
    DateTime? scheduled,
    bool isArrival,
  ) {
    // 1. Observed actual — the only case that earns a green/red verdict.
    //
    // hasObservedActual, not hasActual: RailKit puts a `*` on an estimate and
    // echoes the scheduled time as the "actual" for a station the train has not
    // reached, including the origin of a train yet to depart, which it reports as
    // `current`. Those stay silent rather than rendering a green confirmation.
    if (observed && leg != null && leg.hasObservedActual) {
      final verdict = verdictFor(leg, actualObserved: true);
      final colour = switch (verdict) {
        TimingVerdict.delayed => AppColors.delayed,
        TimingVerdict.onTime => AppColors.onTime,
        TimingVerdict.unknown => context.glass.textMuted,
      };
      return Text(
        Fmt.hhmm(leg.actual!),
        maxLines: 1,
        softWrap: false,
        style: AppText.label.copyWith(
          color: colour,
          fontSize: 11.0,
          fontWeight: FontWeight.w700,
        ),
      );
    }

    // 2. Nothing observed and nothing ahead to project — stay silent.
    if (scheduled == null) return null;
    if (widget.item.progress != StationProgress.upcoming) return null;
    if (widget.delayMinutes <= 0) return null;

    // 3. Upcoming station with a known train-level delay: a projection, labelled
    // as such and only ever red. Never green — an estimate cannot certify that a
    // future station will be on time.
    final projected = scheduled.add(Duration(minutes: widget.delayMinutes));
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!isArrival) ...[
          _projLabel(context),
          const SizedBox(width: 2),
        ],
        Text(
          Fmt.hhmm(projected),
          maxLines: 1,
          softWrap: false,
          style: AppText.label.copyWith(
            color: AppColors.delayed,
            fontSize: 11.0,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (isArrival) ...[
          const SizedBox(width: 2),
          _projLabel(context),
        ],
      ],
    );
  }

  /// Marks a value as an estimate. Never reads "actual" or "expected".
  Widget _projLabel(BuildContext context) => Text(
        '~',
        style: AppText.label.copyWith(
          color: AppColors.delayed.withValues(alpha: 0.8),
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
        ),
      );

  // ---------------------------------------------------------------------------
  // Centre column
  // ---------------------------------------------------------------------------

  Widget _centre(BuildContext context) {
    final g = context.glass;
    final nameStyle = _isGapOrLocal
        ? AppText.stationName.copyWith(
            fontSize: 13.5,
            fontWeight: FontWeight.w500,
            color: g.textSecondary,
          )
        : _isCurrent
            ? AppText.stationName
                .copyWith(fontSize: 16.5, fontWeight: FontWeight.w700)
            : AppText.stationName.copyWith(
                fontSize: 15.5,
                color: _isPassed ? g.textSecondary : g.textPrimary,
              );

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                // Title Case, not the feed's raw SHOUTING. Also materially
                // narrower, which is what stops the ellipsis on a small phone.
                Fmt.stationTitle(_s.name),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: nameStyle,
              ),
            ),
            // "+N" cue: interactive pill showing how many local stops sit
            // folded after this main station, flipping cleanly when open.
            if (_hasLocals)
              AnimatedContainer(
                duration: Motion.expand,
                curve: Motion.emphasized,
                margin: const EdgeInsets.only(left: 6),
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: widget.localsExpanded
                      ? GlassTheme.accentViolet.withValues(alpha: 0.20)
                      : g.fill.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: widget.localsExpanded
                        ? GlassTheme.accentViolet.withValues(alpha: 0.55)
                        : g.border.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '+${widget.hiddenAfterCount}',
                      style: AppText.label.copyWith(
                        color: widget.localsExpanded
                            ? (g.isDark
                                ? const Color(0xFFC4B5FD)
                                : GlassTheme.accentIndigo)
                            : g.textSecondary,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 2),
                    AnimatedRotation(
                      turns: widget.localsExpanded ? 0.5 : 0,
                      duration: Motion.expand,
                      curve: Motion.emphasized,
                      child: Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 16,
                        color: widget.localsExpanded
                            ? (g.isDark
                                ? const Color(0xFFC4B5FD)
                                : GlassTheme.accentIndigo)
                            : g.textMuted,
                      ),
                    ),
                  ],
                ),
              )
            // Plain detail card chevron when there are no locals to reveal.
            else if (_tappable)
              AnimatedRotation(
                turns: _expanded ? 0.5 : 0,
                duration: Motion.expand,
                curve: Motion.emphasized,
                child: Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 18,
                  color: g.textMuted,
                ),
              ),
          ],
        ),
        SizedBox(height: _isGapOrLocal ? 1 : 5),
        _subtitle(context),
        AnimatedSize(
          duration: Motion.expand,
          curve: Motion.emphasized,
          alignment: Alignment.topCenter,
          child: _expanded
              ? _details(context)
              : const SizedBox(width: double.infinity, height: 0),
        ),
      ],
    );

    // Layout only. The tap target and the semantics node live on the row — see
    // [build] — so that the time columns and the empty stretch below this content
    // belong to the same target.
    return Padding(
      padding: const EdgeInsets.only(left: 4, right: 4, bottom: 2),
      child: content,
    );
  }

  String get _stateWord => switch (widget.item.progress) {
        StationProgress.passed => 'passed',
        StationProgress.current => 'current station',
        StationProgress.upcoming => 'upcoming',
      };

  /// Speaks the delay, so the red/green colour is never the only carrier of it
  /// (Requirement 11.5).
  String _delaySpeech() {
    final live = _live;
    if (live == null || !live.canShowActual) return '';
    var judged = false;
    for (final leg in [live.arrival, live.departure]) {
      final v = verdictFor(leg, actualObserved: true);
      if (v != TimingVerdict.unknown) judged = true;
      if (v == TimingVerdict.delayed) {
        final mins = leg.delayMinutes ?? leg.delayMinutesFromLabel;
        return mins == null ? ', delayed' : ', $mins minutes late';
      }
    }
    // SILENCE WHEN NOTHING WAS JUDGED. This used to fall through to "on time" for
    // any station the train had reached, which now includes ones whose only actual
    // is a starred RailKit estimate — announcing a punctuality that was never
    // observed. The colour stays neutral in that case, so the speech must too.
    return judged ? ', on time' : '';
  }

  /// Distance, platform, and the pass/halt qualifier.
  ///
  /// A [Wrap] rather than a [Row]: at large text scales these fragments stop
  /// fitting on one line, and wrapping beats clipping.
  Widget _subtitle(BuildContext context) {
    final g = context.glass;
    final muted = AppText.label.copyWith(color: g.textMuted, fontSize: 12);

    final platform = _staticPlatform;
    final food = StationCulinaryService.getFoodForStation(_s.code);
    final haltMin = _s.haltMinutes ?? 0;
    final isLongHalt = haltMin >= 10;

    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 3,
      children: [
        Text('${Fmt.km(_s.distanceFromOriginKm)} km', style: muted),
        if (!_s.isPassThrough && platform != null)
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: _platformWithEdit(context, platform, muted),
          ),
        if (_isGapOrLocal)
          Text(
            'Passes',
            style: AppText.label.copyWith(
              color: const Color(0xFFFBBF24),
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        if (isLongHalt)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: GlassTheme.accentViolet.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              '⏱️ $haltMin min halt',
              style: AppText.label.copyWith(color: GlassTheme.accentViolet, fontSize: 11, fontWeight: FontWeight.w700),
            ),
          ),
        if (food != null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: AppColors.onTime.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              '${food.emoji} ${food.foodName}',
              style: AppText.label.copyWith(color: AppColors.onTime, fontSize: 11, fontWeight: FontWeight.w700),
            ),
          ),
      ],
    );
  }

  /// Platform from the route, or live if RailKit reported a different one.
  /// Null when unknown — the expanded detail then offers the lookup.
  String? get _staticPlatform {
    final live = _live?.platform?.trim();
    if (live != null && live.isNotEmpty && live != '0' && live != '—') {
      return live;
    }
    final p = _s.platform.trim();
    if (p.isEmpty || p == '0' || p == '—') return null;
    return p;
  }

  /// Platform label with bordered number pill and edit pencil icon.
  /// Tapping opens the crowdsource "Is Platform X correct?" dialog.
  Widget _platformWithEdit(
    BuildContext context,
    String platform,
    TextStyle muted,
  ) {
    final g = context.glass;

    return GestureDetector(
      onTap: () {
        Haptics.tap();
        showPlatformVoteDialog(
          context: context,
          ref: ref,
          trainNumber: widget.trainNumber,
          stationCode: _s.code,
          platform: platform,
        );
      },
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Platform ', style: muted),
          // Number + pencil icon together inside a small bordered pill.
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: g.textMuted.withValues(alpha: 0.5),
                width: 1,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  platform,
                  style: muted.copyWith(
                    fontWeight: FontWeight.w700,
                    color: g.textPrimary,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.edit_outlined,
                  size: 11,
                  color: g.textSecondary,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Expanded detail
  // ---------------------------------------------------------------------------

  Widget _details(BuildContext context) {
    final g = context.glass;

    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 4),
      child: GlassContainer(
        radius: 16,
        blurSigma: 14,
        strong: true,
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // Arrival and Departure pills were removed: those times already sit
            // in the left and right time columns of this row, so repeating them
            // in the card was pure duplication. The card now carries only what
            // is *not* already on the row — a platform lookup when unknown, the
            // halt duration, and any note.
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (_staticPlatform == null && !_s.isPassThrough)
                  _platformPill(context),
                if (_haltLabel != null)
                  _infoPill(context, Icons.timer_outlined, 'Halt', _haltLabel!),
              ],
            ),
            if (widget.item.isFirst) ...[
              const SizedBox(height: 10),
              Text(
                'Find your way to the station',
                style: AppText.label.copyWith(
                  color: g.textSecondary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                decoration: BoxDecoration(
                  color: g.isDark
                      ? Colors.white.withValues(alpha: 0.08)
                      : Colors.black.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: g.border.withValues(alpha: 0.25),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 18,
                      height: 18,
                      decoration: const BoxDecoration(
                        color: Color(0xFFEA4335),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.location_on,
                        size: 12,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'Get directions',
                      style: TextStyle(
                        color: Color(0xFF60A5FA),
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (_s.note != null) ...[
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline_rounded,
                      size: 15, color: g.textSecondary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _s.note!,
                      style: AppText.label.copyWith(
                        color: g.textSecondary,
                        fontSize: 12.5,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  String? get _haltLabel {
    final h = _s.haltMinutes;
    if (h == null || h <= 0) return null;
    return '$h min';
  }

  /// The platform pill, with the quota-aware fallback lookup.
  ///
  /// QUOTA: [stationPlatformProvider] is a lazy `FutureProvider.family`, so not
  /// watching it means no request is made. This method only runs from
  /// [_details], which only exists while the row is expanded — so nothing is
  /// fetched on render, and nothing for a collapsed row. `trainInfo` is cached
  /// server-side for 24h and by Riverpod for the session, so the ceiling is one
  /// request per train.
  Widget _platformPill(BuildContext context) {
    final pf = ref.watch(stationPlatformProvider(PlatformQuery(
      trainNumber: widget.trainNumber,
      stationCode: _s.code,
    )));

    return pf.when(
      loading: () =>
          _infoPill(context, Icons.tram_rounded, 'Platform', null, busy: true),
      // The provider returns null instead of throwing, so a failure and an
      // unknown platform land on the same honest treatment. No error state.
      error: (_, _) =>
          _infoPill(context, Icons.tram_rounded, 'Platform', 'Platform TBA'),
      data: (value) {
        final v = value?.trim() ?? '';
        return _infoPill(context, Icons.tram_rounded, 'Platform',
            v.isEmpty ? 'Platform TBA' : 'PF $v');
      },
    );
  }

  Widget _infoPill(
    BuildContext context,
    IconData icon,
    String label,
    String? value, {
    bool busy = false,
  }) {
    final g = context.glass;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: g.fill,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: g.border.withValues(alpha: 0.22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: g.textSecondary),
          const SizedBox(width: 7),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label.toUpperCase(),
                style: TextStyle(
                  color: g.textMuted,
                  fontSize: 8.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.9,
                ),
              ),
              const SizedBox(height: 1),
              if (busy)
                SizedBox(
                  height: 14,
                  width: 30,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: SizedBox(
                      height: 11,
                      width: 11,
                      child: CircularProgressIndicator(
                        strokeWidth: 1.6,
                        color: g.textSecondary,
                      ),
                    ),
                  ),
                )
              else
                Text(
                  value ?? '',
                  style: TextStyle(
                    color: g.textPrimary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
