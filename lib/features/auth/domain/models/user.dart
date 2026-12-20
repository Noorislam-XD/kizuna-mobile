/// User model.
///
/// `email` is optional because `UserPublic` (returned anywhere a user is
/// shown to others, e.g. as a post author) does not include it. The full
/// profile (`/api/v1/users/me`, `/api/v1/auth/me`) returns `UserPrivate`
/// which does carry `email`.
class User {
  const User({
    required this.id,
    required this.username,
    this.email,
    this.displayName,
    this.avatarUrl,
    this.bannerUrl,
    this.bio,
    this.isVerified = false,
    this.showcaseAnimeIds = const [],
    this.showcaseAchievementIds = const [],
    this.tier = 'free',
    this.isPremium = false,
  });

  final String id;
  final String username;
  final String? email;
  final String? displayName;
  final String? avatarUrl;
  final String? bannerUrl;
  final String? bio;
  final bool isVerified;
  final List<int> showcaseAnimeIds;
  final List<String> showcaseAchievementIds;
  final String tier;
  final bool isPremium;

  factory User.fromJson(Map<String, dynamic> json) => User(
        id: json['id'] as String,
        username: json['username'] as String,
        email: json['email'] as String?,
        displayName: json['display_name'] as String?,
        avatarUrl: json['avatar_url'] as String?,
        bannerUrl: json['banner_url'] as String?,
        bio: json['bio'] as String?,
        isVerified: json['is_verified'] as bool? ?? false,
        showcaseAnimeIds: ((json['showcase_anime_ids'] as List?) ?? const [])
            .map((e) => (e as num).toInt())
            .toList(growable: false),
        showcaseAchievementIds:
            ((json['showcase_achievement_ids'] as List?) ?? const [])
                .cast<String>(),
        tier: json['tier'] as String? ?? 'free',
        isPremium: json['is_premium'] as bool? ?? false,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'username': username,
        if (email != null) 'email': email,
        if (displayName != null) 'display_name': displayName,
        if (avatarUrl != null) 'avatar_url': avatarUrl,
        if (bannerUrl != null) 'banner_url': bannerUrl,
        if (bio != null) 'bio': bio,
        'is_verified': isVerified,
        'showcase_anime_ids': showcaseAnimeIds,
        'showcase_achievement_ids': showcaseAchievementIds,
        'tier': tier,
        'is_premium': isPremium,
      };
}

/// Mirrors the backend's `TokenPair` schema.
class TokenPair {
  const TokenPair({
    required this.accessToken,
    required this.refreshToken,
    required this.tokenType,
    required this.expiresIn,
  });

  final String accessToken;
  final String refreshToken;
  final String tokenType;
  final int expiresIn;

  factory TokenPair.fromJson(Map<String, dynamic> json) => TokenPair(
        accessToken: json['access_token'] as String,
        refreshToken: json['refresh_token'] as String,
        tokenType: json['token_type'] as String? ?? 'bearer',
        expiresIn: (json['expires_in'] as num?)?.toInt() ?? 0,
      );
}

/// Mirrors the backend's `AuthResponse` schema: `{user, tokens}`.
class AuthResponse {
  const AuthResponse({required this.user, required this.tokens});

  final User user;
  final TokenPair tokens;

  String get accessToken => tokens.accessToken;
  String get refreshToken => tokens.refreshToken;

  factory AuthResponse.fromJson(Map<String, dynamic> json) => AuthResponse(
        user: User.fromJson(json['user'] as Map<String, dynamic>),
        tokens: TokenPair.fromJson(json['tokens'] as Map<String, dynamic>),
      );
}
