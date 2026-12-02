import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';

import '../data/language_controller.dart';
import '../data/nearest_station_service.dart';
import '../data/recent_trains_service.dart';
import '../data/train_number_lookup_provider.dart';
import '../data/train_repository.dart';
import '../l10n/app_localizations.dart';
import '../models/rail_station.dart';
import '../models/train_summary.dart';
import '../theme/app_colors.dart';
import '../theme/glass_theme.dart';
import '../utils/haptics.dart';
import '../theme/games_theme.dart';
import '../widgets/glass.dart';
import '../widgets/glass_surface.dart';
import '../widgets/language_picker_sheet.dart';
import '../widgets/liquid_glass_button.dart';
import '../widgets/mesh_background.dart';
import '../widgets/metro/metro_search_section.dart';
import '../widgets/nearby_stations_sheet.dart';
import '../widgets/route_mini_visual.dart';
import '../widgets/route_map_slot.dart';
import '../widgets/train_number_tag.dart';
import 'games/games_hub_screen.dart';
import 'live_tracking_screen.dart';
import 'pnr_status_screen.dart';
import 'settings_screen.dart';
import 'station_picker_screen.dart';
import 'train_results_screen.dart';
import 'station_board_screen.dart';
import 'seat_availability_screen.dart';
import 'fare_lookup_screen.dart';
import 'train_history_screen.dart';
import 'cancelled_trains_screen.dart';

/// Which way the user is searching on the Track tab.
enum _SearchMode { route, number, metro }

/// One spacing constant for the whole search block (toggle → FROM → TO →
/// Search → chips) so every gap is uniform.
const double _kSearchGap = 14;

/// Fixed height for the FROM/TO fields so the swap button can be centered
/// exactly on the seam between them (no guessed pixel offset).
const double _kFieldHeight = 60;

String _tier(TrainSummary t) {
  final s = t.type.toLowerCase();
  if (['rajdhani', 'shatabdi', 'duronto', 'superfast', 'sf', 'vande']
      .any(s.contains)) {
    return 'Superfast';
  }
  if (s.contains('mail') || s.contains('express')) return 'Express';
  return 'Passenger';
}

