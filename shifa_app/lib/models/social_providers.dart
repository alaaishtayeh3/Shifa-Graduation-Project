/// Which social sign-in buttons the server has set up (`GET /auth/providers`).
class SocialProviders {
  const SocialProviders({this.googleClientId, this.facebookAppId});

  factory SocialProviders.fromJson(Map<String, dynamic> json) {
    String? idOf(Object? provider, String key) {
      if (provider is! Map<String, dynamic> || provider['enabled'] != true) return null;
      final id = provider[key];
      return id is String && id.isNotEmpty ? id : null;
    }

    return SocialProviders(
      googleClientId: idOf(json['google'], 'clientId'),
      facebookAppId: idOf(json['facebook'], 'appId'),
    );
  }

  /// Nothing is shown: used while loading and when the server cannot be reached.
  static const none = SocialProviders();

  final String? googleClientId;
  final String? facebookAppId;

  bool get google => googleClientId != null;
  bool get facebook => facebookAppId != null;
  bool get any => google || facebook;
}
