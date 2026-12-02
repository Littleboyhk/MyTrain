import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/metro_repository.dart';
import '../models/metro_network.dart';
import '../theme/app_theme.dart';
import '../theme/glass_theme.dart';
import '../utils/haptics.dart';
import '../widgets/glass_container.dart';
import '../widgets/icon_action_button.dart';
import '../widgets/mesh_background.dart';

/// Searchable full-screen metro station picker for one [MetroCity].
///
/// Mirrors [StationPickerScreen]'s glass layout and zero-blur list rows for
/// smooth scrolling, while adding color-coded metro line badges and optional
/// line filtering.
class MetroStationPickerScreen extends ConsumerStatefulWidget {
  const MetroStationPickerScreen({
    super.key,
    required this.city,
    required this.title,
    this.excludeStationId,
  });

  final MetroCity city;
  final String title;
  final String? excludeStationId;

  @override
  ConsumerState<MetroStationPickerScreen> createState() =>
      _MetroStationPickerScreenState();
}

class _MetroStationPickerScreenState
    extends ConsumerState<MetroStationPickerScreen> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  String _query = '';
  String? _selectedLineId;

  @override
  void initState() {
    super.initState();
    _controller.addListener(() {
      if (_controller.text != _query) {
        setState(() => _query = _controller.text);
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _select(MetroStation station) {
    Haptics.selection();
    Navigator.of(context).pop(station);
  }

  @override
  Widget build(BuildContext context) {
    final repoAsync = ref.watch(metroRepositoryProvider);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          const Positioned.fill(child: MeshBackground()),
          SafeArea(
            child: Column(
              children: [
                _buildHeader(context),
                _buildLineChips(context),
                Expanded(
                  child: repoAsync.when(
                    loading: () => const Center(
                      child: CircularProgressIndicator(),
                    ),
                    error: (e, _) => Center(
                      child: Text(
                        'Could not load metro stations',
                        style: AppText.label.copyWith(
                          color: context.glass.textSecondary,
                        ),
                      ),
                    ),
                    data: (repo) => _buildResults(repo),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final g = context.glass;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconActionButton(
                icon: Icons.arrow_back_ios_new_rounded,
                onTap: () => Navigator.of(context).maybePop(),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.titleStrong.copyWith(
                        color: g.textPrimary,
                        fontSize: 18,
                      ),
                    ),
                    Text(
                      '${widget.city.name} · ${widget.city.stations.length} stations',
                      style: AppText.label.copyWith(
                        color: g.textMuted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          GlassContainer(
            radius: 16,
            blurSigma: 20,
            strong: true,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
            child: Row(
              children: [
                Icon(Icons.search_rounded, size: 19, color: g.textMuted),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _controller,
                    focusNode: _focusNode,
                    autofocus: true,
                    style: AppText.label.copyWith(
                      color: g.textPrimary,
                      fontSize: 15,
                    ),
                    decoration: InputDecoration(
                      border: InputBorder.none,
                      hintText: 'Search metro station or line…',
                      hintStyle: AppText.label.copyWith(color: g.textMuted),
                    ),
                  ),
                ),
                if (_query.isNotEmpty)
                  IconButton(
                    icon: Icon(Icons.close_rounded, size: 18, color: g.textMuted),
                    onPressed: _controller.clear,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLineChips(BuildContext context) {
    final g = context.glass;
    final lines = widget.city.lines;
    if (lines.length <= 1) return const SizedBox.shrink();

    return SizedBox(
      height: 44,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        itemCount: lines.length + 1,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          if (i == 0) {
            final selected = _selectedLineId == null;
            return _LineFilterChip(
              label: 'All lines',
              dotColor: GlassTheme.accentViolet,
              selected: selected,
              g: g,
              onTap: () {
                Haptics.selection();
                setState(() => _selectedLineId = null);
              },
            );
          }
          final line = lines[i - 1];
          return _LineFilterChip(
            label: line.name,
            dotColor: line.color,
            selected: _selectedLineId == line.id,
            g: g,
            onTap: () {
              Haptics.selection();
              setState(
                () => _selectedLineId =
                    _selectedLineId == line.id ? null : line.id,
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildResults(MetroRepository repo) {
    final g = context.glass;
    var items = repo.searchStations(widget.city, _query, limit: 120);
    if (_selectedLineId != null) {
      items = items
          .where((s) => s.lineIds.contains(_selectedLineId))
          .toList(growable: false);
    }
    if (widget.excludeStationId != null) {
      items = items
          .where((s) => s.id != widget.excludeStationId)
          .toList(growable: false);
    }

    if (items.isEmpty) {
      return Center(
        child: Text(
          'No matching metro stations',
          style: AppText.label.copyWith(color: g.textSecondary),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      physics: const BouncingScrollPhysics(),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, idx) {
        final st = items[idx];
        final lines = st.lineIds
            .map(widget.city.lineById)
            .whereType<MetroLine>()
            .toList(growable: false);
        return GlassContainer(
          radius: 18,
          blurSigma: 0,
          strong: true,
          padding: EdgeInsets.zero,
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => _select(st),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  SizedBox(
                    width: 28,
                    child: Wrap(
                      spacing: 3,
                      runSpacing: 3,
                      children: [
                        for (final l in lines.take(4))
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: l.color,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.7),
                                width: 1,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          st.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.titleStrong.copyWith(
                            color: g.textPrimary,
                            fontSize: 14.5,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          lines.map((l) => l.name).join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.label.copyWith(
                            color: g.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (st.isInterchange) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: GlassTheme.accentViolet.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: GlassTheme.accentViolet.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Text(
                        'Interchange',
                        style: AppText.label.copyWith(
                          color: g.textPrimary,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(width: 4),
                  Icon(Icons.north_east_rounded, size: 16, color: g.textMuted),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _LineFilterChip extends StatelessWidget {
  const _LineFilterChip({
    required this.label,
    required this.dotColor,
    required this.selected,
    required this.g,
    required this.onTap,
  });

  final String label;
  final Color dotColor;
  final bool selected;
  final GlassTheme g;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? dotColor.withValues(alpha: 0.22)
              : g.fillStrong.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? dotColor : g.border.withValues(alpha: 0.4),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: AppText.label.copyWith(
                color: g.textPrimary,
                fontSize: 12,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
