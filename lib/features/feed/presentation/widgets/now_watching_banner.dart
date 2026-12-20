import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../tracking/data/tracking_repository.dart';
import '../../../tracking/domain/models/tracking_entry.dart';
import 'create_post_sheet.dart' show showComposeWithAnime;

/// Shows a horizontally-scrollable strip of anime the current user is watching.
/// Tapping one opens the post composer pre-filled with that anime tag.
class NowWatchingBanner extends ConsumerWidget {
  const NowWatchingBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(trackingListProvider(TrackingStatus.watching));
    return async.when(
      data: (entries) {
        if (entries.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
              child: Text(
                'Now Watching — share a thought',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
            ),
            SizedBox(
              height: 100,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: entries.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (_, i) {
                  final e = entries[i];
                  final cover = e.anime?.coverImageUrl;
                  return GestureDetector(
                    onTap: () => showComposeWithAnime(context, ref, e),
                    child: SizedBox(
                      width: 65,
                      child: Column(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Stack(
                              children: [
                                SizedBox(
                                  width: 65,
                                  height: 75,
                                  child: cover == null
                                      ? const ColoredBox(
                                          color: Color(0xFFE0E0E0),
                                          child: Center(
                                              child: Icon(Icons.movie_outlined,
                                                  size: 24)),
                                        )
                                      : CachedNetworkImage(
                                          imageUrl: cover, fit: BoxFit.cover),
                                ),
                                Positioned(
                                  bottom: 4,
                                  right: 4,
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .primaryContainer,
                                      shape: BoxShape.circle,
                                    ),
                                    padding: const EdgeInsets.all(2),
                                    child: Icon(
                                      Icons.add_comment_outlined,
                                      size: 12,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onPrimaryContainer,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            e.anime?.displayTitle ?? '—',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 9),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const Divider(height: 16),
          ],
        );
      },
      error: (_, __) => const SizedBox.shrink(),
      loading: () => const SizedBox.shrink(),
    );
  }
}
