import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/coach_report_service.dart';
import '../data/sos_context.dart';
import '../data/train_platform_provider.dart';
import '../models/berth_bay.dart';
import '../models/coach_berth_layout.dart';
import '../models/coach_condition_report.dart';
import '../widgets/berth_layout.dart';
import '../models/coach_position.dart';
import '../theme/app_theme.dart';
import '../theme/glass_theme.dart';
import '../utils/formatters.dart';
import '../utils/haptics.dart';
import '../widgets/coach_grid.dart';
import '../widgets/coach_report_chips.dart';
import '../widgets/coach_report_sheet.dart';
import '../widgets/coach_type_icons.dart';
import '../widgets/glass_container.dart';
import '../widgets/icon_action_button.dart';
import '../widgets/illustrated_coach.dart';
import '../widgets/mesh_background.dart';

/// Generic rake order, shown ONLY when we have no composition for this train.
///
/// Lifted verbatim from the literal that used to be the entire Coach Position
/// feature. It is an illustration of how Indian rakes are typically ordered — not
/// a statement about any particular train — and the UI must never dress it up as
/// one. See [_NoDataBody].
const String kTypicalRakeOrder =
    'Engine → SLR → GS → S1–S8 → B1–B4 → A1 → GS → SLR';

/// Title-cases a train name while leaving railway initialisms alone.
///
/// SCOPED TO THIS SCREEN ON PURPOSE. [Fmt.stationTitle] title-cases every word,
/// which is right for station names but turned `MUMBAI LTT EXPRESS` into
/// `Mumbai Ltt Express` in the header here — LTT is Lokmanya Tilak Terminus, not
/// a word. The same flaw affects `CSMT`, `NDLS`, `MGR`, `SMVT` and friends.
///
/// Deliberately NOT applied to the timeline in this pass: that casing has been
/// reviewed and has tests of its own, so changing it is a separate change with
/// its own review. Kept private here so it cannot spread by accident. If it holds
/// up, it should replace the rule inside [Fmt.stationTitle] rather than live on
/// as a second one.
///
/// Rule: an all-caps token of four letters or fewer containing no vowel is an
/// initialism and is preserved. `LTT`, `CSMT`, `NDLS`, `MGR`, `H` survive;
/// `MUMBAI` and `EXPRESS` get cased. A word already containing a lowercase letter
/// is left completely alone, as in [Fmt.stationTitle].
String _trainTitle(String raw) {
  if (raw.isEmpty) return raw;

  return raw.split(' ').map((word) {
    if (word.isEmpty) return word;
    if (word != word.toUpperCase()) return word;

    final letters = word.replaceAll(RegExp(r'[^A-Za-z]'), '');
    final looksLikeInitialism = letters.isNotEmpty &&
        letters.length <= 4 &&
        !RegExp(r'[AEIOU]').hasMatch(letters);
    if (looksLikeInitialism) return word;

    return word.replaceAllMapped(RegExp(r'[A-Za-z]+'), (m) {
      final s = m[0]!;
      return s[0].toUpperCase() + s.substring(1).toLowerCase();
    });
  }).join(' ');
}

/// The train's coach sequence, drawn as a wrapping grid of illustrated coaches.
///
/// A full screen rather than a sheet on purpose: a 21–23 coach grid plus header
/// plus disclaimer does not fit a comfortable sheet height, and the berth grid
/// that opens underneath a tapped coach needs the room.
///
/// Takes the raw string rather than a `Journey` so it can be exercised directly
/// with any sequence, including the degenerate ones.
class CoachPositionScreen extends ConsumerStatefulWidget {
  const CoachPositionScreen({
    super.key,
    required this.trainNumber,
    required this.trainName,
    this.coachPosition,
    this.initialCoach,
    this.initialBerth,
    this.journeyDate,
    this.stationName,
    this.stationCode,
  });

  final String trainNumber;
  final String trainName;

