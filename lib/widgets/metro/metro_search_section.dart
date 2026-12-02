import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/metro_repository.dart';
import '../../data/metro_router.dart';
import '../../data/nearest_station_service.dart';
import '../../models/metro_network.dart';
import '../../screens/metro_route_screen.dart';
import '../../screens/metro_station_picker_screen.dart';
import '../../theme/app_theme.dart';
import '../../theme/glass_theme.dart';
import '../../utils/haptics.dart';
import '../glass_container.dart';
import '../glass_surface.dart';
import '../liquid_glass_button.dart';

/// Metro search card & results displayed on the Home screen when the user
/// switches the search toggle to `Metro`.
class MetroSearchSection extends ConsumerStatefulWidget {
  const MetroSearchSection({super.key});

  @override
  ConsumerState<MetroSearchSection> createState() => _MetroSearchSectionState();
}

class _MetroSearchSectionState extends ConsumerState<MetroSearchSection> {
  String _selectedCityId = 'delhi_ncr';
  MetroStation? _fromStation;
  MetroStation? _toStation;
  List<MetroRouteOption> _routes = const <MetroRouteOption>[];
  bool _searched = false;
  bool _locating = false;
  String? _locateNote;

  MetroCity _resolveCity(MetroRepository repo) {
    return repo.cityById(_selectedCityId) ?? repo.cities.first;
  }

  void _selectCity(MetroCity city) {
    if (city.id == _selectedCityId) return;
    Haptics.selection();
    setState(() {
      _selectedCityId = city.id;
      _fromStation = null;
      _toStation = null;
      _routes = const <MetroRouteOption>[];
      _searched = false;
      _locateNote = null;
    });
  }

