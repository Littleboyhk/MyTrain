import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/journey_presence_service.dart';
import '../theme/app_theme.dart';
import '../theme/glass_theme.dart';
import '../utils/haptics.dart';
import 'glass_container.dart';

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.senderName,
    required this.text,
    required this.timestamp,
    required this.isMe,
  });

  final String id;
  final String senderName;
  final String text;
  final String timestamp;
  final bool isMe;
}

/// Opens the Live Journey Co-Passenger Chat room sheet (verification bypassed for testing).
///
/// [journeyDate] (`YYYY-MM-DD`) scopes the room to one train RUN. Passing null is
/// allowed and means "no room": the header then shows no headcount at all, rather
/// than pooling every rider of this train number across every day. See
/// [JourneyPresenceKey].
Future<void> showJourneyChatSheet(
  BuildContext context, {
  required String trainNumber,
  required String trainName,
  String? journeyDate,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.60),
    builder: (ctx) => _JourneyChatSheetContent(
      trainNumber: trainNumber,
      trainName: trainName,
      journeyDate: journeyDate,
    ),
  );
}

class _JourneyChatSheetContent extends ConsumerStatefulWidget {
  const _JourneyChatSheetContent({
    required this.trainNumber,
    required this.trainName,
    required this.journeyDate,
  });

  final String trainNumber;
  final String trainName;

  /// `YYYY-MM-DD`, or null when the caller does not know which run this is.
  final String? journeyDate;

  @override
  ConsumerState<_JourneyChatSheetContent> createState() =>
      _JourneyChatSheetContentState();
}