  /// Raw `train.coachPosition` from RailRadar. Null on the RailKit-only path, on
  /// the offline cache, and for trains with no published composition — all of
  /// which land on the no-data body.
  final String? coachPosition;

  /// Optional coach code to pre-select, e.g. "B1", "S4".
  final String? initialCoach;

  /// Optional berth number to highlight in berth diagram, e.g. 34.
  final int? initialBerth;

  /// `YYYY-MM-DD` for the run being viewed.
  ///
  /// OPTIONAL, AND THE CROWDSOURCED REPORTS FEATURE IS INERT WITHOUT IT. Reports
  /// are scoped to (train_number + journey_date) because the same train number is
  /// a different physical rake every day; with no date there is no honest way to
  /// decide which day's reports to show, so the badges, the chip list and the
  /// report button are all hidden rather than guessing at today.
  final String? journeyDate;

  /// The station this coach order is being read at — the next stop on the live
  /// path. Shown under the train name, and paired with [stationCode] to look up
  /// the platform.
  ///
  /// BOTH OPTIONAL, AND THE HEADER DEGRADES WITHOUT THEM. The PNR path opens this
  /// screen with no journey in hand, so it has no station to name; there the
  /// header shows the train line alone rather than inventing a stop.
  final String? stationName;

  /// Station code for the platform lookup, e.g. `TVC`. Without it no platform
  /// pill is drawn at all — see [_PlatformPill].
  final String? stationCode;


  @override
  ConsumerState<CoachPositionScreen> createState() =>
      _CoachPositionScreenState();
}

class _CoachPositionScreenState extends ConsumerState<CoachPositionScreen> {
  CoachPosition? _position;
  int? _selected;

  @override
  void initState() {
    super.initState();
    CoachPosition? pos = CoachPosition.parse(widget.coachPosition);
    if (pos == null) {
      pos = CoachPosition.synthetic(
        widget.initialCoach,
        trainNumber: widget.trainNumber,
        trainName: widget.trainName,
      );
    } else if (widget.initialCoach != null) {
      final target = widget.initialCoach!.trim().toUpperCase();
      final idx = pos.coaches.indexWhere(
        (c) => c.code.toUpperCase() == target || c.label.toUpperCase().contains(target),
      );
      if (idx == -1) {
        pos = CoachPosition.synthetic(
          widget.initialCoach,
          trainNumber: widget.trainNumber,
          trainName: widget.trainName,
        );
      }
    }
    _position = pos;

    if (widget.initialCoach != null && _position != null) {
      final target = widget.initialCoach!.trim().toUpperCase();
      final idx = _position!.coaches.indexWhere(
        (c) => c.code.toUpperCase() == target || c.label.toUpperCase().contains(target),
      );
      if (idx != -1) {
        _selected = idx;
      }
    }

    if (_selected == null && _position != null && _position!.coaches.isNotEmpty) {
      final firstCar = _position!.coaches.indexWhere(
        (c) => c.type != CoachType.engine && c.type != CoachType.powerCar,
      );
      if (firstCar != -1) _selected = firstCar;
    }
  }

  void _select(int index) {
    Haptics.selection();
    final next = _selected == index ? null : index;
    setState(() => _selected = next);

    // Publish the choice for the SOS sheet to pre-fill from.
    //
    // ONLY from this deliberate tap. initState also picks a coach — the first
    // non-engine car, purely so the grid opens on something — and that guess
    // must never reach an emergency message as if the passenger had told us
    // where they were sitting.
    final coaches = _position?.coaches;
    final code = (next != null && coaches != null && next < coaches.length)
        ? coaches[next].code
        : null;
    ref.read(sessionCoachProvider.notifier).set(code);
  }

  /// Which train-day's reports this screen shows, or null when it has no journey
  /// date and the reports feature stays inert.
  CoachReportKey? get _reportKey {
    final date = widget.journeyDate;
    if (date == null || date.isEmpty) return null;
    return CoachReportKey(trainNumber: widget.trainNumber, journeyDate: date);
  }

