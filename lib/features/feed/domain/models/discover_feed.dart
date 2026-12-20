class JikanDiscoverFeed {
  const JikanDiscoverFeed({
    required this.source,
    required this.page,
    required this.hasNext,
    required this.sections,
  });

  final String source;
  final int page;
  final bool hasNext;
  final List<JikanDiscoverSection> sections;

  factory JikanDiscoverFeed.fromJson(Map<String, dynamic> json) {
    final raw = (json['sections'] as List?) ?? const [];
    return JikanDiscoverFeed(
      source: json['source'] as String? ?? 'KIZUNA',
      page: (json['page'] as num?)?.toInt() ?? 1,
      hasNext: json['has_next'] as bool? ?? false,
      sections: raw
          .cast<Map<String, dynamic>>()
          .map(JikanDiscoverSection.fromJson)
          .toList(growable: false),
    );
  }

  JikanDiscoverFeed merge(JikanDiscoverFeed next) {
    final merged = <String, JikanDiscoverSection>{
      for (final section in sections) section.title: section,
    };
    for (final section in next.sections) {
      final existing = merged[section.title];
      merged[section.title] = existing == null
          ? section
          : JikanDiscoverSection(
              title: existing.title,
              subtitle: existing.subtitle,
              items: [...existing.items, ...section.items],
            );
    }
    return JikanDiscoverFeed(
      source: source,
      page: next.page,
      hasNext: next.hasNext,
      sections: merged.values.toList(growable: false),
    );
  }
}

class JikanDiscoverSection {
  const JikanDiscoverSection({
    required this.title,
    required this.items,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final List<JikanDiscoverItem> items;

  factory JikanDiscoverSection.fromJson(Map<String, dynamic> json) {
    final raw = (json['items'] as List?) ?? const [];
    return JikanDiscoverSection(
      title: json['title'] as String? ?? 'Discover',
      subtitle: json['subtitle'] as String?,
      items: raw
          .cast<Map<String, dynamic>>()
          .map(JikanDiscoverItem.fromJson)
          .toList(growable: false),
    );
  }
}

class JikanDiscoverItem {
  const JikanDiscoverItem({
    required this.kind,
    required this.malId,
    required this.title,
    this.animeTitle,
    this.imageUrl,
    this.url,
    this.synopsis,
    this.status,
    this.episodes,
    this.score,
    this.year,
    this.excerpt,
    this.date,
    this.author,
  });

  final String kind;
  final int malId;
  final String title;
  final String? animeTitle;
  final String? imageUrl;
  final String? url;
  final String? synopsis;
  final String? status;
  final int? episodes;
  final double? score;
  final int? year;
  final String? excerpt;
  final String? date;
  final String? author;

  bool get isNews => kind == 'news';

  factory JikanDiscoverItem.fromJson(Map<String, dynamic> json) {
    return JikanDiscoverItem(
      kind: json['kind'] as String? ?? 'anime',
      malId: (json['mal_id'] as num?)?.toInt() ?? 0,
      title: json['title'] as String? ?? 'Untitled',
      animeTitle: json['anime_title'] as String?,
      imageUrl: json['image_url'] as String?,
      url: json['url'] as String?,
      synopsis: json['synopsis'] as String?,
      status: json['status'] as String?,
      episodes: (json['episodes'] as num?)?.toInt(),
      score: (json['score'] as num?)?.toDouble(),
      year: (json['year'] as num?)?.toInt(),
      excerpt: json['excerpt'] as String?,
      date: json['date'] as String?,
      author: json['author'] as String?,
    );
  }
}
