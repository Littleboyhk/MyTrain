import 'package:flutter/material.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';

import '../../models/tracking_state.dart';
import '../../theme/motion.dart';
import '../../utils/haptics.dart';
import 'rail_gap_row.dart';
import 'rail_station_row.dart';
import 'rail_track_layout.dart';

/// The journey drawn as a railway track, as a lazily built [SliverList].
///
/// Drops into the same `SliverPadding` slot the flat station timeline used, so
/// it still composes with the pinned header, hero card and section label in the
/// tracking screen's `CustomScrollView` (Requirement 8.5).
///
/// This widget takes a non-nullable [TrackingReady]: there is deliberately no
/// rendering path for loading, no-signal or unavailable states, so the track can
/// never appear with a train marker at a guessed position (Requirement 3.6).
class RailTrackTimelineSliver extends StatefulWidget {
  const RailTrackTimelineSliver({
    super.key,
    required this.state,
    this.scrollController,
    this.trainOffsetNotifier,
  });

  final TrackingReady state;

  /// The enclosing scroll view's controller.
  ///
  /// Used only to tell whether a scroll is in flight: a background poll that
  /// lands mid-gesture repositions the marker without gliding, so an 800ms
  /// animation never runs underneath the user's finger.
  final ScrollController? scrollController;

  /// Publishes where the train marker sits, so the screen can scroll to it and
  /// offer a way back to it. Null when there is no marker.
  ///
  /// The published value is the marker's offset in the enclosing scroll view's
  /// own coordinate space — the layout model's track-space `trainOffset` plus
  /// this sliver's `precedingScrollExtent`. Track space alone would be unusable
  /// to the screen, which has a pinned header, a hero card and a section label
  /// above the track and no way to measure them.
  final ValueNotifier<double?>? trainOffsetNotifier;

  @override
  State<RailTrackTimelineSliver> createState() =>
      _RailTrackTimelineSliverState();
}