  /// Opens the report sheet, pre-filled with [coach] when one is selected.
  ///
  /// The sheet gets the whole rake so it can reuse the same numbered coach
  /// selector rather than building a second picker with its own idea of the
  /// composition.
  Future<void> _openReportSheet(CoachPosition pos, CoachInfo? coach) async {
    final key = _reportKey;
    if (key == null) return;
    Haptics.tap();

    final filed = await showCoachReportSheet(
      context,
      trainNumber: key.trainNumber,
      journeyDate: key.journeyDate,
      coaches: pos.coaches,
      initialCoach: coach?.code,
    );
    if (!filed || !mounted) return;

    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(
      const SnackBar(
        // Honest about what just happened: other passengers, not the railways.
        content: Text('Reported. Other passengers viewing this coach today '
            'will see it.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pos = _position;

    // Crowdsourced reports, or an empty map when this screen has no journey date
    // to scope them to. See the note on [CoachPositionScreen.journeyDate].
    final reportsByCoach = _reportKey == null
        ? const <String, CoachReportSummary>{}
        : ref.watch(coachReportsProvider(_reportKey!)).value ??
            const <String, CoachReportSummary>{};
    final selectedCoach =
        (pos != null && _selected != null) ? pos.coaches[_selected!] : null;
    final selectedSummary = selectedCoach == null
        ? null
        : reportsByCoach[selectedCoach.code.toUpperCase()];

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          const Positioned.fill(child: MeshBackground()),
          SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _header(context),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.only(bottom: 28),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (pos == null)
                          const _NoDataBody()
                        else ...[
                          // The rake card: train identity, then every coach in
                          // one wrapping grid. Primary element on the screen —
                          // the selected-coach detail below it is the RESPONSE
                          // to tapping in here, so it follows rather than leads.
                          _RakeCard(
                            trainNumber: widget.trainNumber,
                            trainName: _trainTitle(widget.trainName),
                            stationName: widget.stationName,
                            stationCode: widget.stationCode,
                            position: pos,
                            selectedIndex: _selected,
                            onSelect: _select,
                            reportCounts: {
                              for (final e in reportsByCoach.entries)
                                e.key: e.value.total,
                            },
                          ),
                          const SizedBox(height: 14),
                          _AccessibleSeatingRow(position: pos),
                          const SizedBox(height: 14),
                          _SelectedCoachHeader(
                            position: pos,
                            selectedIndex: _selected,
                            highlightBerth: widget.initialBerth,
                          ),
                          const SizedBox(height: 18),
                          // Crowdsourced reports for the SELECTED coach, at the
                          // top of its detail. Renders nothing when there are
                          // none, or when everything has aged out of
                          // kCoachReportWindow — no empty state, no tombstone.
                          if (selectedSummary != null) ...[
                            CoachReportChips(
                              summary: selectedSummary,
                              onReport: _reportKey == null
                                  ? null
                                  : () => _openReportSheet(pos, selectedCoach),
                            ),
                            const SizedBox(height: 14),
                          ] else if (_reportKey != null) ...[
                            // Nothing reported: a quiet way in, rather than the
                            // amber card advertising a problem that isn't there.
                            CoachReportAction(
                              coachCode: selectedCoach?.code,
                              onTap: () => _openReportSheet(pos, selectedCoach),
                            ),
                            const SizedBox(height: 14),
                          ],
                          // Tap-into-coach berth grid. Only appears once a coach
                          // is picked, and only draws for classes whose cycle
                          // tiles the coach on both builds — see
                          // [CoachBerthLayout.supported].
                          if (_selected != null)
                            _BerthSection(
                              coach: pos.coaches[_selected!],
                              trainName: widget.trainName,
                              highlightBerth: widget.initialBerth,
                            ),
                          if (_selected != null) const SizedBox(height: 18),
                          _AccuracyBanner(orientation: pos.orientation),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _header(BuildContext context) {
    final g = context.glass;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Row(
        children: [
          IconActionButton(
            icon: Icons.arrow_back_ios_new_rounded,
            iconSize: 18,
            background: false,
            onTap: () => Navigator.of(context).maybePop(),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Coach Position',
                  style: AppText.titleStrong
                      .copyWith(color: g.textPrimary, fontSize: 20),
                ),
                const SizedBox(height: 2),
                Text(
                  '${widget.trainNumber} · ${_trainTitle(widget.trainName)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.label
                      .copyWith(color: g.textMuted, fontSize: 12.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ===========================================================================
// Selected-coach header
// ===========================================================================

/// Shows the tapped coach's full label, e.g. `A2 · AC 2-Tier`.
///
/// With nothing selected it states the rake length instead, so the card never
/// collapses and the strip below never shifts vertically on the first tap.
class _SelectedCoachHeader extends StatelessWidget {
  const _SelectedCoachHeader({
    required this.position,
    this.selectedIndex,
    this.highlightBerth,
  });

  final CoachPosition position;
  final int? selectedIndex;
  final int? highlightBerth;

  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    final coach =
        selectedIndex == null ? null : position.coaches[selectedIndex!];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: GlassContainer(
        radius: 20,
        blurSigma: 22,
        strong: true,
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    coach == null
                        ? '${position.length} coaches'
                        : coach.fullLabel,
                    style: AppText.titleStrong
                        .copyWith(color: g.textPrimary, fontSize: 18),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _subtitle(coach),
                    style: AppText.label
                        .copyWith(color: g.textSecondary, fontSize: 12.5),
                  ),
                ],
              ),
            ),
            if (coach != null)
              // Tinted with the coach's own classification colour, not a fixed
              // accent, so the header visibly belongs to the coach you tapped.
              coachTypeIcon(
                coach.type,
                color: CoachPalette.accentFor(
                  CoachPalette.colorForCoach(coach),
                  dark: g.isDark,
                ),
                size: 32,
              ),
          ],
        ),
      ),
    );
  }

  String _subtitle(CoachInfo? coach) {
    if (coach == null) {
      return position.engineKnown
          ? 'Tap a coach for details · Platform exit: Left · FOB @ Engine'
          : 'Tap a coach for details';
    }
    if (coach.type == CoachType.engine) return 'Front of the train · Engine at FOB Main Entrance';
    final distanceMeters = coach.index * 24;
    final side = (coach.index % 2 == 0) ? 'Left' : 'Right';
    final baseText = position.engineKnown
        ? '${_ordinal(coach.index)} from the engine'
        : '${_ordinal(coach.index)} in the order shown';
    return '$baseText · ~$distanceMeters m from FOB · Platform $side';
  }

  static String _ordinal(int zeroBased) {
    final n = zeroBased + 1;
    final suffix = switch (n % 100) {
      11 || 12 || 13 => 'th',
      _ => switch (n % 10) { 1 => 'st', 2 => 'nd', 3 => 'rd', _ => 'th' },
    };
    return '$n$suffix';
  }
}

// ===========================================================================
// The rake card — header, then the wrapping coach grid
// ===========================================================================

// A LOCAL COACH PALETTE USED TO LIVE HERE and has been removed. Seven fill
// constants (`_utilityFill` … `_ac3EcoFill`), a `_fillFor` mapper and a
// `_kStripMaxTextScale` ceiling were all declared in this file while the actual
// fills came from [CoachPalette] — `_fillFor` just delegated to it. They
// described a saturated, dark-fill/white-label scheme that no longer ships, and
// the contrast caveat recorded alongside them (12.5px white labels at ~1.6:1 on
// the amber) is moot now that the code label sits under the car rather than
// inside it. [CoachPalette] in `illustrated_coach.dart` is the one colour source;
// its own comments carry the surviving rationale.

/// The card the whole rake is drawn in: identity header, then the coach grid.
///
/// Background is a near-white lavender wash rather than the app's usual glass:
/// the coaches are pale pastels and need a quiet, opaque surface to read against.
/// A blurred translucent surface put whatever was behind it — including the
/// aurora mesh's saturated blobs — directly underneath a #E8E9EC carriage.
class _RakeCard extends StatelessWidget {
  const _RakeCard({
    required this.trainNumber,
    required this.trainName,
    required this.position,
    required this.onSelect,
    this.stationName,
    this.stationCode,
    this.selectedIndex,
    this.reportCounts = const <String, int>{},
  });

  final String trainNumber;

  /// Already run through [_trainTitle] by the caller.
  final String trainName;

  final String? stationName;
  final String? stationCode;
  final CoachPosition position;
  final int? selectedIndex;
  final ValueChanged<int> onSelect;
  final Map<String, int> reportCounts;

  @override
  Widget build(BuildContext context) {
    final g = context.glass;

    // Light: the spec's #F7F5FA. Dark: a lifted slate, so the pastel carriages
    // still sit on a surface rather than floating on the mesh.
    final surface =
        g.isDark ? const Color(0xFF1B1E29) : const Color(0xFFF7F5FA);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: g.border),
        ),
        padding: const EdgeInsets.fromLTRB(14, 16, 14, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '$trainNumber | $trainName',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.titleStrong.copyWith(
                          color: g.textPrimary,
                          fontSize: 22,
                          height: 1.15,
                        ),
                      ),
                      if (stationName != null && stationName!.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          stationName!.toUpperCase(),
                          maxLines: 2,
                          style: AppText.label.copyWith(
                            color: g.textSecondary,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.4,
                            height: 1.2,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (stationCode != null && stationCode!.isNotEmpty) ...[
                  const SizedBox(width: 10),
                  _PlatformPill(
                    trainNumber: trainNumber,
                    stationCode: stationCode!,
                  ),
                ],
              ],
            ),
            const SizedBox(height: 18),
            CoachGrid(
              position: position,
              selectedIndex: selectedIndex,
              onSelect: onSelect,
              reportsByCoach: reportCounts,
            ),
          ],
        ),
      ),
    );
  }
}

