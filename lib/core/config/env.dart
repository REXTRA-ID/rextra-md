class Env {
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:8080/api/v1',
  );

  /// Alamat emulator Firebase saat pengembangan; kosong berarti project asli.
  static const String firebaseEmulatorHost =
      String.fromEnvironment('FIREBASE_EMULATOR_HOST');
}
