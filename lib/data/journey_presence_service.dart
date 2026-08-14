import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/supabase_config.dart';
import 'anon_id.dart';

/// Identifies one chat room, which is one train RUN — never a train number on its
/// own.
///
/// The same number is a different journey tomorrow, so a number-only room would
/// pool every rider of every day into one count. That is exactly the inflated
/// "18 co-passengers online" that was reported, and both parts are required here
/// so the mistake cannot be made again. Same record-typedef shape as [TrainKey]
/// in `train_status_service.dart`.
typedef JourneyPresenceKey = ({String trainNumber, String journeyDate});

/// Whether a room's headcount is knowable right now.
enum JourneyPresenceStatus {
  /// The channel is being established. No count exists yet.
  connecting,

  /// Joined, and [JourneyPresence.coPassengers] is a real count.
  live,

  /// No channel — offline, no backend configured, or the handshake failed. There
  /// is no honest number to show, and the UI must show none.
  unavailable,
}

/// How many riders are in one journey's room, or the reason there is no number.
///
/// THE NON-LIVE STATES CARRY NO COUNT, deliberately: [coPassengers] is 0 for both
/// so a caller that forgets to check [isLive] renders "0" rather than a stale or
/// invented figure. The UI is expected to check [isLive] and show words instead.
@immutable
class JourneyPresence {
  /// A joined channel. [total] counts everyone in the room including this device;
  /// [coPassengers] counts everyone else.
  const JourneyPresence.live({required this.total, required this.coPassengers})
      : status = JourneyPresenceStatus.live;

  const JourneyPresence.connecting()
      : status = JourneyPresenceStatus.connecting,
        total = 0,
        coPassengers = 0;

  const JourneyPresence.unavailable()
      : status = JourneyPresenceStatus.unavailable,
        total = 0,
        coPassengers = 0;

  final JourneyPresenceStatus status;

  /// Everyone in the room, this device included.
  final int total;

  /// Everyone in the room EXCEPT this device. Counting yourself as a
  /// co-passenger is how a solo rider ends up told they have company.
  final int coPassengers;

  /// The only state that may be rendered as a number.
  bool get isLive => status == JourneyPresenceStatus.live;

  @override
  bool operator ==(Object other) =>
      other is JourneyPresence &&
      other.status == status &&
      other.total == total &&
      other.coPassengers == coPassengers;

  @override
  int get hashCode => Object.hash(status, total, coPassengers);

  @override
  String toString() => switch (status) {
        JourneyPresenceStatus.live =>
          'JourneyPresence.live(total: $total, coPassengers: $coPassengers)',
        JourneyPresenceStatus.connecting => 'JourneyPresence.connecting()',
        JourneyPresenceStatus.unavailable => 'JourneyPresence.unavailable()',
      };
}

/// Who else is in this journey's chat room, over Supabase Realtime Presence.
///
/// WHY PRESENCE AND NOT A TABLE. The count answers "who is here right now", which
/// is the one question a database row is bad at: a row needs a heartbeat to write
/// and a sweeper to expire, and a rider who loses signal in a tunnel stays
/// "online" until the sweeper notices. Presence is held by the socket, so leaving
/// the room — or losing the connection — removes the rider without anyone having
/// to remember to.
///
/// WHAT IS BROADCAST. Presence payloads are visible to every other client in the
/// room, so the tracked payload carries a timestamp and nothing else. The
/// channel's presence key is the session anon id from [sessionAnonIdProvider] —
/// rotated per app run, never persisted, and never linked to a person. No name,
/// no coach, no seat, no location.
///
/// FAILURE IS A STATE, NOT AN EXCEPTION. Every failure path resolves to
/// [JourneyPresence.unavailable] rather than throwing: this decorates a chat
/// header, and it must never be able to break the sheet it sits in.
class JourneyPresenceService {
  /// Subclassed by the fake in `journey_chat_header_fit_test.dart`, so this stays
  /// a plain zero-argument constructor.
  JourneyPresenceService();

  /// How long the socket gets to produce a first presence sync before the header
  /// gives up and says nothing. Realtime reports `timedOut` on its own schedule;
  /// this bounds the "connecting" shimmer to something a passenger will wait out.
  static const Duration handshakeTimeout = Duration(seconds: 8);

  /// The Realtime topic for one journey.
  ///
  /// The date is part of the topic, which is what keeps today's riders out of
  /// tomorrow's room — asserted in `journey_chat_header_fit_test.dart`
  /// ('the presence topic').
  static String topicFor(JourneyPresenceKey key) =>
      'journey-presence:${key.trainNumber}:${key.journeyDate}';