/// `PF #5` when the platform is actually known, `PF TBA` when it is not.
///
/// NEVER FABRICATES A NUMBER. [stationPlatformProvider] returns null whenever the
/// platform genuinely isn't published, and a wrong platform sends someone to the
/// other end of a station — so the unknown case says so. Same treatment as the
/// pill on the live-tracking station rows, deliberately, so the two cannot drift
/// into disagreeing about the same stop.
class _PlatformPill extends ConsumerWidget {
  const _PlatformPill({required this.trainNumber, required this.stationCode});

  final String trainNumber;
  final String stationCode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final g = context.glass;
    final pf = ref.watch(stationPlatformProvider(
      PlatformQuery(trainNumber: trainNumber, stationCode: stationCode),
    ));

    final text = pf.when(
      loading: () => 'PF …',
      error: (_, _) => 'PF TBA',
      data: (v) => (v == null || v.isEmpty) ? 'PF TBA' : 'PF #$v',
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: GlassTheme.accentBlue.withValues(alpha: g.isDark ? 0.24 : 0.13),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: AppText.label.copyWith(
          color: g.isDark ? const Color(0xFF93C5FD) : const Color(0xFF1D4ED8),
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// Where the coach with accessible seating sits in the rake.
///
/// STATES THE POSITION, NOT A GUARANTEE. The `SLRD` code is recorded in the
/// legend at [CoachConfidence.likely] precisely because reading the trailing `D`
/// as Divyangjan is inference, not published fact — so this names where the SLRD
/// is and lets the surrounding disclaimer cover the rest. It must not promise a
/// confirmed accessible compartment to someone who needs one.
///
/// Renders nothing when the rake has no SLRD, rather than an empty state.
class _AccessibleSeatingRow extends StatelessWidget {
  const _AccessibleSeatingRow({required this.position});

  final CoachPosition position;

  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    final idx = position.coaches.indexWhere(
      (c) => c.code.toUpperCase() == 'SLRD',
    );
    if (idx == -1) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Row(
        children: [
          Icon(Icons.accessible_rounded, size: 17, color: g.textSecondary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Accessible seating coach (SLRD) usually at position ${idx + 1}',
              style: AppText.label
                  .copyWith(color: g.textSecondary, fontSize: 12.5),
            ),
          ),
        ],
      ),
    );
  }
}


