import 'package:flutter/foundation.dart';

import '../models/train_summary.dart';

/// Minutes since midnight for a `HH:MM` clock string, or null when the string
/// is absent or not a clock time.
///
/// Returns null — never 0 — for the `--:--` sentinel some mappers still emit
/// (`railkit_mappers.dart`, `saved_pnr_store.dart`), because "unknown" and
/// "midnight" must not collapse into the same value: a train with no timetable
/// would otherwise sort to the top of the list and read as already departed.
int? clockMinutes(String? hhmm) {
  if (hhmm == null) return null;
  final m = RegExp(r'^(\d{1,2}):(\d{2})').firstMatch(hhmm.trim());
  if (m == null) return null;
  final hours = int.parse(m.group(1)!);
  final minutes = int.parse(m.group(2)!);
  // A provider can hand back 25:70. Reject rather than fold it into the next
  // day, which would silently move a train's departure.
  if (hours > 23 || minutes > 59) return null;
  return hours * 60 + minutes;
}

/// Why a search result renders muted.
///
/// THE TWO REASONS ARE INDEPENDENT, ON PURPOSE. "This train already left" and
/// "this train doesn't run today" are different facts about a service and a
/// rider acts on them differently — the first means catch the next one, the
/// second means come back another day. They happen to share a visual treatment
/// (muted text) but they must not share a code path, or a schedule bug starts
/// presenting as a clock bug.
///
///  * [departed] is time-of-day sensitive and only ever true for a date that
///    has already started.
///  * [notRunningToday] is time-of-day *insensitive*: a train that doesn't run
///    today is dim at 06:00 and at 23:00 alike.
///
/// Both can be true at once. Neither is gated by the compact-results setting —
/// see `AppSettings.compactResults`.
@immutable
class ResultDimState {
  const ResultDimState({
    required this.departed,
    required this.notRunningToday,
  });

  /// Nothing is known to be in the past — the default for a future search.
  static const ResultDimState none =
      ResultDimState(departed: false, notRunningToday: false);

  /// The scheduled departure from the boarding station is earlier than now, for
  /// the date the list is showing.
  final bool departed;

  /// The running-days mask says this service does not operate today.
  ///
  /// Only ever computed against *today*, never against a future searched date,
  /// so the label that renders from it can honestly say "today". See
  /// [ResultDimState.of].
  final bool notRunningToday;

  /// Whether the card's text should render muted at all.
  bool get isDim => departed || notRunningToday;

  /// Resolves both flags for one result.
  ///
  /// [searchedDate] is the date the results list is filtered to, and null means
  /// the "All Dates" state. All Dates never marks anything as departed: the same
  /// service runs again tomorrow, so "this one already left" is not a fact about
  /// the row the user is looking at.
  ///
  /// [now] is injected rather than read from [DateTime.now] so the behaviour is
  /// testable at a fixed instant.
  factory ResultDimState.of({
    required TrainSummary train,
    required DateTime? searchedDate,
    required DateTime now,
  }) {
    final today = DateTime(now.year, now.month, now.day);

    // "Not running today" is always about today, including in All Dates where
    // there is no searched date to speak of. A future-dated search is not making
    // a claim about today, so it stays silent.
    final bool aboutToday = searchedDate == null || _sameDay(searchedDate, today);
    // `== false` and not `!= true`: an unknown mask returns null and must stay
    // unclaimed, matching how _applyFilters keeps mask-less trains in the list.
    final bool notRunning =
        aboutToday && train.runsOnWeekday(today.weekday) == false;

    return ResultDimState(
      departed: _hasDeparted(
        departure: train.departure,
        searchedDate: searchedDate,
        now: now,
        today: today,
      ),
      notRunningToday: notRunning,
    );
  }

  static bool _hasDeparted({
    required String? departure,
    required DateTime? searchedDate,
    required DateTime now,
    required DateTime today,
  }) {
    // All Dates: ambiguous by construction, so make no claim.
    if (searchedDate == null) return false;

    final day = DateTime(
      searchedDate.year,
      searchedDate.month,
      searchedDate.day,
    );
    // A future date has not started; nothing on it can have left.
    if (day.isAfter(today)) return false;
    // A past date is entirely behind us, whatever the clock says.
    if (day.isBefore(today)) return true;

    final departureMinutes = clockMinutes(departure);
    // No usable departure time: don't assert it left. A dimmed row is a claim,
    // and we can't back this one.
    if (departureMinutes == null) return false;

    return departureMinutes < now.hour * 60 + now.minute;
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  @override
  bool operator ==(Object other) =>
      other is ResultDimState &&
      other.departed == departed &&
      other.notRunningToday == notRunningToday;

  @override
  int get hashCode => Object.hash(departed, notRunningToday);

  @override
  String toString() =>
      'ResultDimState(departed: $departed, notRunningToday: $notRunningToday)';
}
