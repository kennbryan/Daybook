import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../../features/auth/data/auth_repository.dart';
import '../../features/check_in/data/journal.dart';
import '../../features/habits/data/habit_history.dart';
import '../../features/profile/data/profile.dart';
import '../../firebase_options.dart';
import '../data/cloud_account.dart';
import '../network/api_exception.dart';
import '../utils/password.dart';

/// Firebase Authentication plus Cloud Firestore. `firestore.rules` only lets
/// people reach their own documents:
///
///     users/{uid}                  profile
///     users/{uid}/habits/{id}      habit
///     users/{uid}/logs/{day}       {values: {habitId: [value, target]}}
///     users/{uid}/journals/{day}   check-in
///     usernames/{username}         {uid}, keeps usernames unique
class FirebaseAccount implements CloudAccount {
  static const _timeout = Duration(seconds: 20);

  /// For steps that must not be cut off halfway.
  static const _longTimeout = Duration(minutes: 1);
  static const _batchSize = 400;

  static Future<void>? _starting;
  static Future<void> _start() =>
      _starting ??= Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform).then<void>((_) {
        FirebaseFirestore.instance.settings = const Settings(persistenceEnabled: true);
      }).onError<Object>((e, st) {
        _starting = null;
        Error.throwWithStackTrace(e, st);
      });

  FirebaseAuth get _auth => FirebaseAuth.instance;
  FirebaseFirestore get _db => FirebaseFirestore.instance;
  DocumentReference<Map<String, dynamic>> _user(String uid) => _db.collection('users').doc(uid);
  DocumentReference<Map<String, dynamic>> _username(String name) => _db.collection('usernames').doc(name);

  /// Set by the server when it stores the document.
  static Map<String, Object?> _stamped(Map<String, Object?> data) =>
      {...data, 'syncedAt': FieldValue.serverTimestamp()};

  // ---- accounts

  @override
  void prepare() => _start()
      // The rules refuse this read, but it opens the connection that signing in
      // would otherwise wait seconds for.
      .then((_) => _db.doc('usernames/connect').get(const GetOptions(source: Source.server)))
      .ignore();

  @override
  bool get resetsByLink => true;

  /// Runs [call] with every Firebase error as an [ApiException].
  static Future<T> _guard<T>(Future<T> Function() call, {Duration limit = _timeout}) async {
    try {
      await _start();
      return await call().timeout(limit);
    } on FirebaseAuthException catch (e) {
      throw authError(e.code);
    } on FirebaseException catch (e) {
      throw e.code == 'unavailable' ? _offline : const ApiException('Something went wrong. Try again later.');
    } on TimeoutException {
      throw _offline;
    }
  }

  static const _offline = ApiException("Couldn't connect. Check your internet and try again.");

  @visibleForTesting
  static ApiException authError(String code) => switch (code) {
        'email-already-in-use' => const ApiException('This email already has an account.',
            fieldErrors: {'email': 'This email already has an account.'}, statusCode: 422),
        'invalid-email' => const ApiException('Enter a valid email address.',
            fieldErrors: {'email': 'Enter a valid email address.'}, statusCode: 422),
        'weak-password' ||
        'password-does-not-meet-requirements' =>
          const ApiException(passwordRules, fieldErrors: {'password': passwordRules}, statusCode: 422),
        'invalid-credential' ||
        'invalid-login-credentials' ||
        'wrong-password' ||
        'user-not-found' =>
          const ApiException('Invalid email or password', statusCode: 401),
        'user-disabled' => const ApiException('This account is turned off.', statusCode: 403),
        'too-many-requests' => const ApiException('Too many attempts. Try again later.', statusCode: 429),
        'network-request-failed' => _offline,
        _ => const ApiException('Something went wrong. Try again later.'),
      };

  static const _usernameTaken = ApiException('This username is already taken.',
      fieldErrors: {'username': 'This username is already taken.'}, statusCode: 422);

  /// Firebase keeps its own tokens; this only marks that someone is signed in.
  static AuthSession _session(UserProfile user) => AuthSession(token: 'firebase:${user.uid}', user: user);

  static Map<String, Object?> _profileData(UserProfile p) => _stamped({
        'displayName': p.displayName,
        'username': p.username,
        'email': p.email,
        'timezone': p.timezone,
        'checkInReminder': p.checkInReminder,
      });

  /// Writes the profile. The first time this also claims the username, which
  /// stays the same from then on.
  Future<UserProfile> _writeProfile(UserProfile profile) => _db.runTransaction((t) async {
        final claimed = (await t.get(_user(profile.uid))).data()?['username'] as String?;
        final saved = profile.copyWith(username: claimed);
        final name = _username(saved.username);
        final owner = await t.get(name);
        if (owner.exists && owner.data()!['uid'] != profile.uid) throw _usernameTaken;
        if (!owner.exists) t.set(name, {'uid': profile.uid});
        t.set(_user(profile.uid), _profileData(saved));
        return saved;
      });

  Future<UserProfile> _readProfile(User user) async {
    final data = (await _user(user.uid).get(const GetOptions(source: Source.server))).data();
    if (data != null) return UserProfile.fromJson({...data, 'uid': user.uid, 'email': user.email});
    // Signing up was cut off before the profile was saved.
    return _writeProfile(UserProfile(
      uid: user.uid,
      displayName: 'Daybook User',
      username: 'user_${user.uid.toLowerCase().replaceAll(RegExp('[^a-z0-9]'), '')}'.substring(0, 20),
      email: user.email,
      checkInReminder: null,
    ));
  }

  User get _current => _auth.currentUser ?? (throw const ApiException('Please sign in again.', statusCode: 401));

  @override
  Future<AuthSession> register({
    required String displayName,
    required String username,
    required String email,
    required String password,
  }) =>
      _guard(() async {
        final user = (await _auth.createUserWithEmailAndPassword(email: email, password: password)).user!;
        try {
          return _session(await _writeProfile(UserProfile(
            uid: user.uid,
            displayName: displayName,
            username: username,
            email: user.email,
            checkInReminder: null,
          )));
        } catch (_) {
          // Without a profile the email must stay free for the next try.
          await user.delete().timeout(_timeout);
          rethrow;
        }
      }, limit: _longTimeout);

  @override
  Future<AuthSession> login({required String email, required String password}) => _guard(() async {
        final user = (await _auth.signInWithEmailAndPassword(email: email, password: password)).user!;
        return _session(await _readProfile(user));
      });

  @override
  Future<UserProfile?> me(String token) async {
    await _start();
    final user = _auth.currentUser;
    if (user == null) return null;
    try {
      await user.reload();
    } on FirebaseAuthException catch (e) {
      const ended = {'user-not-found', 'user-disabled', 'user-token-expired', 'invalid-user-token'};
      if (ended.contains(e.code)) return null;
      throw authError(e.code);
    }
    return _guard(() => _readProfile(user));
  }

  @override
  Future<void> requestPasswordReset(String email) => _guard(() => _auth.sendPasswordResetEmail(email: email));

  @override
  Future<AuthSession> resetPassword({required String email, required String code, required String password}) =>
      throw UnsupportedError('Firebase resets passwords through the link in its email');

  @override
  Future<void> logout(String token) async {
    try {
      await _start();
      await _auth.signOut();
    } catch (_) {}
  }

  @override
  Future<void> deleteAccount(String token, {required String password}) => _guard(() async {
        final user = _current;
        try {
          await user.reauthenticateWithCredential(
              EmailAuthProvider.credential(email: user.email!, password: password));
        } on FirebaseAuthException catch (e) {
          final error = authError(e.code);
          throw error.statusCode == 401 ? const ApiException('Wrong password.', statusCode: 403) : error;
        }
        final me = _user(user.uid);
        final username = (await me.get(const GetOptions(source: Source.server))).data()?['username'] as String?;
        for (final kind in ['habits', 'logs', 'journals']) {
          final docs = (await me.collection(kind).get(const GetOptions(source: Source.server))).docs;
          await _inBatches(docs, (batch, doc) => batch.delete(doc.reference));
        }
        final last = _db.batch()..delete(me);
        if (username != null) last.delete(_username(username));
        await last.commit();
        await user.delete();
        try {
          // Firestore's own copy on this phone goes too.
          await _db.terminate();
          await _db.clearPersistence();
        } catch (_) {}
      }, limit: _longTimeout);

  @override
  Future<UserProfile> fetchProfile() => _guard(() => _readProfile(_current));

  @override
  Future<UserProfile> updateProfile(UserProfile profile) =>
      _guard(() => _writeProfile(profile.copyWith(email: _current.email)));

  // ---- data

  Future<void> _inBatches<T>(Iterable<T> items, void Function(WriteBatch batch, T item) add) async {
    final list = items.toList();
    for (var i = 0; i < list.length; i += _batchSize) {
      final batch = _db.batch();
      for (final item in list.skip(i).take(_batchSize)) {
        add(batch, item);
      }
      await batch.commit();
    }
  }

  /// Sends a change without making anyone wait. Offline, Firestore keeps it and
  /// the returned future only completes once it has been sent.
  void _send(Future<void> Function() write) => _start().then((_) => write()).onError<Object>((e, _) {
        if (!kReleaseMode) debugPrint('[Firestore] change refused: $e');
      }).ignore();

  static Map<String, Object?> _habitData(HabitRecord r) => _stamped(r.toJson());
  static Map<String, Object?> _dayData(String day, Map<String, Object?> values) =>
      _stamped({'date': day, 'values': values});

  @override
  Future<CloudChanges> fetch(String uid, {int? cursor}) => _guard(() async {
        const server = GetOptions(source: Source.server);
        final me = _user(uid);
        Query<Map<String, dynamic>> changed(String kind) {
          final all = me.collection(kind);
          return cursor == null
              ? all
              : all.where('syncedAt', isGreaterThan: Timestamp.fromMillisecondsSinceEpoch(cursor));
        }

        final [habits, days, journals] = await Future.wait([
          me.collection('habits').orderBy('createdOn').get(server),
          changed('logs').get(server),
          changed('journals').get(server),
        ]);
        var latest = cursor;
        for (final doc in [...days.docs, ...journals.docs]) {
          // Null while the change still waits on this phone.
          final at = (doc.data()['syncedAt'] as Timestamp?)?.millisecondsSinceEpoch;
          if (at != null && (latest == null || at > latest)) latest = at;
        }
        return CloudChanges(
          habits: [for (final d in habits.docs) HabitRecord.fromJson({...d.data(), 'id': d.id})],
          days: {
            for (final d in days.docs)
              d.id: {
                for (final e in (d.data()['values'] as Map? ?? const {}).entries)
                  e.key as String: LogEntry.fromJson(e.value as List),
              },
          },
          journals: [for (final d in journals.docs) Journal.fromJson(d.data())],
          cursor: latest,
        );
      });

  @override
  void saveHabit(String uid, HabitRecord record) =>
      _send(() => _user(uid).collection('habits').doc(record.habit.id).set(_habitData(record)));

  @override
  void deleteHabit(String uid, String habitId, List<String> days) => _send(() async {
        final me = _user(uid);
        // Queued in this order; not awaited one by one because that needs internet.
        final habit = me.collection('habits').doc(habitId).delete();
        final entries = _inBatchesAtOnce(
          days,
          (batch, day) => batch.set(me.collection('logs').doc(day), _dayData(day, {habitId: FieldValue.delete()}),
              SetOptions(merge: true)),
        );
        await Future.wait([habit, ...entries]);
      });

  List<Future<void>> _inBatchesAtOnce<T>(List<T> items, void Function(WriteBatch batch, T item) add) => [
        for (var i = 0; i < items.length; i += _batchSize)
          _inBatches(items.skip(i).take(_batchSize), add),
      ];

  @override
  void saveLog(String uid, String day, String habitId, LogEntry? entry) => _send(() => _user(uid)
      .collection('logs')
      .doc(day)
      .set(_dayData(day, {habitId: entry?.toJson() ?? FieldValue.delete()}), SetOptions(merge: true)));

  @override
  void saveJournal(String uid, Journal journal) =>
      _send(() => _user(uid).collection('journals').doc(journal.date).set(_stamped(journal.toJson())));

  @override
  Future<void> import(
    String uid, {
    required List<HabitRecord> habits,
    required HabitLogs logs,
    required Iterable<Journal> journals,
  }) =>
      _guard(() async {
        final me = _user(uid);
        await _inBatches(habits, (b, r) => b.set(me.collection('habits').doc(r.habit.id), _habitData(r)));
        await _inBatches(
          logs.entries,
          (b, day) => b.set(
            me.collection('logs').doc(day.key),
            _dayData(day.key, {for (final e in day.value.entries) e.key: e.value.toJson()}),
            SetOptions(merge: true),
          ),
        );
        await _inBatches(journals, (b, j) => b.set(me.collection('journals').doc(j.date), _stamped(j.toJson())));
      }, limit: _longTimeout);
}