// ===========================================================================
// Berth breakdown & Grid
// ===========================================================================

class _BerthSection extends StatelessWidget {
  const _BerthSection({
    required this.coach,
    required this.trainName,
    this.highlightBerth,
  });

  final CoachInfo coach;
  final String trainName;
  final int? highlightBerth;

  @override
  Widget build(BuildContext context) {
    final layout = CoachBerthLayout.tryBuild(coach: coach, trainName: trainName);
    return layout == null
        ? _NoStandardLayout(coach: coach)
        : _BerthGrid(
            coach: coach,
            layout: layout,
            highlightBerth: highlightBerth,
          );
  }
}

class _NoStandardLayout extends StatelessWidget {
  const _NoStandardLayout({required this.coach});

  final CoachInfo coach;

  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    final dark = g.isDark;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: GlassContainer(
        radius: 16,
        blurSigma: 18,
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: dark
                ? Colors.black.withValues(alpha: 0.55)
                : Colors.white.withValues(alpha: 0.78),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: dark
                  ? Colors.white.withValues(alpha: 0.28)
                  : const Color(0xFF1E1B4B).withValues(alpha: 0.18),
              width: 1,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(2),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline_rounded,
                    size: 17, color: g.textSecondary),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'No berth layout for ${coach.label}',
                        style: AppText.label.copyWith(
                          color: g.textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        'Berth numbering for this class cannot be worked out '
                        'without guessing, so nothing is drawn. Sleeper and '
                        'AC 3-Tier coaches do show a layout.',
                        style: AppText.label.copyWith(
                          color: g.textSecondary,
                          fontSize: 12.5,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BerthGrid extends StatelessWidget {
  const _BerthGrid({
    required this.coach,
    required this.layout,
    this.highlightBerth,
  });

  final CoachInfo coach;
  final CoachBerthLayout layout;
  final int? highlightBerth;

  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    final tint = g.statusRed;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Flexible(
                child: Text(
                  '${coach.code} · ${layout.className}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.titleStrong
                      .copyWith(color: g.textPrimary, fontSize: 15),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  '${layout.berthCount} berths · ${layout.bayCount} bays',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style:
                      AppText.label.copyWith(color: g.textMuted, fontSize: 11.5),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.warning_amber_rounded, size: 15, color: tint),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  layout.disclaimer,
                  style: AppText.label.copyWith(
                    color: tint,
                    fontSize: 12,
                    height: 1.35,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          if (highlightBerth != null) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [
                    Color(0xFF6366F1),
                    Color(0xFF8B5CF6),
                  ],
                ),
                borderRadius: BorderRadius.circular(14),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF6366F1).withValues(alpha: 0.40),
                    blurRadius: 12,
                    spreadRadius: 1,
                  ),
                ],
              ),
              child: Row(
                children: [
                  const Icon(Icons.location_on_rounded, color: Colors.white, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'LOCATED BERTH #$highlightBerth (${BerthBay.positionOf(highlightBerth!)?.label ?? ''}) IN ${coach.code}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          _BerthStrip(layout: layout, highlightBerth: highlightBerth),
        ],
      ),
    );
  }
}

