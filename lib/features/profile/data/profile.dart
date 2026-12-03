import 'package:flutter_riverpod/flutter_riverpod.dart';

class UserProfile {
  const UserProfile({
    required this.uid,
    required this.displayName,
    required this.username,
    this.timezone = 'Asia/Jakarta',
    this.checkInReminder = '21:00',
  });

  final String uid;
  final String displayName;
  final String username;
  final String timezone;
  final String? checkInReminder;

  String get firstName => displayName.split(' ').first;
  String get initial => displayName.isEmpty ? '?' : displayName[0].toUpperCase();
}

/// The current user (sample profile).
final currentUserProvider = Provider<UserProfile>(
  (ref) => const UserProfile(
    uid: 'u_raka',
    displayName: 'Raka Pratama',
    username: 'raka',
  ),
);
