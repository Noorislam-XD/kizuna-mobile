import 'package:flutter/material.dart';
import 'core/theme/app_theme.dart';
import 'features/tracking/domain/models/tracking_entry.dart';
import 'features/tracking/presentation/widgets/tracking_progress_bar.dart';

class Demo extends StatelessWidget {
  const Demo({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        theme: AppTheme.dark(),
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          appBar: AppBar(title: const Text('Kizuna - Offline preview')),
          body: ListView(padding: const EdgeInsets.all(16), children: const [
            Text('Watching',
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
            Text('Sample titles - Changes reset on restart'),
            SizedBox(height: 16),
            Sample('The Last Summer Train', 3, 12),
            Sample('Cloud Garden', 9, 10),
            Sample('Midnight Observatory', 0, 24),
          ]),
        ),
      );
}

class Sample extends StatefulWidget {
  const Sample(this.title, this.start, this.total, {super.key});
  final String title;
  final int start, total;
  @override
  State<Sample> createState() => _SampleState();
}

class _SampleState extends State<Sample> {
  late int count = widget.start;
  @override
  Widget build(BuildContext context) {
    final done = count == widget.total;
    final entry = TrackingEntry.fromJson({
      'id': widget.title,
      'user_id': 'demo',
      'anilist_id': 0,
      'created_at': '2026-01-01',
      'updated_at': '2026-01-01',
      'status': done ? 'completed' : 'watching',
      'progress': count,
      'anime': {
        'anilist_id': 0,
        'title_english': widget.title,
        'episodes': widget.total
      },
    });
    return Card(
        child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(entry.displayTitle,
                    style: Theme.of(context).textTheme.titleMedium),
                Row(children: [
                  Expanded(
                      child: Text(done
                          ? 'Completed'
                          : 'Episode $count of ${widget.total}')),
                  IconButton(
                      tooltip: 'Previous episode',
                      onPressed:
                          count == 0 ? null : () => setState(() => count--),
                      icon: const Icon(Icons.remove)),
                  IconButton(
                      tooltip: 'Next episode',
                      onPressed: done ? null : () => setState(() => count++),
                      icon: const Icon(Icons.add)),
                ]),
                TrackingProgressBar(entry: entry),
              ],
            )));
  }
}