class _JourneyChatSheetContentState
    extends ConsumerState<_JourneyChatSheetContent> {
  final TextEditingController _inputController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  bool _isFullScreen = false;

  final List<ChatMessage> _messages = [];

  void _sendMessage() {
    final text = _inputController.text.trim();
    if (text.isEmpty) return;

    Haptics.confirm();
    final now = DateTime.now();
    final timeStr =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    setState(() {
      _messages.add(
        ChatMessage(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          senderName: 'You (Me)',
          text: text,
          timestamp: timeStr,
          isMe: true,
        ),
      );
      _inputController.clear();
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  void dispose() {
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  /// Who else is in this room right now.
  ///
  /// NO DATE, NO ROOM. A chat room is a train RUN, and without a date there is
  /// nothing to scope a channel to — so this asks for none rather than opening one
  /// keyed on the train number alone, which would pool every rider of every day
  /// into one headcount.
  ///
  /// The conditional `ref.watch` is safe here: [_JourneyChatSheetContent.journeyDate]
  /// is final for the life of the sheet, so the branch cannot flip between builds.
  JourneyPresence _presence() {
    final date = widget.journeyDate;
    if (date == null) return const JourneyPresence.unavailable();

    final async = ref.watch(journeyPresenceProvider(
      (trainNumber: widget.trainNumber, journeyDate: date),
    ));
    return switch (async) {
      AsyncData(:final value) => value,
      AsyncError() => const JourneyPresence.unavailable(),
      _ => const JourneyPresence.connecting(),
    };
  }

  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final sheetHeight =
        MediaQuery.of(context).size.height * (_isFullScreen ? 0.92 : 0.72);

    return AnimatedPadding(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeInOut,
      padding: EdgeInsets.only(
        left: _isFullScreen ? 4 : 12,
        right: _isFullScreen ? 4 : 12,
        top: _isFullScreen ? 4 : 12,
        bottom: 12 + bottomInset,
      ),
      child: GlassContainer(
        radius: _isFullScreen ? 20 : 28,
        blurSigma: 24,
        strong: true,
        glow: true,
        padding: const EdgeInsets.all(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeInOut,
          height: sheetHeight,
          child: Column(
            children: [
              // Header
              _Header(
                trainNumber: widget.trainNumber,
                trainName: widget.trainName,
                presence: _presence(),
                isFullScreen: _isFullScreen,
                onToggleFullScreen: () {
                  Haptics.tap();
                  setState(() => _isFullScreen = !_isFullScreen);
                },
              ),
              const Divider(height: 20, color: Colors.white10),

              // Messages list
              Expanded(
                child: _messages.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.chat_bubble_outline_rounded,
                              size: 40,
                              color: g.textMuted.withValues(alpha: 0.5),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'No messages yet',
                              style: AppText.titleStrong.copyWith(
                                color: g.textPrimary,
                                fontSize: 15,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Be the first to send a message to co-passengers!',
                              style: AppText.label.copyWith(
                                color: g.textMuted,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      )
                    : ScrollConfiguration(
                        behavior:
                            ScrollConfiguration.of(context).copyWith(scrollbars: false),
                        child: ListView.builder(
                          controller: _scrollController,
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          itemCount: _messages.length,
                          itemBuilder: (ctx, idx) {
                            final msg = _messages[idx];
                            return _buildMessageBubble(ctx, msg);
                          },
                        ),
                      ),
              ),

              const SizedBox(height: 10),

              // Input bar
              Row(
                children: [
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: g.isDark
                            ? g.fill.withValues(alpha: 0.40)
                            : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: g.border.withValues(alpha: 0.30),
                        ),
                      ),
                      child: TextField(
                        controller: _inputController,
                        style: TextStyle(color: g.textPrimary, fontSize: 14),
                        onSubmitted: (_) => _sendMessage(),
                        decoration: InputDecoration(
                          hintText: 'Type a message to co-passengers…',
                          hintStyle:
                              TextStyle(color: g.textMuted, fontSize: 13.5),
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: _sendMessage,
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        gradient: GlassTheme.accent,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: GlassTheme.accentIndigo
                                .withValues(alpha: 0.40),
                            blurRadius: 10,
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.send_rounded,
                        size: 20,
                        color: Colors.white,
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

  Widget _buildMessageBubble(BuildContext context, ChatMessage msg) {
    final g = context.glass;
    final isDark = g.isDark;

    final senderColor = msg.isMe
        ? Colors.white.withValues(alpha: 0.90)
        : (isDark ? const Color(0xFFA78BFA) : const Color(0xFF6D28D9));

    final bubbleBg = msg.isMe
        ? null
        : (isDark
            ? g.fill.withValues(alpha: 0.45)
            : const Color(0xFFE2E8F0));

    final textColor = msg.isMe
        ? Colors.white
        : (isDark ? g.textPrimary : const Color(0xFF0F172A));

    final timestampColor = msg.isMe
        ? Colors.white.withValues(alpha: 0.70)
        : (isDark ? g.textMuted : const Color(0xFF64748B));

    return Align(
      alignment: msg.isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.78,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          gradient: msg.isMe ? GlassTheme.accent : null,
          color: bubbleBg,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(msg.isMe ? 16 : 4),
            bottomRight: Radius.circular(msg.isMe ? 4 : 16),
          ),
          border: Border.all(
            color: msg.isMe
                ? Colors.transparent
                : g.border.withValues(alpha: 0.30),
          ),
        ),
        child: Column(
          crossAxisAlignment:
              msg.isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            Text(
              msg.senderName,
              style: TextStyle(
                color: senderColor,
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              msg.text,
              style: TextStyle(
                color: textColor,
                fontSize: 14,
                height: 1.35,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              msg.timestamp,
              style: TextStyle(
                color: timestampColor,
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ).animate().fadeIn(duration: 200.ms).slideY(begin: 0.1, end: 0),
    );
  }
}


/// The sheet's title bar: room identity on the left, the two controls on the
/// right.
///
/// WHY EVERY LINE HERE IS FLEXIBLE. Reported as "RIGHT OVERFLOWED BY 6.0 PIXELS"
/// while tracking 16525 CAPE SBC EXPRESS. The title was already `maxLines: 1` with
/// an ellipsis and so could not be the culprit — the overflow came from the
/// subtitle Row nested inside the same [Expanded], whose Text had no flexible
/// constraint and therefore demanded its full intrinsic width. Both lines now give
/// way; the 48dp controls never do. Pinned by journey_chat_header_fit_test.dart.
class _Header extends StatelessWidget {
  const _Header({
    required this.trainNumber,
    required this.trainName,
    required this.presence,
    required this.isFullScreen,
    required this.onToggleFullScreen,
  });

  final String trainNumber;
  final String trainName;
  final JourneyPresence presence;
  final bool isFullScreen;
  final VoidCallback onToggleFullScreen;

  /// The subtitle.
  ///
  /// A NUMBER ONLY WHEN THERE IS ONE. This line read "18 Co-passengers online"
  /// with the 18 written into the source, on every train, forever. Presence can
  /// fail — no backend, no signal, a refused channel — and when it does there is
  /// no honest figure to print, so the count is dropped rather than guessed.
  ///
  /// A solo rider is told they are alone instead of being counted as their own
  /// co-passenger.
  static String subtitleFor(JourneyPresence presence) {
    if (!presence.isLive) return 'Live Chat';
    final others = presence.coPassengers;
    if (others <= 0) return 'You\'re the first one here · Live Chat';
    if (others == 1) return '1 co-passenger online · Live Chat';
    return '$others co-passengers online · Live Chat';
  }

  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    // Green means "this count is live". Anything else and the dot goes quiet with
    // the number.
    final dotColor = presence.isLive ? const Color(0xFF34C759) : g.textMuted;

    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: GlassTheme.accentViolet.withValues(alpha: 0.20),
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.forum_rounded,
            size: 22,
            color: Colors.white,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$trainNumber $trainName',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.titleStrong.copyWith(
                  color: g.textPrimary,
                  fontSize: 16.5,
                ),
              ),
              Row(
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: dotColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  // THE LINE THAT OVERFLOWED. Flexible, and ellipsized.
                  Expanded(
                    child: Text(
                      subtitleFor(presence),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.label.copyWith(
                        color: g.textMuted,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: onToggleFullScreen,
          icon: Icon(
            isFullScreen
                ? Icons.fullscreen_exit_rounded
                : Icons.fullscreen_rounded,
            color: g.textMuted,
            size: 22,
          ),
          tooltip: isFullScreen ? 'Exit Fullscreen' : 'Fullscreen',
        ),
        IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: Icon(Icons.close_rounded, color: g.textMuted),
        ),
      ],
    );
  }
}