  Future<void> _detectNearestCity(MetroRepository repo) async {
    if (_locating) return;
    Haptics.selection();
    setState(() {
      _locating = true;
      _locateNote = null;
    });

    try {
      final svc = ref.read(nearestStationServiceProvider);
      await svc.find(forceRefresh: true);
      final fix = svc.lastFix;
      if (!mounted) return;

      if (fix == null) {
        setState(() {
          _locating = false;
          _locateNote = 'Location unavailable — pick a metro city manually.';
        });
        return;
      }

      final match = repo.nearestStation(fix.lat, fix.lng, maxKm: 60.0);
      if (match != null) {
        setState(() {
          _selectedCityId = match.city.id;
          _fromStation = match.station;
          _toStation = null;
          _routes = const <MetroRouteOption>[];
          _searched = false;
          _locating = false;
          _locateNote =
              'Nearest: ${match.station.name} (${match.distanceKm.toStringAsFixed(1)} km)';
        });
        return;
      }

      final nearCity = repo.nearestCity(fix.lat, fix.lng, maxKm: 80.0);
      setState(() {
        _locating = false;
        if (nearCity != null) {
          _selectedCityId = nearCity.id;
          _fromStation = null;
          _toStation = null;
          _routes = const <MetroRouteOption>[];
          _searched = false;
          _locateNote = 'Switched to ${nearCity.name}';
        } else {
          _locateNote = 'No operational metro within 80 km of your location.';
        }
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _locating = false;
          _locateNote = 'Could not detect location.';
        });
      }
    }
  }

  Future<void> _pickCity(MetroRepository repo) async {
    Haptics.selection();
    final picked = await showModalBottomSheet<MetroCity>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _MetroCitySheet(
        cities: repo.cities,
        selectedId: _selectedCityId,
      ),
    );
    if (picked != null) {
      _selectCity(picked);
    }
  }

  Future<void> _pickStation(MetroCity city, {required bool isFrom}) async {
    Haptics.selection();
    FocusManager.instance.primaryFocus?.unfocus();
    final picked = await Navigator.of(context).push<MetroStation>(
      CupertinoPageRoute(
        builder: (_) => MetroStationPickerScreen(
          city: city,
          title: isFrom ? 'Select boarding station' : 'Select destination',
          excludeStationId: isFrom ? _toStation?.id : _fromStation?.id,
        ),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isFrom) {
        _fromStation = picked;
      } else {
        _toStation = picked;
      }
      if (_fromStation != null && _toStation != null) {
        _routes = MetroRouter.findRoutes(
          city,
          fromStationId: _fromStation!.id,
          toStationId: _toStation!.id,
        );
        _searched = true;
      }
    });
  }

  void _swap(MetroCity city) {
    if (_fromStation == null && _toStation == null) return;
    Haptics.selection();
    setState(() {
      final tmp = _fromStation;
      _fromStation = _toStation;
      _toStation = tmp;
      if (_fromStation != null && _toStation != null) {
        _routes = MetroRouter.findRoutes(
          city,
          fromStationId: _fromStation!.id,
          toStationId: _toStation!.id,
        );
        _searched = true;
      }
    });
  }

  void _runSearch(MetroCity city) {
    Haptics.tap();
    if (_fromStation == null || _toStation == null) {
      setState(() => _locateNote = 'Pick both boarding and destination stations.');
      return;
    }
    setState(() {
      _locateNote = null;
      _routes = MetroRouter.findRoutes(
        city,
        fromStationId: _fromStation!.id,
        toStationId: _toStation!.id,
      );
      _searched = true;
    });
  }

  void _openLinesSheet(MetroCity city) {
    Haptics.selection();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _MetroLinesSheet(city: city),
    );
  }

  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    final repoAsync = ref.watch(metroRepositoryProvider);

    return repoAsync.when(
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: 28),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (e, _) => GlassSurface(
        radius: 18,
        blur: 18,
        strong: true,
        padding: const EdgeInsets.all(16),
        child: Text(
          'Could not load Indian metro data.',
          style: AppText.label.copyWith(color: g.textSecondary),
        ),
      ),
      data: (repo) {
        final city = _resolveCity(repo);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _citySelectorBar(g, repo, city),
            if (_locateNote != null) ...[
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  _locateNote!,
                  style: AppText.label.copyWith(
                    color: g.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            _stationFields(g, city),
            const SizedBox(height: 14),
            _findMetroButton(g, city),
            const SizedBox(height: 12),
            _quickActionsRow(g, city),
            if (_searched) ...[
              const SizedBox(height: 18),
              _resultsSection(g, city),
            ],
          ],
        );
      },
    );
  }

  Widget _citySelectorBar(
    GlassTheme g,
    MetroRepository repo,
    MetroCity city,
  ) {
    return Row(
      children: [
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _pickCity(repo),
            child: GlassSurface(
              radius: 16,
              blur: 18,
              strong: true,
              compact: true,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              child: Row(
                children: [
                  const Icon(
                    Icons.location_city_rounded,
                    size: 18,
                    color: GlassTheme.accentViolet,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          city.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.titleStrong.copyWith(
                            color: g.textPrimary,
                            fontSize: 14.5,
                          ),
                        ),
                        Text(
                          '${city.lines.length} lines · ${city.stations.length} stations',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.label.copyWith(
                            color: g.textMuted,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.keyboard_arrow_down_rounded, color: g.textMuted),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _detectNearestCity(repo),
          child: GlassSurface(
            radius: 16,
            blur: 18,
            strong: true,
            compact: true,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_locating)
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else
                  const Icon(
                    Icons.my_location_rounded,
                    size: 17,
                    color: GlassTheme.accentBlue,
                  ),
                const SizedBox(width: 6),
                Text(
                  'Nearest',
                  style: AppText.label.copyWith(
                    color: g.textPrimary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _stationFields(GlassTheme g, MetroCity city) {
    return Stack(
      children: [
        Column(
          children: [
            _stationFieldTile(
              g,
              label: 'FROM METRO',
              station: _fromStation,
              icon: Icons.trip_origin_rounded,
              iconColor: GlassTheme.accentViolet,
              onTap: () => _pickStation(city, isFrom: true),
            ),
            const SizedBox(height: 12),
            _stationFieldTile(
              g,
              label: 'TO METRO',
              station: _toStation,
              icon: Icons.place_rounded,
              iconColor: GlassTheme.accentBlue,
              onTap: () => _pickStation(city, isFrom: false),
            ),
          ],
        ),
        Positioned.fill(
          child: Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.only(right: 8),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _swap(city),
                child: GlassSurface(
                  radius: 999,
                  blur: 14,
                  strong: true,
                  padding: const EdgeInsets.all(10),
                  child: Icon(
                    Icons.swap_vert_rounded,
                    size: 20,
                    color: g.textPrimary,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _stationFieldTile(
    GlassTheme g, {
    required String label,
    required MetroStation? station,
    required IconData icon,
    required Color iconColor,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: GlassSurface(
        radius: 18,
        blur: 20,
        strong: true,
        compact: true,
        padding: const EdgeInsets.fromLTRB(16, 0, 54, 0),
        child: SizedBox(
          height: 60,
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
                      station == null ? 'Select metro station' : station.name,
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

  Widget _findMetroButton(GlassTheme g, MetroCity city) {
    return GlassSurface(
      radius: 999,
      blur: 16,
      padding: const EdgeInsets.all(3.5),
      child: LiquidGlassButton(
        onPressed: () => _runSearch(city),
        expand: true,
        cornerRadius: 999,
        gradient: const LinearGradient(
          colors: [Color(0xFF8B5CF6), Color(0xFF6366F1)],
        ),
        glowColor: const Color(0xFF8B5CF6),
        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 16),
        semanticLabel: 'Find Metro',
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.subway_rounded, size: 18, color: Colors.white),
            SizedBox(width: 8),
            Flexible(
              child: Text(
                'Find Metro',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _quickActionsRow(GlassTheme g, MetroCity city) {
    // Offer a one-tap popular corridor derived directly from the city's lines
    // alongside the Lines & Timings browser.
    final interchanges = city.stations
        .where((s) => s.isInterchange)
        .take(2)
        .toList(growable: false);
    final MetroStation? firstA = interchanges.isNotEmpty
        ? interchanges.first
        : city.stations.firstOrNull;
    final MetroStation? firstB = interchanges.length >= 2
        ? interchanges[1]
        : (city.stations.length >= 6 ? city.stations[5] : city.stations.lastOrNull);

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        ActionChip(
          avatar: const Icon(Icons.schedule_rounded, size: 15),
          label: const Text('Lines & Timings'),
          onPressed: () => _openLinesSheet(city),
        ),
        if (firstA != null && firstB != null && firstA.id != firstB.id)
          ActionChip(
            avatar: const Icon(Icons.bolt_rounded, size: 15),
            label: Text('${firstA.name} → ${firstB.name}'),
            onPressed: () {
              Haptics.selection();
              setState(() {
                _fromStation = firstA;
                _toStation = firstB;
                _routes = MetroRouter.findRoutes(
                  city,
                  fromStationId: firstA.id,
                  toStationId: firstB.id,
                );
                _searched = true;
                _locateNote = null;
              });
            },
          ),
      ],
    );
  }

  Widget _resultsSection(GlassTheme g, MetroCity city) {
    if (_routes.isEmpty) {
      return GlassSurface(
        radius: 18,
        blur: 18,
        strong: true,
        padding: const EdgeInsets.all(16),
        child: Text(
          'No connecting metro route found between these stations yet.',
          style: AppText.label.copyWith(color: g.textSecondary),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              'METRO ROUTES · ${_routes.length}',
              style: AppText.overline.copyWith(color: g.textMuted),
            ),
            const Spacer(),
            Text(
              'Scheduled timings',
              style: AppText.label.copyWith(color: g.textMuted, fontSize: 11.5),
            ),
          ],
        ),
        const SizedBox(height: 10),
        for (final r in _routes) ...[
          _MetroRouteCard(
            route: r,
            onTap: () {
              Haptics.tap();
              Navigator.of(context).push(
                CupertinoPageRoute(builder: (_) => MetroRouteScreen(route: r)),
              );
            },
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _MetroRouteCard extends StatelessWidget {
  const _MetroRouteCard({required this.route, required this.onTap});

  final MetroRouteOption route;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    final nextLabel = route.isOperatingNow && route.nextTrainInMin != null
        ? (route.nextTrainInMin == 0
            ? 'Arriving now'
            : 'Next in ~${route.nextTrainInMin} min')
        : route.scheduleNote;

    return GlassContainer(
      radius: 20,
      blurSigma: 0,
      strong: true,
      padding: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: GlassTheme.accentViolet.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      route.badgeLabel,
                      style: AppText.label.copyWith(
                        color: GlassTheme.accentViolet,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      nextLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.label.copyWith(
                        color: route.isOperatingNow
                            ? g.statusGreen
                            : GlassTheme.railAmber,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    '~${route.estimatedMinutes} min',
                    style: AppText.titleStrong.copyWith(
                      color: g.textPrimary,
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  for (var i = 0; i < route.legs.length; i++) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: route.legs[i].line.color.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: route.legs[i].line.color.withValues(alpha: 0.7),
                        ),
                      ),
                      child: Text(
                        route.legs[i].line.name,
                        style: AppText.label.copyWith(
                          color: g.textPrimary,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (i < route.legs.length - 1)
                      Icon(
                        Icons.arrow_forward_rounded,
                        size: 14,
                        color: g.textMuted,
                      ),
                  ],
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Text(
                    '${route.totalStops} stops · '
                    '${route.interchanges == 0 ? 'Direct' : '${route.interchanges} change${route.interchanges == 1 ? '' : 's'}'} · '
                    'Est. ₹${route.estimatedFareInr}',
                    style: AppText.label.copyWith(
                      color: g.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                  const Spacer(),
                  Icon(Icons.chevron_right_rounded, color: g.textMuted, size: 18),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MetroCitySheet extends StatefulWidget {
  const _MetroCitySheet({required this.cities, required this.selectedId});

  final List<MetroCity> cities;
  final String selectedId;

  @override
  State<_MetroCitySheet> createState() => _MetroCitySheetState();
}

class _MetroCitySheetState extends State<_MetroCitySheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    final filtered = _query.trim().isEmpty
        ? widget.cities
        : widget.cities
            .where(
              (c) =>
                  c.name.toLowerCase().contains(_query.trim().toLowerCase()) ||
                  c.state.toLowerCase().contains(_query.trim().toLowerCase()),
            )
            .toList(growable: false);

    return DraggableScrollableSheet(
      initialChildSize: 0.75,
      minChildSize: 0.45,
      maxChildSize: 0.92,
      expand: false,
      builder: (context, scrollCtrl) {
        return GlassContainer(
          radius: 26,
          blurSigma: 24,
          strong: true,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            children: [
              Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: g.textMuted.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Indian Metro Networks (${widget.cities.length})',
                style: AppText.titleStrong.copyWith(
                  color: g.textPrimary,
                  fontSize: 17,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                onChanged: (v) => setState(() => _query = v),
                style: AppText.label.copyWith(color: g.textPrimary, fontSize: 14.5),
                decoration: InputDecoration(
                  prefixIcon: Icon(Icons.search_rounded, color: g.textMuted),
                  hintText: 'Search city or state…',
                  hintStyle: AppText.label.copyWith(color: g.textMuted),
                  filled: true,
                  fillColor: g.fillStrong.withValues(alpha: 0.4),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: ListView.separated(
                  controller: scrollCtrl,
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 6),
                  itemBuilder: (context, i) {
                    final c = filtered[i];
                    final selected = c.id == widget.selectedId;
                    return ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      tileColor: selected
                          ? GlassTheme.accentViolet.withValues(alpha: 0.16)
                          : null,
                      title: Text(
                        c.name,
                        style: AppText.titleStrong.copyWith(
                          color: g.textPrimary,
                          fontSize: 15,
                        ),
                      ),
                      subtitle: Text(
                        '${c.operatorName} · ${c.lines.length} lines · ${c.stations.length} stations',
                        style: AppText.label.copyWith(
                          color: g.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                      trailing: selected
                          ? const Icon(
                              Icons.check_circle_rounded,
                              color: GlassTheme.accentViolet,
                            )
                          : Icon(Icons.chevron_right_rounded, color: g.textMuted),
                      onTap: () => Navigator.of(context).pop(c),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _MetroLinesSheet extends StatelessWidget {
  const _MetroLinesSheet({required this.city});

  final MetroCity city;

  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    return DraggableScrollableSheet(
      initialChildSize: 0.72,
      minChildSize: 0.45,
      maxChildSize: 0.92,
      expand: false,
      builder: (context, scrollCtrl) {
        return GlassContainer(
          radius: 26,
          blurSigma: 24,
          strong: true,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: g.textMuted.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                '${city.name} · Lines & Timings',
                style: AppText.titleStrong.copyWith(
                  color: g.textPrimary,
                  fontSize: 17,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${city.operatorName} · Fare ₹${city.minFareInr}–₹${city.maxFareInr}',
                style: AppText.label.copyWith(
                  color: g.textSecondary,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: ListView.separated(
                  controller: scrollCtrl,
                  itemCount: city.lines.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, i) {
                    final line = city.lines[i];
                    final sched = MetroScheduleService.evaluateLine(line);
                    final firstStation = line.stationIds.isNotEmpty
                        ? city.stationById(line.stationIds.first)?.name ?? ''
                        : '';
                    final lastStation = line.stationIds.isNotEmpty
                        ? city.stationById(line.stationIds.last)?.name ?? ''
                        : '';
                    return GlassContainer(
                      radius: 16,
                      blurSigma: 0,
                      strong: true,
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          Container(
                            width: 8,
                            height: 44,
                            decoration: BoxDecoration(
                              color: line.color,
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${line.name} (${line.stationIds.length} stations)',
                                  style: AppText.titleStrong.copyWith(
                                    color: g.textPrimary,
                                    fontSize: 14,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '$firstStation ↔ $lastStation',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppText.label.copyWith(
                                    color: g.textSecondary,
                                    fontSize: 12,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'First ${sched.firstTrain} · Last ${sched.lastTrain} · ${sched.note}',
                                  style: AppText.label.copyWith(
                                    color: g.textMuted,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
