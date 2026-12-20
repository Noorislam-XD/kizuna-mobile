import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../data/tracking_repository.dart';
import '../../domain/models/tracking_entry.dart';

/// Opens a modal bottom sheet for editing [entry].
/// Invalidates [trackingListProvider] on success.
Future<void> showEditTrackingSheet(BuildContext context, TrackingEntry entry) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _EditTrackingSheet(entry: entry),
  );
}

class _EditTrackingSheet extends ConsumerStatefulWidget {
  const _EditTrackingSheet({required this.entry});

  final TrackingEntry entry;

  @override
  ConsumerState<_EditTrackingSheet> createState() => _EditTrackingSheetState();
}

class _EditTrackingSheetState extends ConsumerState<_EditTrackingSheet> {
  late TrackingStatus _status;
  late int _progress;
  late double? _score;
  late final TextEditingController _notes;
  DateTime? _startedAt;
  DateTime? _finishedAt;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _status = widget.entry.status;
    _progress = widget.entry.progress;
    _score = widget.entry.score;
    _notes = TextEditingController(text: widget.entry.notes ?? '');
    _startedAt = widget.entry.startedAt;
    _finishedAt = widget.entry.finishedAt;
  }

  Future<void> _pickDate({required bool isStart}) async {
    final initial = (isStart ? _startedAt : _finishedAt) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isStart) {
        _startedAt = picked;
      } else {
        _finishedAt = picked;
      }
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final notesText = _notes.text.trim();
      await ref.read(trackingRepositoryProvider).update(
            widget.entry.id,
            status: _status,
            progress: _progress,
            score: _score,
            notes: notesText.isEmpty ? null : notesText,
            startedAt: _startedAt,
            finishedAt: _finishedAt,
          );
      ref.invalidate(trackingListProvider);
      ref.invalidate(mediaTrackingListProvider);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final viewInsets = MediaQuery.of(context).viewInsets.bottom;
    final title = widget.entry.displayTitle;
    final progressLabel =
        widget.entry.isManga ? 'Chapters read' : 'Episodes watched';
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 24 + viewInsets),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              maxLines: 2,
              overflow: TextOverflow.ellipsis),
          const SizedBox(height: 16),

          // Status picker
          Text('Status', style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 8),
          DropdownButtonFormField<TrackingStatus>(
            initialValue: _status,
            decoration: const InputDecoration(isDense: true),
            items: [
              for (final s in TrackingStatus.values)
                DropdownMenuItem(value: s, child: Text(s.label)),
            ],
            onChanged: (v) => setState(() => _status = v!),
          ),
          const SizedBox(height: 16),

          // Progress stepper
          Text(progressLabel, style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 8),
          Row(
            children: [
              IconButton.outlined(
                onPressed:
                    _progress > 0 ? () => setState(() => _progress--) : null,
                icon: const Icon(Icons.remove),
              ),
              const SizedBox(width: 12),
              Text('$_progress', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(width: 12),
              IconButton.outlined(
                onPressed: () => setState(() => _progress++),
                icon: const Icon(Icons.add),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Score slider (0–10, step 0.5)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Score', style: Theme.of(context).textTheme.labelLarge),
              if (_score != null)
                TextButton(
                  onPressed: () => setState(() => _score = null),
                  child: const Text('Clear'),
                ),
            ],
          ),
          Slider(
            value: _score ?? 0,
            min: 0,
            max: 10,
            divisions: 20,
            label: _score == null ? 'None' : _score!.toStringAsFixed(1),
            onChanged: (v) => setState(() => _score = v == 0 ? null : v),
          ),
          if (_score != null)
            Center(
              child: Text(
                _score!.toStringAsFixed(1),
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
          const SizedBox(height: 16),

          // Date pickers
          Row(
            children: [
              Expanded(
                child: _DateRow(
                  label: 'Started',
                  date: _startedAt,
                  onTap: () => _pickDate(isStart: true),
                  onClear: _startedAt == null
                      ? null
                      : () => setState(() => _startedAt = null),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _DateRow(
                  label: 'Finished',
                  date: _finishedAt,
                  onTap: () => _pickDate(isStart: false),
                  onClear: _finishedAt == null
                      ? null
                      : () => setState(() => _finishedAt = null),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Notes field
          Text('Notes', style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 8),
          TextField(
            controller: _notes,
            minLines: 2,
            maxLines: 5,
            maxLength: 2000,
            decoration: const InputDecoration(
              hintText: 'Personal notes, thoughts…',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 24),

          FilledButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Save'),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

class _DateRow extends StatelessWidget {
  const _DateRow({
    required this.label,
    required this.date,
    required this.onTap,
    this.onClear,
  });

  final String label;
  final DateTime? date;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 4),
        OutlinedButton(
          onPressed: onTap,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(40),
            padding: const EdgeInsets.symmetric(horizontal: 8),
          ),
          child: Row(
            children: [
              const Icon(Icons.calendar_today_outlined, size: 14),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  date == null
                      ? 'Set date'
                      : DateFormat.yMMMd().format(date!.toLocal()),
                  style: const TextStyle(fontSize: 13),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (onClear != null)
                GestureDetector(
                  onTap: onClear,
                  child: const Icon(Icons.close, size: 14),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
