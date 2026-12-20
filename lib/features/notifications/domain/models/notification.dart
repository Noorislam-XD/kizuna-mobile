import '../../../auth/domain/models/user.dart';

class AppNotification {
  const AppNotification({
    required this.id,
    required this.kind,
    required this.message,
    required this.isRead,
    required this.createdAt,
    this.entityId,
    this.entityType,
    this.actor,
  });

  final String id;
  final String kind;
  final String message;
  final bool isRead;
  final DateTime createdAt;
  final String? entityId;
  final String? entityType;
  final User? actor;

  factory AppNotification.fromJson(Map<String, dynamic> json) =>
      AppNotification(
        id: json['id'] as String,
        kind: json['kind'] as String,
        message: json['message'] as String,
        isRead: (json['is_read'] as bool?) ?? false,
        createdAt: DateTime.parse(json['created_at'] as String),
        entityId: json['entity_id'] as String?,
        entityType: json['entity_type'] as String?,
        actor: json['actor'] == null
            ? null
            : User.fromJson(json['actor'] as Map<String, dynamic>),
      );

  AppNotification copyWith({bool? isRead}) => AppNotification(
        id: id,
        kind: kind,
        message: message,
        isRead: isRead ?? this.isRead,
        createdAt: createdAt,
        entityId: entityId,
        entityType: entityType,
        actor: actor,
      );
}