  SupabaseClient? get _client {
    if (!SupabaseConfig.isConfigured) return null;
    try {
      return Supabase.instance.client;
    } catch (_) {
      // Not initialised — a widget test, or `main()` failed to bring it up.
      return null;
    }
  }

  /// Live headcount for one journey.
  ///
  /// [presenceKey] identifies THIS device inside the room. Riders are counted by
  /// distinct presence key, so a rider with the sheet open twice counts once.
  Stream<JourneyPresence> presenceStream(
    JourneyPresenceKey key, {
    required String presenceKey,
  }) {
    final client = _client;
    if (client == null) {
      return Stream<JourneyPresence>.value(const JourneyPresence.unavailable());
    }

    late final StreamController<JourneyPresence> controller;
    RealtimeChannel? channel;
    Timer? handshake;
    var cancelled = false;

    void emit(JourneyPresence presence) {
      if (cancelled || controller.isClosed) return;
      controller.add(presence);
    }

    void publishCount() {
      final ch = channel;
      if (ch == null) return;
      handshake?.cancel();
      // Distinct keys, not payloads: one rider with two open sheets shares a key
      // and appears as one entry holding two presences.
      final riders = ch.presenceState().map((s) => s.key).toSet().length;
      emit(JourneyPresence.live(
        total: riders,
        coPassengers: riders > 0 ? riders - 1 : 0,
      ));
    }

    controller = StreamController<JourneyPresence>(
      onListen: () {
        emit(const JourneyPresence.connecting());
        try {
          final ch = client.channel(
            topicFor(key),
            opts: RealtimeChannelConfig(key: presenceKey),
          );
          channel = ch;
          handshake = Timer(handshakeTimeout, () {
            debugPrint('[Presence] no sync within $handshakeTimeout for '
                '${key.trainNumber}/${key.journeyDate}');
            emit(const JourneyPresence.unavailable());
          });

          ch
              .onPresenceSync((_) => publishCount())
              .onPresenceJoin((_) => publishCount())
              .onPresenceLeave((_) => publishCount())
              .subscribe((status, error) async {
            switch (status) {
              case RealtimeSubscribeStatus.subscribed:
                try {
                  // Announces this device. Timestamp only — see the class doc.
                  await ch.track(<String, dynamic>{
                    'online_at': DateTime.now().toUtc().toIso8601String(),
                  });
                } catch (e) {
                  debugPrint('[Presence] track failed: $e');
                  emit(const JourneyPresence.unavailable());
                }
              case RealtimeSubscribeStatus.channelError:
              case RealtimeSubscribeStatus.timedOut:
                debugPrint('[Presence] $status for ${key.trainNumber}: $error');
                handshake?.cancel();
                emit(const JourneyPresence.unavailable());
              case RealtimeSubscribeStatus.closed:
                // Fires during our own teardown too, where `cancelled` has
                // already been set and [emit] is a no-op.
                handshake?.cancel();
                emit(const JourneyPresence.unavailable());
            }
          });
        } catch (e) {
          debugPrint('[Presence] could not open a channel: $e');
          handshake?.cancel();
          emit(const JourneyPresence.unavailable());
        }
      },
      onCancel: () async {
        cancelled = true;
        handshake?.cancel();
        final ch = channel;
        channel = null;
        if (ch == null) return;
        try {
          // Removing the channel untracks this device, so the other riders' counts
          // drop as soon as the sheet closes.
          await client.removeChannel(ch);
        } catch (e) {
          debugPrint('[Presence] teardown failed: $e');
        }
      },
    );

    return controller.stream;
  }
}

// ---------------------------------------------------------------------------
// Providers
// ---------------------------------------------------------------------------

final journeyPresenceServiceProvider =
    Provider<JourneyPresenceService>((ref) => JourneyPresenceService());

/// The room's headcount, one provider instance per journey.
///
/// AUTO-DISPOSE, AND THAT IS THE POINT. The socket is held for exactly as long as
/// something is watching: close the chat sheet and the channel is removed, which
/// is also how this device stops being counted in everyone else's header.
final journeyPresenceProvider = StreamProvider.autoDispose
    .family<JourneyPresence, JourneyPresenceKey>((ref, key) {
  final service = ref.watch(journeyPresenceServiceProvider);
  return service.presenceStream(
    key,
    presenceKey: ref.read(sessionAnonIdProvider),
  );
});
