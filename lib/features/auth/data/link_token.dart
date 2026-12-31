import 'dart:convert';

/// Email pemilik tautan dari email REXTRA, supaya bisa langsung minta yang
/// baru. Isi token hanya dibaca, tidak dipercaya; server yang memutuskan.
String? emailInToken(String token) {
  try {
    final claims = jsonDecode(utf8
        .decode(base64Url.decode(base64Url.normalize(token.split('.')[1]))));
    final email = claims is Map ? claims['email'] : null;
    return email is String && email.isNotEmpty ? email : null;
  } catch (_) {
    return null;
  }
}