class _RailTrackTimelineSliverState extends State<RailTrackTimelineSliver>
    with TickerProviderStateMixin {
  /// Toggle keys — the index of the significant station a run sits below — of
  /// every collapsed run the user has opened. Set by tapping that station (or
  /// the invisible empty track of the collapsed gap below it).
  final Set<int> _expandedGaps = <int>{};

  /// Gaps currently playing a smooth accordion collapse before removing from
  /// [_expandedGaps].
  final Set<int> _collapsingGaps = <int>{};

  /// Active reveal/fold animation controllers keyed by owning station index.
  final Map<int, AnimationController> _gapControllers =
      <int, AnimationController>{};

  late RailTrackLayout _layout;

  /// Display rows — a straight mirror of the layout's rows. Nothing is injected
  /// any more: an expanded run is emitted by the layout as its revealed station
  /// rows, and folding it back is done by re-tapping the significant station
  /// rather than by an injected "hide N stations" control.
  List<RailItem> _rows = const <RailItem>[];

  /// Track-space offset of each display row, straight from the layout model.
  List<double> _tops = const <double>[];

  late final AnimationController _markerCtl;

  /// Marker position in track space (pixels from the top of the track). Null
  /// when no marker is drawn at all.
  Animation<double>? _markerAnim;

  /// `fromIndex + segmentProgress` at the last retarget. The marker glides only
  /// when this changes — a layout change moves it without animating.
  double? _markerIndexPos;

  /// Scroll extent of everything above this sliver, captured from the sliver's
  /// own constraints. Constant in practice: the pinned header contributes its
  /// max extent regardless of how far it has collapsed.
  double _precedingExtent = 0;

  @override
  void initState() {
    super.initState();
    _markerCtl =
        AnimationController(vsync: this, duration: Motion.trainGlide);
    _rebuild(animateMarker: false);
  }

  @override
  void didUpdateWidget(covariant RailTrackTimelineSliver old) {
    super.didUpdateWidget(old);
    _rebuild(animateMarker: true);
  }

  @override
  void dispose() {
    for (final ctl in _gapControllers.values) {
      ctl.dispose();
    }
    _gapControllers.clear();
    _markerCtl.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Layout
  // ---------------------------------------------------------------------------

  void _rebuild({required bool animateMarker}) {
    final state = widget.state;

    _layout = RailTrackLayout.build(
      state: state,
      expandedGaps: _expandedGaps,
      // state.live, NOT a hardcoded true. The offline branch of the tracking
      // controller reports `fromIndex: 0` as a DEFAULT rather than an
      // observation, so a marker drawn from it is an invented position sitting on
      // the origin. This was `showMarker: true`, which is why `train marker is
      // absent when the journey is not live` failed and why the seam tests had to
      // carve out a marker footprint from fixtures that asked for no marker.
      showMarker: state.live,
    );

    _buildDisplayRows();

    // Consumes segmentProgress rather than assuming zero: when the controller
    // starts supplying a real fraction the marker moves along the segment with
    // no change here.
    final indexPos = state.fromIndex + state.position.segmentProgress;
    final moved = indexPos != _markerIndexPos;
    _markerIndexPos = indexPos;

    _retargetMarker(_layout.trainOffset, animate: animateMarker && moved);

    // Deferred to after the frame: this runs from initState and
    // didUpdateWidget, both inside the parent's build phase, and notifying a
    // listener there would mark the screen dirty mid-build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _publishTrainOffset();
    });
  }

  void _publishTrainOffset() {
    final notifier = widget.trainOffsetNotifier;
    if (notifier == null) return;
    final offset = _layout.trainOffset;
    notifier.value = offset == null ? null : _precedingExtent + offset;
  }

  void _buildDisplayRows() {
    // A straight mirror of the layout model — every row rendered at exactly the
    // height and offset the model computed, nothing injected. An expanded run is
    // already present in the model as its revealed station rows; the collapse
    // control that used to be injected here (the "hide N stations" pill) is gone.
    // Removing that injection also removes the old 44px offset drift, because
    // there is no longer a row whose rendered height the model did not account
    // for.
    final rows = <RailItem>[];
    final tops = <double>[];
    for (var i = 0; i < _layout.items.length; i++) {
      rows.add(_layout.items[i]);
      tops.add(_layout.offsetOfItem(i));
    }
    _rows = rows;
    _tops = tops;
  }

  /// Reveal or collapse the local run keyed by [gapAfter] smoothly — tapping an
  /// open main station glides its revealed local stops shut before restoring the
  /// collapsed gap stretch.
  void _toggleRun(int gapAfter) {
    Haptics.selection();
    final isOpen =
        _expandedGaps.contains(gapAfter) && !_collapsingGaps.contains(gapAfter);
    if (isOpen) {
      setState(() {
        _collapsingGaps.add(gapAfter);
        final ctl = _gapControllers.putIfAbsent(
          gapAfter,
          () => _createGapController(gapAfter, initialValue: 1.0),
        );
        ctl.reverse();
      });
      return;
    }

    setState(() {
      _collapsingGaps.remove(gapAfter);
      _expandedGaps.add(gapAfter);
      final ctl = _gapControllers.putIfAbsent(
        gapAfter,
        () => _createGapController(gapAfter, initialValue: 0.0),
      );
      ctl.forward();
      // The rows moved but the train did not, so the marker is repositioned
      // without a glide.
      _rebuild(animateMarker: false);
    });
  }

  AnimationController _createGapController(
    int gapAfter, {
    required double initialValue,
  }) {
    final ctl = AnimationController(
      vsync: this,
      value: initialValue,
      duration: const Duration(milliseconds: 300),
      reverseDuration: const Duration(milliseconds: 240),
    );
    ctl.addStatusListener((status) {
      if (!mounted) return;
      if (status == AnimationStatus.completed &&
          !_collapsingGaps.contains(gapAfter)) {
        setState(() {
          final removed = _gapControllers.remove(gapAfter);
          if (removed != null) {
            WidgetsBinding.instance.addPostFrameCallback((_) => removed.dispose());
          }
        });
      } else if (status == AnimationStatus.dismissed &&
          _collapsingGaps.contains(gapAfter)) {
        setState(() {
          _collapsingGaps.remove(gapAfter);
          _expandedGaps.remove(gapAfter);
          final removed = _gapControllers.remove(gapAfter);
          if (removed != null) {
            WidgetsBinding.instance.addPostFrameCallback((_) => removed.dispose());
          }
          _rebuild(animateMarker: false);
        });
      }
    });
    return ctl;
  }

  // ---------------------------------------------------------------------------
  // Marker
  // ---------------------------------------------------------------------------

  bool get _scrollInFlight {
    final c = widget.scrollController;
    if (c == null || !c.hasClients) return false;
    return c.position.isScrollingNotifier.value;
  }

  void _retargetMarker(double? target, {required bool animate}) {
    if (target == null) {
      _markerCtl.stop();
      _markerAnim = null;
      return;
    }

    final from = _markerAnim?.value;
    if (from == null ||
        !animate ||
        (from - target).abs() < 0.5 ||
        _scrollInFlight) {
      _markerCtl.stop();
      _markerAnim = AlwaysStoppedAnimation<double>(target);
      return;
    }

    // Glides from wherever it currently is, so an interrupted animation does not
    // snap back before setting off again.
    _markerAnim = Tween<double>(begin: from, end: target)
        .animate(CurvedAnimation(parent: _markerCtl, curve: Motion.glide));
    _markerCtl.forward(from: 0);
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final trainNumber = state.journey.trainNumber;
    final delayMinutes = state.position.delayMinutes;
    final markerStation = state.fromStation.name;
    final arrived = state.isArrived;

    // Only here can the sliver learn what sits above it in the scroll view,
    // which is what turns a track-space marker offset into one the screen can
    // scroll to. Cached rather than acted on directly — this runs during layout.
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final preceding = constraints.precedingScrollExtent;
        if (preceding.isFinite && preceding != _precedingExtent) {
          _precedingExtent = preceding;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _publishTrainOffset();
          });
        }
        return _list(
          trainNumber: trainNumber,
          delayMinutes: delayMinutes,
          markerStation: markerStation,
          arrived: arrived,
        );
      },
    );
  }

  Widget _list({
    required String trainNumber,
    required int delayMinutes,
    required String markerStation,
    required bool arrived,
  }) {
    return SliverList(
      delegate: SliverChildBuilderDelegate(
        // NO PER-ROW REPAINT BOUNDARIES, AND THIS IS LOAD-BEARING.
        //
        // SliverChildBuilderDelegate adds one by default. That puts every row in
        // its OWN compositing layer, and the rail is only continuous because each
        // row's bar slice overlaps its neighbour's by RailTrackPainter.seamBleed —
        // an overlap that only works if both slices land in the same raster at the
        // same sub-pixel phase. Separate layers are rasterised independently and
        // composited at an offset the engine may round, and a rounding of a single
        // pixel cancels a one-pixel overlap exactly, reopening the seam. Whether
        // it rounds depends on the renderer, the device pixel ratio and the
        // current scroll phase, which is why the break was intermittent and why it
        // survived a fix that measured clean under the test rasteriser.
        //
        // Painting all rows into one layer removes the variable entirely: the
        // overlap is then a plain same-layer overdraw of identical opaque colour.
        //
        // The cost this normally buys back is repaint isolation, which matters
        // here for exactly one thing — the train marker's PulseRing animates
        // forever. That is given its own RepaintBoundary in RailStationRow instead,
        // so the perpetual animation still does not repaint the list.
        addRepaintBoundaries: false,
        (context, position) {
          final item = _rows[position];

          final Widget child = switch (item) {
            // minHeight, not a fixed SizedBox: the row must OCCUPY the height the
            // model allocated it — that allocation is the proportional distance
            // spacing, and for a long time nothing rendered it, so every row
            // collapsed to its ~47px content and the whole distance-spacing model
            // was invisible (and every scroll offset was ~2.5x too large). It
            // still has to be free to grow past that when its detail card opens.
            RailStationItem() => ConstrainedBox(
                constraints: BoxConstraints(minHeight: item.height),
                child: RailStationRow(
                  // Keyed by code so a row's expansion survives a live rebuild,
                  // and so no other row's expansion is disturbed.
                  key: ValueKey(item.station.code),
                  item: item,
                  rowTop: _tops[position],
                  trainNumber: trainNumber,
                  delayMinutes: delayMinutes,
                  markerOffset: _markerAnim,
                  markerStationName: markerStation,
                  markerArrived: arrived,
                  // A significant station with a collapsed run after it toggles
                  // that run on tap; localsExpanded says which way it is.
                  hiddenAfterCount: item.hiddenAfterCount,
                  hiddenArePassThrough: item.hiddenArePassThrough,
                  localsExpanded: _expandedGaps.contains(item.stationIndex) &&
                      !_collapsingGaps.contains(item.stationIndex),
                  onToggleLocals: () => _toggleRun(item.stationIndex),
                ),
              ),
            RailGapItem() => _gapRow(
                item,
                _tops[position],
                markerStation: markerStation,
                arrived: arrived,
              ),
            RailDayDividerItem() => RailDayDividerRow(
                key: ValueKey('day-${item.dayNumber}'),
                dayNumber: item.dayNumber,
                segmentState: item.segmentState,
                rowTop: _tops[position],
                height: item.height,
                // Every row type gets the marker: ownership is by its bottom
                // edge, so a train mid-segment across midnight lands here.
                markerOffset: _markerAnim,
                markerStationName: markerStation,
                markerArrived: arrived,
              ),
          };

          final gapOwner =
              item is RailStationItem ? item.revealedByGapAfter : null;
          if (gapOwner != null) {
            final gapCtl = _gapControllers[gapOwner];
            final anim = gapCtl ?? const AlwaysStoppedAnimation<double>(1.0);
            return AnimatedBuilder(
              animation: anim,
              builder: (context, inner) {
                if (anim.value >= 0.999) return inner!;
                final raw = anim.value.clamp(0.0, 1.0);
                final isClosing = _collapsingGaps.contains(gapOwner);
                final t = isClosing
                    ? Curves.easeInCubic.transform(raw)
                    : Curves.easeOutCubic.transform(raw);
                return ClipRect(
                  child: Align(
                    alignment: Alignment.topCenter,
                    heightFactor: t.clamp(0.001, 1.0),
                    child: Opacity(
                      opacity: t.clamp(0.0, 1.0),
                      child: inner,
                    ),
                  ),
                );
              },
              child: child,
            );
          }

          return AnimationConfiguration.staggeredList(
            position: position,
            duration: Motion.listItem,
            delay: Motion.listStagger,
            // FADE ONLY — NO SlideAnimation HERE.
            //
            // This used to be a SlideAnimation(verticalOffset: 26) wrapping a
            // FadeInAnimation. Every row paints its own slice of the track bar and
            // continuity depends on adjacent slices meeting, so translating a row
            // translates its slice: a row mid-animation sat up to 26px away from
            // where the rail expected it, leaving an open break in the track.
            //
            // And it was not a one-off cost at first paint. flutter_staggered_
            // animations drives these from an AnimationController created in the
            // child's State, and a SliverChildBuilderDelegate builds rows on
            // demand — so every row rebuilt a fresh State and replayed the slide
            // each time it scrolled back into view. The rail visibly came apart at
            // essentially every station while scrolling, which is what this fixes.
            //
            // The fade stays: opacity does not move a slice, and the 1px
            // RailTrackPainter.seamBleed overlap is the same opaque colour on both
            // sides of a join, so a partially faded row still reads as continuous.
            child: FadeInAnimation(curve: Motion.standard, child: child),
          );
        },
        childCount: _rows.length,
      ),
    );
  }

  Widget _gapRow(
    RailGapItem item,
    double rowTop, {
    required String markerStation,
    required bool arrived,
  }) {
    // A RailGapItem is only ever emitted for a COLLAPSED run — an expanded run is
    // rendered as its revealed station rows — so this is always the inert stretch
    // of track, carrying the proportional distance the hidden run spans. The
    // station row above owns the toggle; this row takes no input at all.
    //
    // It does, however, draw the train when the marker's bottom edge lands in it,
    // which happens constantly: the station the train just left is force-revealed
    // out of a run and the remainder of that run is this row, directly below.
    return RailGapRow(
      key: ValueKey('gap-${item.gapAfter}'),
      segmentState: item.segmentState,
      rowTop: rowTop,
      height: item.height,
      markerOffset: _markerAnim,
      markerStationName: markerStation,
      markerArrived: arrived,
    );
  }
}
