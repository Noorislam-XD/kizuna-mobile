import 'package:flutter/material.dart';

import '../../domain/models/tracking_entry.dart';

/// Compact linear progress bar showing episode/chapter progress.
/// Returns [SizedBox.shrink] when the total is unknown.
class TrackingProgressBar extends StatelessWidget {
  const TrackingProgressBar({super.key, required this.entry});

  final TrackingEntry entry;

  @override
  Widget build(BuildContext context) {
    final total = entry.totalProgress;
    if (total == null || total <= 0) return const SizedBox.shrink();
    final pct = (entry.progress / total).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: LinearProgressIndicator(
          value: pct,
          minHeight: 4,
          backgroundColor:
              Theme.of(context).colorScheme.surfaceContainerHighest,
        ),
      ),
    );
  }
}
