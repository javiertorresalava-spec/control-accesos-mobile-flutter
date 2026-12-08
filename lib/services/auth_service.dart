import 'package:aad_oauth/aad_oauth.dart';
import 'package:aad_oauth/model/config.dart';
import '../global.dart';

class AuthService {
  static const String _tenant = "f239d15c-287d-4496-9001-acc8e5d5a3ec";
  static const String _clientId = "e54fd94e-aabf-47d4-afea-d27f168b005d";
  static const String _scope = "openid profile email User.Read";
  static const String _redirectUri = "msauth://com.controlaccesosjt.app";

  static Config _crearConfig({String? proveedor}) {
    return Config(
      tenant: _tenant,
      clientId: _clientId,
      scope: _scope,
      redirectUri: _redirectUri,
      navigatorKey: navigatorKey,
      domainHint: proveedor == "google" ? "google.com" : null,
      prompt: proveedor == "otro" ? "login" : "select_account",
      customParameters: const {},
    );
  }

  static final AadOAuth oauth = AadOAuth(_crearConfig());

  static Future<String?> login({String? proveedor}) async {
    final clienteOAuth = AadOAuth(_crearConfig(proveedor: proveedor));

    if (await clienteOAuth.hasCachedAccountInformation) {
      await clienteOAuth.logout();
    }

    await clienteOAuth.login();

    final idToken = await clienteOAuth.getIdToken();
    if (idToken != null && idToken.isNotEmpty) {
      return idToken;
    }

    return await clienteOAuth.getAccessToken();
  }

  static Future<void> logout() async {
    try {
      await oauth.logout();
    } catch (_) {}
  }
}