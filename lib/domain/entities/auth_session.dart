class AuthSession {
  const AuthSession({
    required this.accessToken,
    required this.userEmail,
    this.refreshToken,
  });

  final String accessToken;
  final String? refreshToken;
  final String userEmail;
}