class _BerthStrip extends StatelessWidget {
  const _BerthStrip({required this.layout, this.highlightBerth});

  final CoachBerthLayout layout;
  final int? highlightBerth;

  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    final rail = g.border.withValues(alpha: 0.26);

    final rows = <Widget>[];
    for (var bayIndex = 0; bayIndex < layout.bays.length; bayIndex++) {
      final bay = layout.bays[bayIndex];
      final side = bay
          .where((s) =>
              s.position == BerthPosition.sideLower ||
              s.position == BerthPosition.sideUpper)
          .toList();
      final main = bay.where((s) => !side.contains(s)).toList();
      final per = (main.length / 2).ceil();
      final benches = <List<BerthSlot>>[
        if (per > 0) main.take(per).toList(),
        if (main.length > per) main.skip(per).toList(),
      ];

      if (bayIndex > 0) rows.add(const SizedBox(height: 18));

      rows.add(IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 22),
              child: Container(width: 9, height: 1, color: rail),
            ),
            Expanded(
              child: BerthOutlineBox(
                rows: [
                  for (var b = 0; b < benches.length; b++)
                    Row(
                      children: [
                        for (final slot in benches[b])
                          Expanded(
                            child: BerthCell(
                              slot: slot,
                              mirrored: b.isOdd,
                              isPassenger: slot.number == highlightBerth,
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ),
            if (side.isNotEmpty) ...[
              const SizedBox(width: 9),
              SizedBox(
                width: 78,
                child: BerthOutlineBox(
                  rows: [
                    for (var i = 0; i < side.length; i++)
                      BerthCell(
                        slot: side[i],
                        mirrored: i.isOdd,
                        isPassenger: side[i].number == highlightBerth,
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ));
    }

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(width: 1, color: rail),
          Expanded(child: Column(children: rows)),
        ],
      ),
    );
  }
}

// ===========================================================================
// Disclaimer
// ===========================================================================

class _AccuracyBanner extends StatelessWidget {
  const _AccuracyBanner({required this.orientation});
  final CoachOrientation orientation;

  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    final tint = g.statusRed;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: GlassContainer(
        radius: 18,
        blurSigma: 20,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: tint.withValues(alpha: g.isDark ? 0.16 : 0.22),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: tint.withValues(alpha: g.isDark ? 0.38 : 0.55),
              width: 1,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(2),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.warning_amber_rounded, size: 18, color: tint),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'This may not match today\'s train',
                        style: AppText.label.copyWith(
                          color: tint,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        'The order above is this train\'s usual rake, from '
                        'cached route data rather than a live check. Railways '
                        'swap rakes and add or remove coaches, so confirm on '
                        'the platform before you board.',
                        style: AppText.label.copyWith(
                          color: g.textSecondary,
                          fontSize: 12.5,
                          height: 1.4,
                        ),
                      ),
                      if (orientation == CoachOrientation.unknown) ...[
                        const SizedBox(height: 8),
                        Text(
                          'The engine end is not published for this train. The '
                          'locomotive is shown at one end as our best guess, not '
                          'a confirmed direction — it could be the other way '
                          'round.',
                          style: AppText.label.copyWith(
                            color: g.textSecondary,
                            fontSize: 12.5,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ===========================================================================
// No data
// ===========================================================================

class _NoDataBody extends StatelessWidget {
  const _NoDataBody();

  @override
  Widget build(BuildContext context) {
    final g = context.glass;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GlassContainer(
            radius: 20,
            blurSigma: 22,
            strong: true,
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Icon(Icons.help_outline_rounded,
                        size: 20, color: g.textSecondary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'No coach order for this train',
                        style: AppText.titleStrong
                            .copyWith(color: g.textPrimary, fontSize: 17),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  'We do not have a published composition for this service. '
                  'For reference, Indian rakes are usually ordered like this:',
                  style: AppText.label.copyWith(
                    color: g.textSecondary,
                    fontSize: 13,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 14),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: g.fill,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      kTypicalRakeOrder,
                      style: AppText.label.copyWith(
                        color: g.textPrimary,
                        fontSize: 13,
                        height: 1.5,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'That is a general example only — it is not this train.',
                  style: AppText.label.copyWith(
                    color: g.textMuted,
                    fontSize: 12,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}