/// The app's home: a glassmorphic browse-and-track surface with a floating
/// glass dock. Tabs swap via [IndexedStack] (iOS-style, no page slide); every
/// color reads from [GlassTheme] so it renders in both light and dark.
/// Identifies the opaque tab backdrop layer, so its painted alpha can be measured
/// during a transition — see `test/tab_transition_backdrop_test.dart`.
const Key tabBackdropKey = ValueKey('home-tab-backdrop');

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  // Dual-mode search state.
  _SearchMode _mode = _SearchMode.route;
  RailStation? _fromStation = const RailStation(code: 'KYJ', name: 'Kayankulam Jn');
  RailStation? _toStation = const RailStation(code: 'SBC', name: 'KSR Bengaluru');
  final TextEditingController _numberCtrl = TextEditingController();

  /// Nearest-station pill state. Null until the user taps it.
  RailStation? _nearestStation;
  String? _nearestDistance;
  bool _locatingNearest = false;

  /// Why the last lookup failed, so the pill can say something useful instead of
  /// silently reverting to its default label.
  NearestStationError? _nearestFailure;

  /// The last successful lookup, handed to the nearby sheet so a hold straight
  /// after a tap does not trigger a second location request.
  NearestStationFound? _lastNearestResult;

  /// How long the pill must be held to open the nearby list.
  ///
  /// NOTE: 3s is roughly six times the platform norm for a long press (~500ms),
  /// which is long enough that it reads as "nothing happened" without feedback —
  /// hence the determinate progress ring the pill shows while held. Change this
  /// one constant to retune it.
  static const Duration _holdToOpenList = Duration(seconds: 3);

  Timer? _holdTimer;

  /// Set when the hold completed, so the release does not ALSO run the tap
  /// action. This is what keeps one interaction to one outcome.
  bool _holdFired = false;

  /// Drives the hold progress ring.
  bool _holding = false;

  /// What is currently typed. Filters the local catalog live, and never more
  /// than that — typing costs nothing.
  String _numberQuery = '';

  /// The number the user actually SUBMITTED, once it was a complete valid train
  /// number. Empty otherwise.
  ///
  /// This is the only thing in the screen that can cause a network lookup, which
  /// is what keeps partial input like "163" off the wire.
  String _submittedNumber = '';

  int _row1 = 0; // All Trains
  String? _row2; // no type filter
  int _navIndex = 0;

  /// How long a dock tab swap takes. Shared by the content switcher and the
  /// backdrop below so the two cannot drift apart.
  static const Duration _tabSwap = Duration(milliseconds: 240);

  /// An opaque backdrop for a tab that does not sit on the global aurora.
  ///
  /// WHAT THIS FIXES. Three of the four tabs paint no background at all: their
  /// scaffolds are transparent and `MeshBackground` is a no-op, so the global
  /// [AuroraBackground] injected in `MaterialApp.builder` IS their background.
  /// The Games tab is the exception — it is opaque arcade ink by design (see
  /// `games_theme.dart`).
  ///
  /// That difference showed up in the tab transition. [AnimatedSwitcher]
  /// cross-fades the two tabs, and the switcher's own scale (0.97 -> 1) and slide
  /// leave the incoming child slightly inside the viewport for the first frames.
  /// With nothing opaque behind it, both effects revealed the aurora: a thin band
  /// around the edge from the scale, and — larger — a wash across the whole tab
  /// area, because at the midpoint of a cross-fade neither child is fully opaque
  /// (each is at ~50%, so ~25% of what is behind them shows through). Against a
  /// dark-mode aurora, which is flat black, that is invisible. Against the
  /// LIGHT-mode aurora it is a pale violet flash over a dark screen.
  ///
  /// So the tab declares its backdrop here and the [Stack] paints it as a layer
  /// that is NOT scaled and NOT slid — full bounds, every frame. The switcher's
  /// transition is untouched, which is the point: the other three tabs keep
  /// exactly the motion they had.
  ///
  /// It fades rather than snapping, because the outgoing tab is translucent and an
  /// instant swap would replace ITS background mid-exit — a light-to-dark flash on
  /// the way in. See [_backdropFade] for why the fade is shorter than the swap.
  Color? _tabBackdrop(int index) => index == 2 ? GamesTheme.ink : null;

  /// Deliberately much shorter than [_tabSwap], and the length was measured rather
  /// than guessed.
  ///
  /// The aurora can only be seen once the outgoing tab has started to fade, so the
  /// backdrop has to be opaque early or it is not doing its job. Sampled frames of
  /// the real transition (`test/tab_transition_backdrop_test.dart`) show how much
  /// background is still visible at the screen edge:
  ///
  ///   no backdrop   0.92 at 20ms   0.84 at 40ms   0.25 at 60ms   0.11 at 80ms
  ///   140ms fade    0.72           0.48           0.10           0.02
  ///   80ms fade     0.57           0.27           0.02           0.00
  ///
  /// 80ms reaches full ink a third of the way into the swap and takes the edge to
  /// zero by then. Snapping instantly would be better still on paper, but the
  /// outgoing tab is translucent and has no background of its own, so an instant
  /// swap replaces ITS background in one frame — a light-to-dark flash on the way
  /// in, most of all in light mode where the aurora is pale.
  static const Duration _backdropFade = Duration(milliseconds: 80);

  /// Row-2 filter keys. Labels are localized at build time; the KEY stays
  /// English so the filtering logic never depends on the display language.
  static const _row2Keys = [
    'Express',
    'Superfast',
    'Passenger',
  ];

  List<String> _row1Labels(L10n t) => [
        t.filterAllTrains,
        t.filterNearby,
        t.filterRunningStatus,
        t.filterPnrStatus,
        t.filterLiveMap,
      ];

  String _row2Label(L10n t, String key) => switch (key) {
        'Express' => t.filterExpress,
        'Superfast' => t.filterSuperfast,
        'Passenger' => t.filterPassenger,
        _ => key,
      };

  @override
  void initState() {
    super.initState();
    // Train-number mode filters the LOCAL CATALOG live as digits are typed. It
    // deliberately does not look anything up remotely — see _submitNumber.
    _numberCtrl.addListener(() {
      if (_numberCtrl.text != _numberQuery) {
        setState(() {
          _numberQuery = _numberCtrl.text;
          // Editing after a submit invalidates it, so a result can never sit
          // under a number the user has since changed.
          if (_submittedNumber.isNotEmpty &&
              _numberCtrl.text.trim() != _submittedNumber) {
            _submittedNumber = '';
          }
        });
      }
    });
    _maybeAskLanguage();
  }

  /// First launch only: ask for a language once, then never again (the choice
  /// is persisted; it can be changed later in Settings → Language).
  void _maybeAskLanguage() {
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      if (ref.read(languageProvider.notifier).hasChosen) return;
      await showLanguagePickerSheet(context, firstLaunch: true);
    });
  }

  @override
  void dispose() {
    _holdTimer?.cancel();
    _numberCtrl.dispose();
    super.dispose();
  }

  // -------------------------------------------------------------------------
  // Data
  // -------------------------------------------------------------------------
  /// Trains the user has opened before, newest first.
  List<TrainSummary> get _recentTrains => ref.watch(recentTrainsProvider);

  bool get _hasSearched {
    if (_mode == _SearchMode.number) {
      return _numberQuery.trim().isNotEmpty;
    }
    // Route mode now lists RECENT trains, so the section appears whenever there
    // is history — not only after a search. Full results live on the dedicated
    // results screen that "Search Trains" pushes.
    return _recentTrains.isNotEmpty;
  }

  /// Locally-known trains for the current mode, with the category chips applied.
  ///
  /// A remote lookup result deliberately does NOT pass through here — see
  /// [_applyChips].
  List<TrainSummary> get _visible {
    List<TrainSummary> list;
    if (_mode == _SearchMode.number) {
      final q = _numberQuery.trim().toLowerCase();
      list = q.isEmpty
          ? const []
          : trainRepository.searchByNumberOrName(q);
    } else {
      list = _recentTrains;
    }
    return _applyChips(list);
  }

  /// Category chips (Express/Superfast/…) refine locally-sourced lists only.
  ///
  /// They are not applied to a fresh remote lookup, because they filter on data
  /// a one-off route lookup may not populate: `_tier` reads `TrainSummary.type`,
  /// which RailRadar may leave blank, and a blank type tiers as "Passenger" —
  /// so an Express chip would hide the very train the user just asked for.
  ///
  /// Worth knowing: `_isOnTime` is a hardcoded `true`, so the Delayed chip
  /// currently empties EVERY list, catalog included. That predates this change
  /// and is left alone here rather than silently altered.
  List<TrainSummary> _applyChips(List<TrainSummary> list) {
    switch (_row2) {
      case 'Express':
        return list.where((t) => _tier(t) == 'Express').toList();
      case 'Superfast':
        return list.where((t) => _tier(t) == 'Superfast').toList();
      case 'Passenger':
        return list.where((t) => _tier(t) == 'Passenger').toList();
    }
    return list;
  }

  /// True when the submitted number needs a remote lookup: the catalog does not
  /// have it, so it is the only way to answer.
  bool get _needsRemoteLookup =>
      _mode == _SearchMode.number &&
      _submittedNumber.isNotEmpty &&
      trainRepository.resolveNumber(_submittedNumber) == null;

  /// Submit handler for the train-number field.
  ///
  /// Requires a complete, valid 5-digit number before anything remote happens.
  /// An incomplete entry just clears any previous submission and leaves the live
  /// catalog filter as the only thing on screen.
  void _submitNumber(String raw) {
    final n = raw.trim();
    FocusManager.instance.primaryFocus?.unfocus();

    if (!isValidIRTrainNumber(n)) {
      if (_submittedNumber.isNotEmpty) {
        setState(() => _submittedNumber = '');
      }
      return;
    }

    Haptics.tap();
    setState(() => _submittedNumber = n);
  }

  String _listHeaderText(L10n t, int count) {
    if (_mode == _SearchMode.route) {
      // Reuses the existing `sectionRecent` key, already translated into all 13
      // locales, so this adds no untranslated string.
      return '${t.sectionRecent} · $count';
    }
    if (_mode == _SearchMode.number && _numberQuery.trim().isNotEmpty) {
      return t.countMatching(count, _numberQuery.trim());
    }
    switch (_row1) {
      case 1:
        return t.countNearYou(count);
      case 2:
        return t.countRunning(count);
      default:
        return t.countDepartures(count);
    }
  }

  // -------------------------------------------------------------------------
  // Actions
  // -------------------------------------------------------------------------
  void _openTracking(TrainSummary t) {
    FocusManager.instance.primaryFocus?.unfocus();
    // Opening a train is what makes it "recent".
    ref.read(recentTrainsProvider.notifier).add(t);
    Navigator.of(context).push(
      CupertinoPageRoute(builder: (_) => LiveTrackingScreen(train: t)),
    );
  }

  // -------- Dual-mode search actions --------
  void _setMode(_SearchMode m) {
    if (m == _mode) return;
    Haptics.selection();
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _mode = m);
  }

  Future<void> _pickStation(bool isFrom) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final result = await Navigator.of(context).push<RailStation>(
      CupertinoPageRoute(
        builder: (_) => StationPickerScreen(
          title: isFrom ? 'Select origin' : 'Select destination',
          excludeCode: isFrom ? _toStation?.code : _fromStation?.code,
        ),
      ),
    );
    if (result == null) return;
    setState(() {
      if (isFrom) {
        _fromStation = result;
      } else {
        _toStation = result;
      }
    });
  }

  void _swapStations() {
    setState(() {
      final tmp = _fromStation;
      _fromStation = _toStation;
      _toStation = tmp;
    });
  }

  void _runRouteSearch() {
    debugPrint('[HomeScreen] _runRouteSearch FIRED! from=$_fromStation to=$_toStation');
    Haptics.tap();
    FocusManager.instance.primaryFocus?.unfocus();

    final from = _fromStation;
    final to = _toStation;

    if (from == null || to == null) {
      debugPrint('[HomeScreen] Aborted: from=$from to=$to');
      return;
    }

    debugPrint('[HomeScreen] Navigating to TrainResultsScreen: ${from.code} → ${to.code}');

    Navigator.of(context).push(
      CupertinoPageRoute(
        builder: (_) => TrainResultsScreen(
          from: from,
          to: to,
          date: DateTime.now(),
        ),
      ),
    );

    // No fetch here any more. The home list shows RECENT trains, and the
    // results screen we just pushed does its own (cached, quota-counted) fetch.
    // This used to duplicate that call, costing 2 of the 50 monthly RailKit
    // requests per search until the in-flight de-dupe collapsed them into 1;
    // now it costs exactly 1.
  }

  void _onRow1(int i) {
    Haptics.selection();
    if (i == 3) {
      setState(() => _navIndex = 1); // switch to PNR tab (no page slide)
      return;
    }
    if (i == 4) {
      _openTracking(TrainRepository.catalog.first); // Live map = detail push
      return;
    }
    setState(() => _row1 = i);
  }

  void _onRow2(String label) {
    Haptics.selection();
    setState(() => _row2 = _row2 == label ? null : label);
  }

  // Dock tab switch: swap content in place (IndexedStack), never push a route.
  void _onNav(int i) {
    if (i == _navIndex) return;
    Haptics.tap();
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _navIndex = i);
  }

  /// Brief slide-up + fade toast (not Material's slide-from-bottom SnackBar).
  void _showToast(String message) {
    final overlay = Overlay.of(context);
    final g = context.glass;
    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _Toast(
        message: message,
        glass: g,
        onDone: entry.remove,
      ),
    );
    overlay.insert(entry);
  }

  // -------------------------------------------------------------------------
  // Build
  // -------------------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    final g = context.glass;

    return Scaffold(
      extendBody: true,
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          const Positioned.fill(child: MeshBackground()),
          // The declared backdrop for the active tab, between the global aurora and
          // the tab content. Unscaled and unslid on purpose — see [_tabBackdrop].
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedContainer(
                // Keyed so a test can read the alpha this layer is actually
                // painting; the app has many IgnorePointers and DecoratedBoxes, and
                // finding this one by type is guesswork.
                key: tabBackdropKey,
                duration: _backdropFade,
                curve: Curves.easeOut,
                color: _tabBackdrop(_navIndex) ?? Colors.transparent,
              ),
            ),
          ),
          Positioned.fill(
            child: AnimatedSwitcher(
              duration: _tabSwap,
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, animation) {
                final int? tabIndex = child.key is ValueKey<int>
                    ? (child.key as ValueKey<int>).value
                    : null;
                final Color? tabBg =
                    tabIndex != null ? _tabBackdrop(tabIndex) : null;

                final curvedFade = CurvedAnimation(
                  parent: animation,
                  curve: Curves.easeInOut,
                );
                final curvedMotion = CurvedAnimation(
                  parent: animation,
                  curve: Curves.easeOutCubic,
                );

                final content = FadeTransition(
                  opacity: curvedFade,
                  child: ScaleTransition(
                    scale: Tween<double>(begin: 0.97, end: 1.0).animate(
                      curvedMotion,
                    ),
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0, 0.015),
                        end: Offset.zero,
                      ).animate(
                        curvedMotion,
                      ),
                      child: child,
                    ),
                  ),
                );

                if (tabBg != null && tabBg != Colors.transparent) {
                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      FadeTransition(
                        opacity: curvedFade,
                        child: ColoredBox(color: tabBg),
                      ),
                      content,
                    ],
                  );
                }

                return content;
              },
              child: KeyedSubtree(
                key: ValueKey<int>(_navIndex),
                child: switch (_navIndex) {
                  0 => _trackTab(g),
                  1 => const PnrStatusScreen(embedded: true),
                  2 => const GamesHubScreen(embedded: true),
                  _ => const SettingsScreen(embedded: true),
                },
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SafeArea(top: false, child: _dock(g)),
          ),
        ],
      ),
    );
  }

  // -------- Track tab (browse + search + filters + list) --------
  Widget _trackTab(GlassTheme g) {
    final isMetro = _mode == _SearchMode.metro;
    final trains = isMetro ? const <TrainSummary>[] : _visible;
    final searched = !isMetro && _hasSearched;
    // Non-null only when a submitted number needs answering remotely. It owns
    // its own loading / not-found / failed states, so the generic "no match"
    // empty state must stand down while it is present.
    final lookup = (!isMetro && _needsRemoteLookup) ? _lookupPanel(g) : null;

    return SafeArea(
      bottom: false,
      child: CustomScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(18, 6, 18, 0),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _topBar(g),
                  const SizedBox(height: 22),
                  _hero(g),
                  const SizedBox(height: 20),
                  _buildSearch(g),
                  if (searched && trains.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    _listHeader(g, trains.length),
                    const SizedBox(height: 14),
                  ],
                ],
              ),
            ),
          ),
          if (searched && trains.isNotEmpty)
            SliverPadding(
              padding: EdgeInsets.fromLTRB(18, 0, 18, lookup == null ? 120 : 8),
              sliver: SliverToBoxAdapter(child: _results(g, trains)),
            ),
          if (lookup != null)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 120),
              sliver: SliverToBoxAdapter(child: lookup),
            )
          else if (searched && trains.isEmpty)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(18, 20, 18, 120),
              sliver: SliverToBoxAdapter(child: _emptyState(g)),
            )
          else if (trains.isEmpty)
            const SliverPadding(
              padding: EdgeInsets.only(bottom: 120),
              sliver: SliverToBoxAdapter(child: SizedBox.shrink()),
            ),
        ],
      ),
    );
  }

  // List reflows smoothly (fade + height) when filters/tabs change rather than
  // snapping to a new list. Live search updates in place (stays responsive).
  Widget _results(GlassTheme g, List<TrainSummary> trains) {
    return AnimatedSize(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, anim) => FadeTransition(
          opacity: anim,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.02),
              end: Offset.zero,
            ).animate(anim),
            child: child,
          ),
        ),
        layoutBuilder: (current, previous) => Stack(
          alignment: Alignment.topCenter,
          children: [
            ...previous,
            ?current,
          ],
        ),
        child: KeyedSubtree(
          // Keyed on the list identity so the stagger replays when the recents
          // change (a newly opened train jumps to the front).
          key: ValueKey('$_mode|$_row1|${_row2 ?? '-'}|'
              '${trains.length}|${trains.isEmpty ? '' : trains.first.number}'),
          child: trains.isEmpty
              ? _emptyState(g)
              : AnimationLimiter(
                  child: Column(
                    children: AnimationConfiguration.toStaggeredList(
                      duration: const Duration(milliseconds: 380),
                      delay: const Duration(milliseconds: 50),
                      childAnimationBuilder: (child) => SlideAnimation(
                        verticalOffset: 26,
                        curve: Curves.easeOutCubic,
                        child: FadeInAnimation(child: child),
                      ),
                      children: [
                        for (final t in trains)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 16),
                            child: _TrainCard(
                              train: t,
                              onTap: () => _openTracking(t),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
        ),
      ),
    );
  }

  // -------- Services / RailKit Hub tab --------
  Widget _bookTab(GlassTheme g) {
    final services = [
      (
        'Seat Availability',
        'Check seat availability by class & quota',
        Icons.event_seat_rounded,
        AppColors.accent,
        () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SeatAvailabilityScreen()),
            ),
      ),
      (
        'Live Station Board',
        'Real-time arrivals & departures at any station',
        Icons.developer_board_rounded,
        Colors.amber,
        () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const StationBoardScreen()),
            ),
      ),
      (
        'Fare Lookup',
        'Breakdown of base & total fare by class',
        Icons.payments_rounded,
        Colors.teal,
        () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const FareLookupScreen()),
            ),
      ),
      (
        'Run History',
        'Historical train punctuality & delay logs',
        Icons.history_rounded,
        Colors.lightBlue,
        () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const TrainHistoryScreen()),
            ),
      ),
      (
        'Cancelled Trains',
        'Today\'s fully and partially cancelled trains',
        Icons.block_rounded,
        AppColors.delayed,
        () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const CancelledTrainsScreen()),
            ),
      ),
    ];

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 120),
        children: [
          Text(
            'Railway Services',
            style: TextStyle(
              color: g.textPrimary,
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Explore live station boards, seat availability, fare breakdowns, punctuality logs and cancelled trains.',
            style: TextStyle(color: g.textSecondary, fontSize: 13, height: 1.4),
          ),
          const SizedBox(height: 20),
          ...services.map(
            (s) => Padding(
              padding: const EdgeInsets.only(bottom: 12.0),
              child: GestureDetector(
                onTap: s.$5,
                child: GlassSurface(
                  radius: 20,
                  blur: 16,
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: s.$4.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(s.$3, color: s.$4, size: 26),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.$1,
                              style: TextStyle(
                                color: g.textPrimary,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              s.$2,
                              style: TextStyle(
                                color: g.textSecondary,
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: g.textMuted,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // -------- Top bar --------
  /// Resolves the user's nearest station and shows it in the top-right pill.
  ///
  /// Location is requested here and nowhere else, so the prompt always follows
  /// an explicit tap. Lookup is fully local (bundled coordinates) — no API call,
  /// no quota.
  Future<void> _findNearestStation() async {
    if (_locatingNearest) return;
    Haptics.tap();
    setState(() => _locatingNearest = true);

    final result = await ref.read(nearestStationServiceProvider).find();
    if (!mounted) return;

    switch (result) {
      case NearestStationFound():
        setState(() {
          _locatingNearest = false;
          _nearestFailure = null;
          _lastNearestResult = result;
          _nearestStation = result.station;
          _nearestDistance = result.distanceLabel;
        });
      case NearestStationFailure(:final error, :final message):
        setState(() {
          _locatingNearest = false;
          _nearestFailure = error;
          _lastNearestResult = null;
        });
        // The pill carries a short version; the toast carries the detail.
        _showToast(message);
    }
  }

  // -------- Nearest-station pill gestures --------
  //
  // Tap and hold are separated with an explicit timer rather than
  // `GestureDetector.onLongPress`, for two reasons: `onLongPress` fires at a
  // fixed ~500ms with no way to set a duration, and releasing after a long press
  // still delivers a tap — so a naive wiring would run BOTH actions on one
  // interaction. The [_holdFired] flag is what prevents that.

  void _onPillPressDown() {
    _holdFired = false;
    _holdTimer?.cancel();
    setState(() => _holding = true);

    _holdTimer = Timer(_holdToOpenList, () {
      _holdFired = true;
      if (!mounted) return;
      setState(() => _holding = false);
      _openNearbyStations();
    });
  }

  void _onPillPressUp() {
    _holdTimer?.cancel();
    if (mounted) setState(() => _holding = false);
    // The hold already acted on this interaction — a release must not run the
    // tap action on top of it.
    if (_holdFired) return;
    _findNearestStation();
  }

  void _onPillPressCancel() {
    _holdTimer?.cancel();
    if (mounted) setState(() => _holding = false);
  }

  /// Opens the nearby-stations list and applies whatever the user picks.
  ///
  /// The picked station becomes the ORIGIN. "Nearest station" means where the
  /// user is standing, which is where a journey starts — and it matches what
  /// `_pickStation(true)` already does with a station chosen from the picker, so
  /// there is one selection behaviour rather than two.
  Future<void> _openNearbyStations() async {
    Haptics.confirm();

    // Hand over the existing fix only while it is still current; past the
    // service's TTL the sheet acquires a new one rather than showing distances
    // measured from where the user used to be.
    final service = ref.read(nearestStationServiceProvider);
    final reusable = service.hasFreshFix ? _lastNearestResult : null;

    final picked = await showNearbyStationsSheet(context, initial: reusable);
    if (picked == null || !mounted) return;

    setState(() {
      _mode = _SearchMode.route;
      _fromStation = picked;
      // Selecting the station you are standing at also answers the pill.
      _nearestStation = picked;
      _nearestFailure = null;
    });
    _showToast('Origin set to ${picked.name} (${picked.code})');
  }

  /// The pill's leading indicator: a spinner while locating, a filling ring
  /// while held, otherwise the location pin.
  ///
  /// The ring is what makes a 3-second hold usable. Without it the press reads as
  /// a dead tap for three seconds and users let go before it fires.
  Widget _pillLeading() {
    if (_locatingNearest) {
      return const SizedBox(
        width: 14,
        height: 14,
        child: CircularProgressIndicator(
          strokeWidth: 2,
          valueColor: AlwaysStoppedAnimation(GlassTheme.accentViolet),
        ),
      );
    }

    if (_holding) {
      // Fills over exactly the hold duration, so the ring completing and the
      // sheet opening are the same moment.
      return TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: 1),
        duration: _holdToOpenList,
        curve: Curves.linear,
        builder: (context, t, _) => SizedBox(
          width: 14,
          height: 14,
          child: CircularProgressIndicator(
            value: t,
            strokeWidth: 2,
            backgroundColor: GlassTheme.accentViolet.withValues(alpha: 0.22),
            valueColor:
                const AlwaysStoppedAnimation(GlassTheme.accentViolet),
          ),
        ),
      );
    }

    return const Icon(Icons.location_on_rounded,
        size: 15, color: GlassTheme.accentViolet);
  }

  /// What the pill says right now.
  String _pillLabel(BuildContext context) {
    if (_locatingNearest) return 'Locating…';
    if (_holding) return 'Hold for nearby…';

    final station = _nearestStation;
    if (station != null) return '${station.name} (${station.code})';

    return switch (_nearestFailure) {
      // A retry is genuinely worth trying again — the fix simply didn't arrive.
      NearestStationError.noFix => 'Signal weak — retry',
      NearestStationError.noStationNearby => 'No station nearby',
      // Permission and services-off both resolve the same way from here: tap to
      // ask again. The toast already explained which one it was.
      NearestStationError.permissionDenied ||
      NearestStationError.locationServiceOff =>
        'Tap to find station',
      NearestStationError.dataUnavailable ||
      NearestStationError.unknown =>
        'Tap to find station',
      null => L10n.of(context).nearestStation,
    };
  }

  Widget _topBar(GlassTheme g) {
    return Row(
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: Colors.white.withValues(alpha: g.isDark ? 0.18 : 0.55),
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: GlassTheme.accentViolet.withValues(
                  alpha: g.isDark ? 0.30 : 0.20,
                ),
                blurRadius: 16,
                spreadRadius: -2,
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(11),
            child: kIsWeb
                ? Image.network(
                    'icons/Icon-192.png',
                    width: 38,
                    height: 38,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) =>
                        _fallbackIcon(),
                  )
                : Image.asset(
                    'assets/branding/Icon-192.png',
                    width: 38,
                    height: 38,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) =>
                        _fallbackIcon(),
                  ),
          ),
        ),
        const SizedBox(width: 12),
        Text(
          'My Train',
          style: TextStyle(
            color: g.textPrimary,
            fontSize: 22,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
          ),
        ),
        const Spacer(),
        // Constrained so a long station name can't shove the title off-screen.
        Flexible(
          child: Semantics(
            button: true,
            label: 'Nearest station. Tap to locate, hold to list nearby '
                'stations.',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              // Tap is delivered on release via [_onPillPressUp] rather than
              // through onTap, so the hold timer can veto it.
              onTapDown: (_) => _onPillPressDown(),
              onTapUp: (_) => _onPillPressUp(),
              onTapCancel: _onPillPressCancel,
              child: GlassSurface(
                radius: 999,
                blur: 18,
                pill: true,
                compact: true,
                padding:
                    const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _pillLeading(),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        _pillLabel(context),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: g.textPrimary,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (!_locatingNearest &&
                        !_holding &&
                        _nearestDistance != null) ...[
                      const SizedBox(width: 5),
                      Text(
                        '· $_nearestDistance',
                        style: TextStyle(
                          color: g.textMuted,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _fallbackIcon() {
    return ShaderMask(
      shaderCallback: (r) => const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [GlassTheme.accentViolet, GlassTheme.accentBlue],
      ).createShader(r),
      child: const Icon(Icons.train_rounded, size: 26, color: Colors.white),
    );
  }

  // -------- Hero --------
  Widget _hero(GlassTheme g) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          L10n.of(context).heroTitle,
          style: TextStyle(
            color: g.textPrimary,
            fontSize: 30,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.8,
            height: 1.08,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          L10n.of(context).heroSubtitle,
          style: TextStyle(
            color: g.textSecondary,
            fontSize: 14.5,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  // -------- Dual-mode search (toggle + route / number inputs) --------
  Widget _buildSearch(GlassTheme g) {
    return Column(
      children: [
        _SearchModeToggle(mode: _mode, onChanged: _setMode),
        const SizedBox(height: _kSearchGap),
        // Height + opacity ease between the two modes (no instant swap).
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            switchInCurve: Curves.easeOut,
            switchOutCurve: Curves.easeIn,
            transitionBuilder: (child, anim) =>
                FadeTransition(opacity: anim, child: child),
            // Route mode shows station fields; number mode shows text input;
            // metro mode shows city selector + Indian metro route search.
            // The Search button is OUTSIDE this switcher so it's never blocked.
            child: switch (_mode) {
              _SearchMode.route => _routeFields(g),
              _SearchMode.number => _SearchBar(
                key: const ValueKey('number'),
                controller: _numberCtrl,
                icon: Icons.train_rounded,
                hint: L10n.of(context).hintTrainNumber,
                keyboardType: TextInputType.number,
                onSubmitted: _submitNumber,
              ),
              _SearchMode.metro => const MetroSearchSection(
                key: ValueKey('metro'),
              ),
            },
          ),
        ),
        // Search button is ALWAYS outside the AnimatedSwitcher so it can
        // never be blocked by the fading-out old child's hit-test area.
        if (_mode == _SearchMode.route) ...[
          const SizedBox(height: _kSearchGap),
          _searchTrainsButton(g),
        ],
      ],
    );
  }

  /// Just the FROM/TO station fields + swap button (no search button).
  Widget _routeFields(GlassTheme g) {
    return Stack(
      key: const ValueKey('route'),
      children: [
        Column(
          children: [
            _stationField(g, isFrom: true),
            const SizedBox(height: _kSearchGap),
            _stationField(g, isFrom: false),
          ],
        ),
        Positioned.fill(
          child: Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.only(right: 8),
              child: _SwapButton(onTap: _swapStations),
            ),
          ),
        ),
      ],
    );
  }

  Widget _stationField(GlassTheme g, {required bool isFrom}) {
    final t = L10n.of(context);
    final station = isFrom ? _fromStation : _toStation;
    final label = isFrom ? t.fieldFrom : t.fieldTo;
    final icon = isFrom ? Icons.trip_origin_rounded : Icons.place_rounded;
    final iconColor =
        isFrom ? GlassTheme.accentViolet : GlassTheme.accentBlue;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _pickStation(isFrom),
      child: GlassSurface(
        radius: 18,
        blur: 20,
        strong: true,
        compact: true,
        padding: const EdgeInsets.fromLTRB(16, 0, 54, 0),
        child: SizedBox(
          height: _kFieldHeight,
          child: Row(
            children: [
              Icon(icon, size: 18, color: iconColor),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        color: g.textMuted,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.9,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      station == null
                          ? t.selectStation
                          : '${station.name} (${station.code})',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: station == null ? g.textMuted : g.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Primary CTA, on the shared Liquid Glass button.
  ///
  /// Was a hand-rolled `Ink` + flat gradient + Material ripple, which read as a
  /// solid plastic pill rather than glass. [LiquidGlassButton] brings the real
  /// recipe the rest of the app uses: backdrop blur with vibrancy, a specular
  /// top-edge rim, a squircle (continuous-corner) shape, a scale-down on press
  /// and a glow radiating from the tap point — plus the [GlassQuality] fallback
  /// that drops blur automatically on devices that can't keep up.
  Widget _searchTrainsButton(GlassTheme g) {
    return LiquidGlassButton(
      onPressed: _runRouteSearch,
      expand: true,
      cornerRadius: 999,
      gradient: const LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [
          Color(0xFF8B5CF6), // Vibrant Violet
          Color(0xFF6366F1), // Electric Indigo
        ],
      ),
      glowColor: const Color(0xFF8B5CF6),
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
      semanticLabel: L10n.of(context).searchTrains,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.search_rounded,
            size: 19,
            color: Colors.white,
          ),
          const SizedBox(width: 8),
          Text(
            L10n.of(context).searchTrains,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }

  // -------- Filter chip row --------
  //
  // [keys] are stable English identifiers used by the filter logic; [labels]
  // are what the user sees in their language. Keeping them separate means
  // switching language never breaks filtering.
  Widget _chipRow(
    List<String> labels, {
    required bool isRow1,
    List<String>? keys,
  }) {
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        itemCount: labels.length,
        separatorBuilder: (_, _) => const SizedBox(width: 9),
        itemBuilder: (context, i) {
          final label = labels[i];
          final key = keys == null ? label : keys[i];
          final active = isRow1 ? _row1 == i : _row2 == key;
          return _GlassChip(
            label: label,
            active: active,
            onTap: () => isRow1 ? _onRow1(i) : _onRow2(key),
          );
        },
      ),
    );
  }

  // -------- List header --------
  Widget _listHeader(GlassTheme g, int count) {
    final t = L10n.of(context);
    return Row(
      children: [
        // Count morphs smoothly rather than snapping.
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          transitionBuilder: (child, anim) =>
              FadeTransition(opacity: anim, child: child),
          child: Text(
            _listHeaderText(t, count),
            key: ValueKey(_listHeaderText(t, count)),
            style: TextStyle(
              color: g.textPrimary,
              fontSize: 16.5,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.2,
            ),
          ),
        ),
        const Spacer(),
        Icon(Icons.tune_rounded, size: 18, color: g.textMuted),
      ],
    );
  }

  // -------- Remote train-number lookup --------

  /// The result of looking up a submitted train number that the catalog doesn't
  /// know.
  ///
  /// Three outcomes, kept distinct on purpose. "Not found" and "couldn't check"
  /// have different causes and call for different actions from the user, and
  /// collapsing them into one message is what made the original bug invisible.
  Widget _lookupPanel(GlassTheme g) {
    final t = L10n.of(context);
    final number = _submittedNumber;
    final async = ref.watch(trainNumberLookupProvider(number));

    return AnimatedSize(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: async.when(
        loading: () => _lookupBusy(g, t.searchingTrain(number)),
        // A failure to ASK is never reported as an answer about the train.
        error: (_, _) => _lookupMessage(
          g,
          icon: Icons.cloud_off_rounded,
          title: t.trainLookupFailed,
          body: t.trainLookupFailedHint,
          onRetry: () => ref.invalidate(trainNumberLookupProvider(number)),
        ),
        data: (train) => train == null
            ? _lookupMessage(
                g,
                icon: Icons.search_off_rounded,
                title: t.trainNotFound(number),
                body: t.trainNotFoundHint,
              )
            // Found remotely: shown without chip filtering, per _applyChips.
            : _results(g, [train]),
      ),
    );
  }

  Widget _lookupBusy(GlassTheme g, String label) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 34),
      child: Column(
        children: [
          SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              color: GlassTheme.accentViolet,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(color: g.textSecondary, fontSize: 14),
          ),
        ],
      ),
    );
  }

  Widget _lookupMessage(
    GlassTheme g, {
    required IconData icon,
    required String title,
    required String body,
    VoidCallback? onRetry,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 30),
      child: Column(
        children: [
          Icon(icon, size: 40, color: g.textMuted),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: g.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            body,
            textAlign: TextAlign.center,
            style: TextStyle(color: g.textSecondary, fontSize: 13.5, height: 1.4),
          ),
          if (onRetry != null) ...[
            const SizedBox(height: 16),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                Haptics.tap();
                onRetry();
              },
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
                decoration: BoxDecoration(
                  gradient: GlassTheme.accent,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  L10n.of(context).tryAgain,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _emptyState(GlassTheme g) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Column(
        children: [
          Icon(Icons.search_off_rounded, size: 40, color: g.textMuted),
          const SizedBox(height: 12),
          Text(
            L10n.of(context).noTrainsMatch,
            style: TextStyle(color: g.textSecondary, fontSize: 14),
          ),
        ],
      ),
    );
  }

  // -------- Floating glass dock --------
  Widget _dock(GlassTheme g) {
    final t = L10n.of(context);
    final items = [
      t.navTrack,
      t.navPnr,
      t.navGames,
      t.navProfile,
    ];
    // FOUR, NOT THREE. The pill geometry below is written against `n` rather than
    // a literal, so the count is the only thing that changes: `widthFactor 1 / n`
    // sizes the pill and `-1 + 2 * (index / (n - 1))` places it. That alignment
    // formula is exact at every index, not just the ends — with n = 4 it yields
    // -1, -1/3, +1/3, +1, which is precisely the centre of each quarter, because
    // Alignment maps [-1, 1] across the free space LEFT OVER after the child's
    // width is subtracted. `games_dock_test.dart` pins all four positions.
    const n = 4;

    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 0, 28, 12),
      child: GlassSurface(
        radius: 999,
        blur: 24,
        strong: true,
        glow: true,
        pill: true,
        compact: true,
        padding: const EdgeInsets.all(6),
        child: SizedBox(
          height: 58,
          child: Stack(
            children: [
              // Sliding active pill (iOS spring feel).
              AnimatedAlign(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                alignment: Alignment(-1 + 2 * (_navIndex / (n - 1)), 0),
                child: FractionallySizedBox(
                  widthFactor: 1 / n,
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: GlassTheme.accent,
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: [
                        BoxShadow(
                          color: GlassTheme.accentIndigo.withValues(alpha: 0.5),
                          blurRadius: 16,
                          spreadRadius: -2,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Row(
                children: [
                  for (int i = 0; i < n; i++)
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _onNav(i),
                        child: _dockItem(
                          g,
                          i,
                          items[i],
                          _navIndex == i,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dockItem(GlassTheme g, int index, String label, bool active) {
    final color = active ? Colors.white : g.textSecondary;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // Icon color eases between states rather than snapping.
        AnimatedScale(
          scale: active ? 1.08 : 1.0,
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutBack,
          child: SizedBox(
            width: 20,
            height: 20,
            child: CustomPaint(
              painter: switch (index) {
                0 => _TrackIconPainter(color: color),
                1 => _PnrIconPainter(color: color),
                2 => _GamesIconPainter(color: color),
                _ => _ProfileIconPainter(color: color),
              },
            ),
          ),
        ),
        const SizedBox(height: 3),
        AnimatedDefaultTextStyle(
          duration: const Duration(milliseconds: 220),
          style: TextStyle(
            color: color,
            fontSize: 10.5,
            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
          ),
          child: Text(label),
        ),
      ],
    );
  }
}

// ===========================================================================
// Slide-up + fade toast (overlay), replacing Material's SnackBar
// ===========================================================================
class _Toast extends StatefulWidget {
  const _Toast({
    required this.message,
    required this.glass,
    required this.onDone,
  });

  final String message;
  final GlassTheme glass;
  final VoidCallback onDone;

  @override
  State<_Toast> createState() => _ToastState();
}

class _ToastState extends State<_Toast> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
  );

  @override
  void initState() {
    super.initState();
    _c.forward();
    _run();
  }

  Future<void> _run() async {
    await Future.delayed(const Duration(milliseconds: 2000));
    if (!mounted) return;
    await _c.reverse();
    widget.onDone();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: 24,
      right: 24,
      bottom: 108,
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final t = Curves.easeOutCubic.transform(_c.value);
            return Opacity(
              opacity: t,
              child: Transform.translate(
                offset: Offset(0, (1 - t) * 18),
                child: Center(
                  child: GlassSurface(
                    radius: 16,
                    blur: 22,
                    strong: true,
                    compact: true,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    child: Text(
                      widget.message,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: widget.glass.textPrimary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

// ===========================================================================
// Search bar (glass pill, subtly scales + glows on focus)
// ===========================================================================
class _SearchBar extends StatefulWidget {
  const _SearchBar({
    super.key,
    required this.controller,
    this.icon = Icons.search_rounded,
    this.hint = '',
    this.keyboardType,
    this.onSubmitted,
  });
  final TextEditingController controller;
  final IconData icon;
  final String hint;
  final TextInputType? keyboardType;

  /// Fired by the keyboard's search/done action. The train-number field looks
  /// up remotely only from here, never while typing.
  final ValueChanged<String>? onSubmitted;

  @override
  State<_SearchBar> createState() => _SearchBarState();
}

class _SearchBarState extends State<_SearchBar> {
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    final focused = _focus.hasFocus;
    return AnimatedScale(
      scale: focused ? 1.015 : 1.0,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          boxShadow: focused
              ? [
                  BoxShadow(
                    color: GlassTheme.accentViolet.withValues(alpha: 0.42),
                    blurRadius: 26,
                    spreadRadius: -4,
                  ),
                ]
              : const [],
        ),
        child: GlassSurface(
          radius: 999,
          blur: 22,
          strong: focused,
          pill: true,
          compact: true,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Row(
            children: [
              Icon(widget.icon, size: 21, color: g.textSecondary),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: widget.controller,
                  focusNode: _focus,
                  keyboardType: widget.keyboardType,
                  textInputAction: widget.onSubmitted == null
                      ? TextInputAction.done
                      : TextInputAction.search,
                  onSubmitted: widget.onSubmitted,
                  cursorColor: GlassTheme.accentViolet,
                  style: TextStyle(
                    color: g.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                  ),
                  decoration: InputDecoration(
                    isCollapsed: true,
                    filled: false,
                    fillColor: Colors.transparent,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    // Empty hint => fall back to the generic localized hint.
                    hintText: widget.hint.isEmpty
                        ? L10n.of(context).hintSearchAny
                        : widget.hint,
                    hintStyle: TextStyle(
                      color: g.textMuted,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w500,
                    ),
                    contentPadding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                ),
              ),
              if (widget.controller.text.isNotEmpty)
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => widget.controller.clear(),
                  child: Icon(Icons.close_rounded, size: 18, color: g.textSecondary),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// ===========================================================================
// Search-mode segmented toggle (By Route | By Train No.) — a glass pill with
// a sliding violet gradient indicator, matching the dock's active pill.
// ===========================================================================
class _SearchModeToggle extends StatelessWidget {
  const _SearchModeToggle({required this.mode, required this.onChanged});

  final _SearchMode mode;
  final ValueChanged<_SearchMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    final t = L10n.of(context);
    return GlassSurface(
      radius: 999,
      blur: 20,
      strong: true,
      pill: true,
      compact: true,
      padding: const EdgeInsets.all(4),
      child: SizedBox(
        height: 44,
        child: Stack(
          children: [
            // Sliding active indicator — sized to exactly half the width, with
            // an even 2px inset on ALL four sides so it reads as a symmetric
            // floating capsule (same radius every corner).
            AnimatedAlign(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              alignment: switch (mode) {
                _SearchMode.route => Alignment.centerLeft,
                _SearchMode.number => Alignment.center,
                _SearchMode.metro => Alignment.centerRight,
              },
              child: FractionallySizedBox(
                widthFactor: 1 / 3,
                heightFactor: 1.0,
                child: Container(
                  margin: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    gradient: GlassTheme.accent,
                    borderRadius: BorderRadius.circular(999),
                    boxShadow: [
                      BoxShadow(
                        color: GlassTheme.accentIndigo.withValues(alpha: 0.45),
                        blurRadius: 14,
                        spreadRadius: -3,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Row(
              children: [
                _segment(g, t.searchByRoute, Icons.alt_route_rounded,
                    _SearchMode.route),
                _segment(g, t.searchByTrainNo, Icons.confirmation_number_rounded,
                    _SearchMode.number),
                _segment(g, t.searchByMetro, Icons.subway_rounded,
                    _SearchMode.metro),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _segment(GlassTheme g, String label, IconData icon, _SearchMode m) {
    final active = mode == m;
    final color = active
        ? Colors.white
        : (g.isDark
            ? Colors.white.withValues(alpha: 0.82)
            : g.textPrimary.withValues(alpha: 0.75));
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onChanged(m),
        child: Container(
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Icon(icon, size: 15.5, color: color),
              const SizedBox(width: 4),
              Flexible(
                child: AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 220),
                  style: TextStyle(
                    color: color,
                    fontSize: 12.5,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                    letterSpacing: -0.1,
                  ),
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ===========================================================================
// Circular glass swap button — rotates a half-turn on tap, then swaps From/To.
// ===========================================================================
class _SwapButton extends StatefulWidget {
  const _SwapButton({required this.onTap});
  final VoidCallback onTap;

  @override
  State<_SwapButton> createState() => _SwapButtonState();
}

class _SwapButtonState extends State<_SwapButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _handle() {
    Haptics.selection();
    _c.forward(from: 0);
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _handle,
      child: RotationTransition(
        turns: Tween<double>(begin: 0, end: 0.5)
            .animate(CurvedAnimation(parent: _c, curve: Curves.easeOutBack)),
        child: GlassSurface(
          radius: 999,
          blur: 18,
          strong: true,
          pill: true,
          compact: true,
          padding: const EdgeInsets.all(9),
          child: const Icon(Icons.swap_vert_rounded,
              size: 20, color: GlassTheme.accentViolet),
        ),
      ),
    );
  }
}

// ===========================================================================
// Filter chip — animated color morph + spring scale (no instant rebuild)
// ===========================================================================
class _GlassChip extends StatelessWidget {
  const _GlassChip({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    // Both states use a gradient so AnimatedContainer lerps smoothly between
    // the neutral translucent fill and the accent gradient.
    final inactiveFill = LinearGradient(colors: [g.fill, g.fill]);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedScale(
        scale: active ? 1.0 : 0.97,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutBack,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          decoration: BoxDecoration(
            gradient: active ? GlassTheme.accent : inactiveFill,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: active ? Colors.transparent : g.border,
            ),
            boxShadow: [
              BoxShadow(
                color: active
                    ? GlassTheme.accentIndigo.withValues(alpha: 0.5)
                    : Colors.transparent,
                blurRadius: 16,
                spreadRadius: -3,
              ),
            ],
          ),
          // Domed-glass sheen: bright specular at the top edge fading down to
          // a faint bottom inner shadow — baked into one gradient so it stays
          // clipped to the capsule and adds no widget nesting.
          foregroundDecoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.white.withValues(alpha: g.isDark ? 0.12 : 0.18),
                Colors.white.withValues(alpha: 0.0),
                Colors.black.withValues(alpha: g.isDark ? 0.08 : 0.04),
              ],
              stops: const [0.0, 0.08, 1.0],
            ),
          ),
          child: AnimatedDefaultTextStyle(
            duration: const Duration(milliseconds: 260),
            style: TextStyle(
              color: active ? Colors.white : g.textPrimary,
              fontSize: 13,
              fontWeight: active ? FontWeight.w700 : FontWeight.w600,
            ),
            child: Text(label),
          ),
        ),
      ),
    );
  }
}

// ===========================================================================
// Train card
// ===========================================================================
class _TrainCard extends StatelessWidget {
  const _TrainCard({required this.train, required this.onTap});
  final TrainSummary train;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final g = context.glass;

    return GlassCard(
      onTap: onTap,
      radius: 26,
      blur: 20,
      strong: true,
      glow: true,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          RouteMapSlot(
            trainNumber: train.number,
            fromCode: train.fromCode,
            toCode: train.toCode,
            height: 130,
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              TrainNumberTag(train.number, fontSize: 14),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  train.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: g.textPrimary,
                    fontSize: 16.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (train.type.isNotEmpty) ...[
                const SizedBox(width: 8),
                Text(
                  train.type,
                  style: TextStyle(
                    color: g.textMuted,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          _routeLine(g),
        ],
      ),
    );
  }

  Widget _routeLine(GlassTheme g) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: const BoxDecoration(
            color: Color(0xFF4CAF50),
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            train.fromName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: g.textSecondary,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Text(
            '➔',
            style: TextStyle(color: g.textMuted, fontSize: 13, fontWeight: FontWeight.bold),
          ),
        ),
        Container(
          width: 8,
          height: 8,
          decoration: const BoxDecoration(
            color: Color(0xFFE53935),
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            train.toName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: g.textSecondary,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}

class _TrackIconPainter extends CustomPainter {
  final Color color;
  _TrackIconPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;

    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 2.5;

    // Outer circle
    canvas.drawCircle(center, radius, paint);

    // Center filled dot
    final fillPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, 2.2, fillPaint);

    // Crosshair ticks
    canvas.drawLine(Offset(center.dx, 0.5), Offset(center.dx, 3.0), paint);
    canvas.drawLine(Offset(center.dx, size.height - 3.0), Offset(center.dx, size.height - 0.5), paint);
    canvas.drawLine(Offset(0.5, center.dy), Offset(3.0, center.dy), paint);
    canvas.drawLine(Offset(size.width - 3.0, center.dy), Offset(size.width - 0.5, center.dy), paint);
  }

  @override
  bool shouldRepaint(covariant _TrackIconPainter oldDelegate) => oldDelegate.color != color;
}

class _PnrIconPainter extends CustomPainter {
  final Color color;
  _PnrIconPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final strokePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;

    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(
        Rect.fromLTWH(1, 3, size.width - 2, size.height - 6),
        const Radius.circular(3),
      ));

    canvas.drawPath(path, strokePaint);

    // Dotted inner divider line
    final linePaint = Paint()
      ..color = color.withValues(alpha: 0.7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;

    canvas.drawLine(
      Offset(size.width * 0.38, 5.5),
      Offset(size.width * 0.38, size.height - 5.5),
      linePaint,
    );

    // Horizontal ticket lines
    final fillPaint = Paint()
      ..color = color.withValues(alpha: 0.85)
      ..style = PaintingStyle.fill;

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(size.width * 0.48, 7.0, 6.5, 1.8),
        const Radius.circular(1),
      ),
      fillPaint,
    );

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(size.width * 0.48, 11.2, 4.5, 1.8),
        const Radius.circular(1),
      ),
      fillPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _PnrIconPainter oldDelegate) => oldDelegate.color != color;
}

class _ProfileIconPainter extends CustomPainter {
  final Color color;
  _ProfileIconPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final fillPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final center = Offset(size.width / 2, size.height * 0.32);
    canvas.drawCircle(center, 4.0, fillPaint);

    final strokePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;

    final bodyPath = Path()
      ..moveTo(3, size.height - 2)
      ..cubicTo(
        3, size.height * 0.58,
        size.width - 3, size.height * 0.58,
        size.width - 3, size.height - 2,
      );

    canvas.drawPath(bodyPath, strokePaint);
  }

  @override
  bool shouldRepaint(covariant _ProfileIconPainter oldDelegate) => oldDelegate.color != color;
}

/// The Games dock icon: a game controller.
///
/// SAME LANGUAGE AS ITS THREE NEIGHBOURS, deliberately — 1.8 stroke width, round
/// caps, and one filled accent so it does not read as a pure outline next to
/// [_ProfileIconPainter]'s filled head. Drawn rather than taken from Material,
/// which is the whole reason the other three exist.
///
/// A controller, not a die or a grid: the body is HORIZONTAL, which is what keeps
/// it distinct at 20x20 from [_PnrIconPainter]'s upright ticket rectangle. Two
/// outline rounded rectangles side by side would be a coin flip at this size.
class _GamesIconPainter extends CustomPainter {
  final Color color;
  _GamesIconPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final strokePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;

    // Controller body: a wide, softly rounded slab across the middle.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(1, size.height * 0.28, size.width - 2, size.height * 0.44),
        const Radius.circular(4),
      ),
      strokePaint,
    );

    // D-pad, left. Two short crossed strokes rather than a plus glyph, so the
    // round caps read at this size.
    final padCentre = Offset(size.width * 0.31, size.height * 0.5);
    final arm = size.width * 0.10;
    final padPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(padCentre.dx - arm, padCentre.dy),
      Offset(padCentre.dx + arm, padCentre.dy),
      padPaint,
    );
    canvas.drawLine(
      Offset(padCentre.dx, padCentre.dy - arm),
      Offset(padCentre.dx, padCentre.dy + arm),
      padPaint,
    );

    // Two action buttons, right, filled and offset diagonally.
    final fillPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    canvas.drawCircle(
      Offset(size.width * 0.64, size.height * 0.41),
      1.3,
      fillPaint,
    );
    canvas.drawCircle(
      Offset(size.width * 0.78, size.height * 0.59),
      1.3,
      fillPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _GamesIconPainter oldDelegate) =>
      oldDelegate.color != color;
}



