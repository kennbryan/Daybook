import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/check_in/data/journal.dart';

class FirestoreSyncService {
  FirestoreSyncService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  /// Menyimpan backup check-in harian ke koleksi Firestore:
  /// users/{userId}/journals/{date}
  Future<void> backupJournal({
    required String userId,
    required Journal journal,
  }) async {
    await _firestore
        .collection('users')
        .doc(userId)
        .collection('journals')
        .doc(journal.date)
        .set({
      ...journal.toJson(),
      'syncedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<List<Map<String, dynamic>>> fetchJournals(String userId) async {
    final snapshot = await _firestore
        .collection('users')
        .doc(userId)
        .collection('journals')
        .orderBy('date', descending: true)
        .get();

    return snapshot.docs.map((doc) => doc.data()).toList();
  }
}

final firestoreSyncServiceProvider = Provider<FirestoreSyncService>((ref) {
  return FirestoreSyncService();
});