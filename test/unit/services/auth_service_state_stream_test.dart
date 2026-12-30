import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:trainer_backend/clients/trainer.api.dart';
import 'package:trainer_backend/models/models.export.dart' hide Session;
import 'package:trainer_backend/services/auth.service.dart';

void main() {
  _authTest(
    'a refresh that fails offline keeps the athlete signed in, and the next refresh arrives',
    (WidgetTester tester) async {
      final _FakeAuthServer server = _FakeAuthServer()..answer = _offline;
      final _Recorder recorder = await _launchSignedIn(tester, server);

      await tester.pump(_longerThanARefresh);

      expect(server.refreshCount, greaterThan(0));
      expect(recorder.errors, isEmpty);
      expect(recorder.isClosed, isFalse);
      expect(recorder.states.last, isA<AppAuthenticated>());
      expect(AuthService.currentUser?.id, _userId);

      server.answer = _refreshed;
      await tester.pump(_longerThanARefresh);

      expect(
        recorder.states.last,
        isA<AppAuthenticated>().having(
          (AppAuthenticated state) => state.isTokenRefresh,
          'isTokenRefresh',
          isTrue,
        ),
      );
      expect(recorder.states.whereType<AppUnauthenticated>(), isEmpty);
    },
  );

  _authTest('a refused refresh token signs out, even after an offline period', (
    WidgetTester tester,
  ) async {
    final _FakeAuthServer server = _FakeAuthServer()..answer = _offline;
    final _Recorder recorder = await _launchSignedIn(tester, server);
    await tester.pump(_longerThanARefresh);
    expect(recorder.states.whereType<AppUnauthenticated>(), isEmpty);

    server.answer = _refused;
    await tester.pump(_longerThanARefresh);

    expect(recorder.states.last, isA<AppUnauthenticated>());
    expect(AuthService.currentUser, isNull);
  });

  _authTest('an unexpected error is received, and later events still arrive', (
    WidgetTester tester,
  ) async {
    final _FakeAuthServer server = _FakeAuthServer()..answer = _unreadable;
    final _Recorder recorder = await _launchSignedIn(tester, server);
    await tester.pump(_longerThanARefresh);
    expect(recorder.errors, isNotEmpty);
    expect(recorder.errors, everyElement(isA<FormatException>()));

    server.answer = _refreshed;
    await tester.pump(_longerThanARefresh);

    expect(
      recorder.states.last,
      isA<AppAuthenticated>().having(
        (AppAuthenticated state) => state.isTokenRefresh,
        'isTokenRefresh',
        isTrue,
      ),
    );
  });

  _authTest('a network error while signed out is received', (
    WidgetTester tester,
  ) async {
    final _FakeAuthServer server = _FakeAuthServer()..answer = _offline;
    final _Recorder recorder = await _launch(tester, server);
    expect(recorder.states.last, isA<AppUnauthenticated>());

    // Signing in from a refresh token: there is no session to keep.
    TrainerAPI.authManager.setSession('any').ignore();
    await tester.pump(_longerThanARefresh);

    expect(recorder.errors, <Matcher>[isA<AuthRetryableFetchException>()]);
  });
}

/// `testWidgets` for its fake clock: a refresh is retried for several seconds
/// before it fails.
void _authTest(
  String description,
  Future<void> Function(WidgetTester tester) body,
) => testWidgets(description, (WidgetTester tester) async {
  try {
    await body(tester);
  } finally {
    await _disposeBackend(tester);
  }
}, timeout: const Timeout(Duration(seconds: 30)));

/// Stops the refresh timer and the JSON isolate of Supabase. The isolate answers
/// in real time, its listeners run on the fake clock: both have to advance.
Future<void> _disposeBackend(WidgetTester tester) async {
  bool isDisposed = false;
  unawaited(Supabase.instance.dispose().then((_) => isDisposed = true));

  while (!isDisposed) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
}

const String _userId = 'athlete-1';

/// Covers the retries of one refresh and the wait before the next one.
const Duration _longerThanARefresh = Duration(seconds: 40);

typedef _Answer = Future<http.Response> Function(http.Request request);

/// Stands for the auth server: no request leaves the test.
class _FakeAuthServer {
  late _Answer answer;

  int refreshCount = 0;

