import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Ağsız Supabase istemcisi: atılan istekleri kaydeder, yanıtı [handler]
/// verir. Oturumlu (`signedIn`) ise `Authorization` başlığına [accessToken]
/// girer.
class FakeSupabase {
  FakeSupabase(this.handler);

  static const userId = '00000000-0000-4000-8000-0000000000aa';

  final http.Response Function(http.Request request) handler;
  final requests = <http.Request>[];

  late final SupabaseClient client = SupabaseClient(
    'http://localhost',
    'anon',
    httpClient: MockClient((request) async {
      requests.add(request);
      final r = handler(request);
      return http.Response.bytes(
        r.bodyBytes,
        r.statusCode,
        request: request,
        headers: r.headers,
      );
    }),
  );

  /// Süresi dolmamış sahte JWT.
  static String accessToken() {
    String part(Map<String, Object?> map) =>
        base64Url.encode(utf8.encode(jsonEncode(map))).replaceAll('=', '');
    final exp =
        DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/
        1000;
    return '${part({'alg': 'HS256', 'typ': 'JWT'})}.'
        '${part({'sub': userId, 'role': 'authenticated', 'exp': exp})}.sig';
  }

  /// `/auth/v1/verify` gibi uçların döndürdüğü oturum gövdesi.
  static Map<String, Object?> sessionJson({String? phone}) => {
    'access_token': accessToken(),
    'token_type': 'bearer',
    'expires_in': 3600,
    'refresh_token': 'refresh',
    'user': {
      'id': userId,
      'aud': 'authenticated',
      'role': 'authenticated',
      'phone': phone,
      'app_metadata': <String, Object?>{},
      'user_metadata': <String, Object?>{},
      'created_at': '2026-11-01T00:00:00Z',
    },
  };

  /// İstemciye yerel oturum yükler (ağ yok).
  Future<void> signIn() async {
    await client.auth.recoverSession(jsonEncode(sessionJson()));
    requests.clear();
  }
}

http.Response jsonResponse(Object? body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);
