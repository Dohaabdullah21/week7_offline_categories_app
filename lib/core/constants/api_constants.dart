abstract final class ApiConstants {
  static const baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://testapi13.runasp.net',
  );

  static const register = '/register';
  static const login = '/login';
  static const refresh = '/refresh';
  static const categories = '/api/Categories';
  static const expectedSessionGeneration = 'expectedSessionGeneration';
  static const protectedRequest = 'requiresAuth';
}