  late final http.Client client = MockClient((http.Request request) {
    if (request.url.path.endsWith('/token')) refreshCount++;

    return answer(request);
  });
}

Future<http.Response> _offline(http.Request request) async =>
    throw http.ClientException('Failed host lookup', request.url);

Future<http.Response> _refreshed(http.Request request) async => _json(
  200,
  _session(expiresIn: const Duration(hours: 1), refreshToken: 'new'),
);

Future<http.Response> _refused(http.Request request) async =>
    _json(400, <String, Object?>{
      'code': 'refresh_token_not_found',
      'message': 'Invalid Refresh Token: Refresh Token Not Found',
    });

/// A success whose content is not a session.
Future<http.Response> _unreadable(http.Request request) async =>
    _json(200, <String, Object?>{'access_token': 42});

http.Response _json(int status, Object body) => http.Response(
  jsonEncode(body),
  status,
  headers: <String, String>{
    'content-type': 'application/json',
    'x-supabase-api-version': '2024-01-01',
  },
);

/// What a listener of [AuthService.onAuthStateChange] receives.
class _Recorder {
  final List<AppAuthState> states = <AppAuthState>[];
  final List<Object> errors = <Object>[];
  bool isClosed = false;
}

/// Launches the backend with a stored session whose access token has expired.
Future<_Recorder> _launchSignedIn(
  WidgetTester tester,
  _FakeAuthServer server,
) => _launch(
  tester,
  server,
  storedSession: jsonEncode(
    _session(expiresIn: const Duration(days: -1), refreshToken: 'old'),
  ),
);

Future<_Recorder> _launch(
  WidgetTester tester,
  _FakeAuthServer server, {
  String? storedSession,
}) async {
  await Supabase.initialize(
    url: 'https://auth.invalid',
    publishableKey: 'fake-key',
    httpClient: server.client,
    debug: false,
    authOptions: FlutterAuthClientOptions(
      localStorage: _MemoryStorage(storedSession),
      pkceAsyncStorage: _MemoryPkceStorage(),
      detectSessionInUri: false,
    ),
  );

  final _Recorder recorder = _Recorder();
  AuthService.onAuthStateChange.listen(
    recorder.states.add,
    onError: (Object error) => recorder.errors.add(error),
    onDone: () => recorder.isClosed = true,
  );

  await tester.pump();

  return recorder;
}

Map<String, Object?> _session({
  required Duration expiresIn,
  required String refreshToken,
}) {
  final int expiresAt =
      DateTime.now().add(expiresIn).millisecondsSinceEpoch ~/ 1000;

  return <String, Object?>{
    'access_token': _unsignedJwt(expiresAt),
    'token_type': 'bearer',
    'expires_in': expiresIn.inSeconds,
    'expires_at': expiresAt,
    'refresh_token': refreshToken,
    'user': <String, Object?>{
      'id': _userId,
      'aud': 'authenticated',
      'created_at': '2026-01-01T00:00:00Z',
      'app_metadata': <String, Object?>{},
      'user_metadata': <String, Object?>{},
    },
  };
}

String _unsignedJwt(int expiresAt) {
  String encode(Object part) =>
      base64Url.encode(utf8.encode(jsonEncode(part))).replaceAll('=', '');

  final String header = encode(<String, Object?>{'alg': 'HS256', 'typ': 'JWT'});
  final String payload = encode(<String, Object?>{
    'sub': _userId,
    'exp': expiresAt,
  });

  return '$header.$payload.c2ln';
}

class _MemoryStorage extends LocalStorage {
  _MemoryStorage(this._session);

  String? _session;

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> hasAccessToken() async => _session != null;

  @override
  Future<String?> accessToken() async => _session;

  @override
  Future<void> persistSession(String persistSessionString) async =>
      _session = persistSessionString;

  @override
  Future<void> removePersistedSession() async => _session = null;
}

class _MemoryPkceStorage extends GotrueAsyncStorage {
  final Map<String, String> _items = <String, String>{};

  @override
  Future<String?> getItem({required String key}) async => _items[key];

  @override
  Future<void> setItem({required String key, required String value}) async =>
      _items[key] = value;

  @override
  Future<void> removeItem({required String key}) async => _items.remove(key);
}
