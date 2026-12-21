class ApiException implements Exception {
  ApiException({
    required this.statusCode,
    required this.code,
    required this.message,
    this.details,
  });

  final int statusCode;
  final String code;
  final String message;
  final Object? details;

  @override
  String toString() => userMessage;

  String get userMessage {
    if (code == 'beta_closed') {
      return 'The Kizuna beta is closed for testing. Please try again later.';
    }
    if (code == 'network_error') {
      return 'Could not connect. Check your internet connection and try again.';
    }
    if (statusCode == 401 && code == 'authentication_error') {
      return message.isEmpty ? 'Invalid username/email or password.' : message;
    }
    if (statusCode == 401) return 'Please sign in again.';
    if (statusCode == 403 && message == 'Registration is invitation only') {
      return 'Registration is currently limited. Try guest mode or sign in to your existing account.';
    }
    if (statusCode == 403) return 'You do not have permission to do that.';
    if (statusCode == 404) return 'That item could not be found.';
    if (statusCode == 413) return 'Choose a smaller photo and try again.';
    if (statusCode == 429) return 'Please wait a minute before trying again.';
    if (statusCode == 409) return message;
    if (statusCode == 422) return _validationMessage();
    if (statusCode >= 500) {
      return 'Something went wrong on the server. Please try again soon.';
    }
    return message.isEmpty ? 'Request failed. Please try again.' : message;
  }

  String _validationMessage() {
    if (details is List) {
      Map? first;
      for (final item in details as List) {
        if (item is Map) {
          first = item;
          break;
        }
      }
      final msg = first?['msg'];
      if (msg != null) return msg.toString();
    }
    return message.isEmpty ? 'Please check the entered details.' : message;
  }

  factory ApiException.fromResponse(int statusCode, Object? data) {
    if (data is Map && data['error'] is Map) {
      final err = data['error'] as Map;
      return ApiException(
        statusCode: statusCode,
        code: (err['code'] ?? 'unknown').toString(),
        message: (err['message'] ?? 'Request failed').toString(),
        details: err['details'],
      );
    }
    return ApiException(
      statusCode: statusCode,
      code: 'unknown',
      message: data is Map && data['detail'] is String
          ? data['detail'] as String
          : data?.toString() ?? 'Request failed',
    );
  }
}
