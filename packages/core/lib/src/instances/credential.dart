final class Credential {
  const Credential({
    this.apiKey,
    this.username,
    this.password,
    this.basicUser,
    this.basicPassword,
    this.sessionCookie,
    this.customHeaders = const {},
  });

  final String? apiKey;

  final String? username;

  final String? password;

  final String? basicUser;

  final String? basicPassword;

  final Map<String, String> customHeaders;

  final String? sessionCookie;
}
