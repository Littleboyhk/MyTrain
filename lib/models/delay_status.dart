import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Live running status of the train, mapped to the app's semantic colors.
enum DelayStatus {
  onTime,
  delayed,
  cancelled,
  notStarted;

  Color get color => switch (this) {
    DelayStatus.onTime => AppColors.onTime,
    DelayStatus.delayed => AppColors.delayed,
    DelayStatus.cancelled => AppColors.cancelled,
    DelayStatus.notStarted => AppColors.info,
  };

  IconData get icon => switch (this) {
    DelayStatus.onTime => Icons.check_circle_rounded,
    DelayStatus.delayed => Icons.schedule_rounded,
    DelayStatus.cancelled => Icons.cancel_rounded,
    DelayStatus.notStarted => Icons.schedule_rounded,
  };

  String label(int delayMinutes) => switch (this) {
    DelayStatus.onTime => 'On time',
    DelayStatus.delayed => 'Delayed $delayMinutes min',
    DelayStatus.cancelled => 'Cancelled',
    DelayStatus.notStarted => 'Not started',
  };
}
