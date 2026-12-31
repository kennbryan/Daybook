import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/check_in/data/journal.dart';
import '../../firebase_options.dart';

/// A second copy of an account's check-ins, outside the Daybook server.
abstract interface class JournalBackup {
  /// Opens the backup of [uid]. [fetchToken] asks the server for a Firebase
  /// token and returns null when backups are not set up. Returns whether the
  /// backup can be used.
  Future<bool> connect(String uid, Future<String?> Function() fetchToken);
  Future<List<Journal>> fetchJournals(String uid);
  Future<void> backupJournal({required String userId, required Journal journal});
  Future<void> disconnect();
}

/// Check-ins in Firestore under users/{userId}/journals/{date}. `firestore.rules`
/// only lets the signed-in owner read or write them.
class FirestoreSyncService implements JournalBackup {
  static Future<void>? _starting;

  static Future<void> _start() => _starting ??= _initialize().onError<Object>((e, st) {
        _starting = null;
        Error.throwWithStackTrace(e, st);
      });

  static Future<void> _initialize() async {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    // The app keeps its own copy. A second one here would outlive a deleted account.
    FirebaseFirestore.instance.settings = const Settings(persistenceEnabled: false);
  }

  static const _timeout = Duration(seconds: 15);

  CollectionReference<Map<String, dynamic>> _journals(String uid) =>
      FirebaseFirestore.instance.collection('users').doc(uid).collection('journals');

  @override
  Future<bool> connect(String uid, Future<String?> Function() fetchToken) async {
    await _start();
    final auth = FirebaseAuth.instance;
    if (auth.currentUser?.uid == uid) return true;
    final token = await fetchToken();
    if (token == null) return false;
    await auth.signInWithCustomToken(token);
    return auth.currentUser?.uid == uid;
  }

  @override
  Future<List<Journal>> fetchJournals(String uid) async {
    final snapshot = await _journals(uid).get(const GetOptions(source: Source.server)).timeout(_timeout);
    return [for (final doc in snapshot.docs) Journal.fromJson(doc.data())];
  }

  @override
  Future<void> backupJournal({required String userId, required Journal journal}) =>
      _journals(userId).doc(journal.date).set({
        ...journal.toJson(),
        'syncedAt': FieldValue.serverTimestamp(),
      });

  @override
  Future<void> disconnect() async {
    if (_starting != null) await FirebaseAuth.instance.signOut();
  }
}

/// Set in main() where a Firebase app exists (Android); null elsewhere and in tests.
final journalBackupProvider = Provider<JournalBackup?>((ref) => null);
