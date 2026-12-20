class Env {
  static const inviteOnly = bool.fromEnvironment('INVITE_ONLY');
  static const apiBaseUrl = String.fromEnvironment('API_BASE_URL');
}
