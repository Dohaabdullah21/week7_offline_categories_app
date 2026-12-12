class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode, this.problem});

  static const invalidResponse = ApiException(
    'The server returned an unexpected response.',
  );

  final String message;
  final int? statusCode;
  final ProblemDetails? problem;

  static String messageFor(Object error) => error is ApiException
      ? error.message
      : 'Something went wrong. Please try again.';
}

class ProblemDetails {
  const ProblemDetails({
    this.type,
    this.title,
    this.status,
    this.detail,
    this.instance,
    this.errors = const {},
  });

  final String? type;
  final String? title;
  final int? status;
  final String? detail;
  final String? instance;
  final Map<String, List<String>> errors;

  factory ProblemDetails.fromJson(Map<dynamic, dynamic> json) {
    String? field(String key) {
      final value = json[key];
      return value is String && value.trim().isNotEmpty ? value.trim() : null;
    }

    final errors = <String, List<String>>{};
    final rawErrors = json['errors'];
    if (rawErrors is Map) {
      for (final entry in rawErrors.entries) {
        final value = entry.value;
        if (entry.key is String && value is List) {
          final messages = value
              .whereType<String>()
              .map((message) => message.trim())
              .where((message) => message.isNotEmpty)
              .toList();
          if (messages.isNotEmpty) errors[entry.key as String] = messages;
        }
      }
    }

    final status = json['status'];
    return ProblemDetails(
      type: field('type'),
      title: field('title'),
      status: status is int ? status : null,
      detail: field('detail'),
      instance: field('instance'),
      errors: errors,
    );
  }
}
