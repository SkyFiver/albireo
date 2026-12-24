import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:cryptography/cryptography.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';

typedef Pilot = ({String id, String email, String nick});

abstract interface class AuthRepository {
  Future<Pilot?> restore();
  Future<({Pilot user, String? recovery})> register(
    String email,
    String password,
    String nick,
  );
  Future<Pilot> login(String email, String password);
  Future<void> reset(String email, String recovery, String password);
  Future<void> logout();
}

String _randomKey() =>
    base64UrlEncode(List.generate(18, (_) => Random.secure().nextInt(256)));
Future<String> _derive((String, String) args) async {
  final key = await Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: 600000,
    bits: 256,
  ).deriveKeyFromPassword(password: args.$1, nonce: utf8.encode(args.$2));
  return base64Encode(await key.extractBytes());
}

class DeviceAuth implements AuthRepository {
  final FlutterSecureStorage store;
  DeviceAuth([this.store = const FlutterSecureStorage()]);
  Future<Json?> _account(String email) async {
    final data = await store.read(key: 'pilot_$email');
    return data == null ? null : jsonDecode(data) as Json;
  }

  Pilot _pilot(Json j) => (
    id: j['id'] as String,
    email: j['email'] as String,
    nick: j['nick'] as String,
  );
  @override
  Future<Pilot?> restore() async {
    final email = await store.read(key: 'active');
    final j = email == null ? null : await _account(email);
    return j == null ? null : _pilot(j);
  }

  @override
  Future<({Pilot user, String? recovery})> register(
    String email,
    String password,
    String nick,
  ) async {
    if (await _account(email) != null)
      throw 'Эта почта уже зарегистрирована на устройстве.';
    final salt = _randomKey(), code = _randomKey();
    final j = {
      'id': _randomKey(),
      'nick': nick,
      'email': email,
      'salt': salt,
      'hash': await compute(_derive, (password, salt)),
      'code': code,
    };
    await store.write(key: 'pilot_$email', value: jsonEncode(j));
    await store.write(key: 'active', value: email);
    return (user: _pilot(j), recovery: code);
  }

  @override
  Future<Pilot> login(String email, String password) async {
    final j = await _account(email);
    if (j == null ||
        await compute(_derive, (password, j['salt'] as String)) != j['hash'])
      throw 'Неверная почта или пароль.';
    await store.write(key: 'active', value: email);
    return _pilot(j);
  }

  @override
  Future<void> reset(String email, String recovery, String password) async {
    final j = await _account(email);
    if (j == null || j['code'] != recovery)
      throw 'Проверь почту и код восстановления.';
    final salt = _randomKey();
    j['salt'] = salt;
    j['hash'] = await compute(_derive, (password, salt));
    await store.write(key: 'pilot_$email', value: jsonEncode(j));
  }

  @override
  Future<void> logout() => store.delete(key: 'active');
}

class CloudAuth implements AuthRepository {
  FirebaseAuth get auth => FirebaseAuth.instance;
  Pilot pilot(User u) => (
    id: 'cloud_${u.uid}',
    email: u.email ?? '',
    nick: u.displayName ?? 'Пилот',
  );
  @override
  Future<Pilot?> restore() async {
    final u = await auth.authStateChanges().first;
    return u == null ? null : pilot(u);
  }

  @override
  Future<({Pilot user, String? recovery})> register(
    String email,
    String password,
    String nick,
  ) async {
    final u = (await auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    )).user!;
    await u.updateDisplayName(nick);
    return (
      user: (id: 'cloud_${u.uid}', email: email, nick: nick),
      recovery: null,
    );
  }

  @override
  Future<Pilot> login(String email, String password) async => pilot(
    (await auth.signInWithEmailAndPassword(
      email: email,
      password: password,
    )).user!,
  );
  @override
  Future<void> reset(String email, String recovery, String password) =>
      auth.sendPasswordResetEmail(email: email);
  @override
  Future<void> logout() => auth.signOut();
}

abstract interface class ProfileRepository {
  Json read(String uid);
  Future<void> save(String uid, Json data);
}

class LocalProfiles implements ProfileRepository {
  final SharedPreferences prefs;
  LocalProfiles(this.prefs);
  @override
  Json read(String uid) => jsonDecode(prefs.getString('profile_$uid') ?? '{}');
  @override
  Future<void> save(String uid, Json data) async {
    if (!await prefs.setString('profile_$uid', jsonEncode(data)))
      throw StateError('Ошибка сохранения');
  }
}

abstract interface class RunRepository {
  List<DiveSummaryArgs> read(String uid);
  Future<void> append(String uid, DiveSummaryArgs result);
}

class LocalRuns implements RunRepository {
  final SharedPreferences prefs;
  LocalRuns(this.prefs);
  @override
  List<DiveSummaryArgs> read(String uid) =>
      (prefs.getStringList('runs_$uid') ?? [])
          .map((v) => DiveSummaryArgs.fromJson(jsonDecode(v)))
          .toList();
  @override
  Future<void> append(String uid, DiveSummaryArgs result) async {
    final old = prefs.getStringList('runs_$uid') ?? [];
    if (!await prefs.setStringList('runs_$uid', [
      jsonEncode(result.toJson()),
      ...old,
    ]))
      throw StateError('Ошибка записи полёта');
  }
}

abstract interface class FriendsRepository {
  List<FriendProfileArgs> list(Json data);
}

class LocalCrew implements FriendsRepository {
  @override
  List<FriendProfileArgs> list(Json data) => [
    const FriendProfileArgs('Сейлор Мун', 1, 9270, 52, 459),
    const FriendProfileArgs('Сейлор Сатурн', 2, 7960, 37, 417),
    const FriendProfileArgs('Сейлор Нептун', 4, 5230, 23, 354),
    const FriendProfileArgs('Сейлор Марс', 3, 4840, 16, 316),
    for (final name in data['friends'] ?? [])
      FriendProfileArgs(name, stableSeed(name) % 5, 0, 0),
  ];
}
