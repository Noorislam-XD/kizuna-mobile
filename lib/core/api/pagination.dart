// Typed envelopes that mirror the backend's `app/schemas/common.py`
// (`Page[T]`, `CursorPage[T]`, `CountResponse`).
//
// API list endpoints in Kizuna return these envelopes for paginated/cursor
// data; bounded sets such as achievements are parsed directly where used.

class Page<T> {
  const Page({
    required this.items,
    required this.total,
    required this.limit,
    required this.offset,
  });

  final List<T> items;
  final int total;
  final int limit;
  final int offset;

  bool get hasMore => offset + items.length < total;

  static Page<T> fromJson<T>(
    Map<String, dynamic> json,
    T Function(Map<String, dynamic>) parse,
  ) {
    final raw = (json['items'] as List?) ?? const [];
    return Page<T>(
      items: raw
          .cast<Map<String, dynamic>>()
          .map(parse)
          .toList(growable: false),
      total: (json['total'] as num?)?.toInt() ?? 0,
      limit: (json['limit'] as num?)?.toInt() ?? raw.length,
      offset: (json['offset'] as num?)?.toInt() ?? 0,
    );
  }
}

class CursorPage<T> {
  const CursorPage({required this.items, this.nextCursor});

  final List<T> items;
  final String? nextCursor;

  bool get hasMore => nextCursor != null;

  static CursorPage<T> fromJson<T>(
    Map<String, dynamic> json,
    T Function(Map<String, dynamic>) parse,
  ) {
    final raw = (json['items'] as List?) ?? const [];
    return CursorPage<T>(
      items: raw
          .cast<Map<String, dynamic>>()
          .map(parse)
          .toList(growable: false),
      nextCursor: json['next_cursor'] as String?,
    );
  }
}

class CountResponse {
  const CountResponse({required this.count});

  final int count;

  factory CountResponse.fromJson(Map<String, dynamic> json) =>
      CountResponse(count: (json['count'] as num?)?.toInt() ?? 0);
}
