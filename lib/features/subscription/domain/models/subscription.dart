class Subscription {
  const Subscription({
    this.id,
    this.userId,
    required this.tier,
    required this.status,
    this.currentPeriodEnd,
    this.createdAt,
    this.updatedAt,
  });

  final String? id;
  final String? userId;
  final String tier;
  final String status;
  final DateTime? currentPeriodEnd;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isActive => status == 'active';

  factory Subscription.fromJson(Map<String, dynamic> json) => Subscription(
        id: json['id'] as String?,
        userId: json['user_id'] as String?,
        tier: json['tier'] as String? ?? 'free',
        status: json['status'] as String? ?? 'inactive',
        currentPeriodEnd: json['current_period_end'] == null
            ? null
            : DateTime.parse(json['current_period_end'] as String),
        createdAt: json['created_at'] == null
            ? null
            : DateTime.parse(json['created_at'] as String),
        updatedAt: json['updated_at'] == null
            ? null
            : DateTime.parse(json['updated_at'] as String),
      );
}
