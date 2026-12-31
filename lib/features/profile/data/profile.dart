import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/daybook_store.dart';
import '../../auth/providers/auth_providers.dart';

class UserProfile {
  const UserProfile({
    required this.uid,
    required this.displayName,
    required this.username,
    this.email,
    this.timezone = 'Asia/Jakarta',
    this.checkInReminder = '21:00',
  });

  final String uid;

  /// Empty until someone without an account adds a name.
  final String displayName;
  final String username;
  final String? email;
  final String timezone;
  final String? checkInReminder;

  String get firstName => displayName.trim().split(' ').first;
  String get initial =>
      displayName.trim().isEmpty ? '' : String.fromCharCode(displayName.trim().runes.first).toUpperCase();

  UserProfile copyWith({
    String? displayName,
    String? username,
    String? email,
    String? timezone,
    String? checkInReminder,
    bool clearCheckInReminder = false,
  }) =>
      UserProfile(
        uid: uid,
        displayName: displayName ?? this.displayName,
        username: username ?? this.username,
        email: email ?? this.email,
        timezone: timezone ?? this.timezone,
        checkInReminder: clearCheckInReminder ? null : (checkInReminder ?? this.checkInReminder),
      );

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    final rawName = (json['displayName'] ?? json['display_name'] ?? json['name'] ?? '').toString().trim();
    final rawEmail = (json['email'] as String?)?.trim();
    final rawUsername = (json['username'] as String?)?.trim();
    final fallbackUsername = (rawEmail != null && rawEmail.contains('@'))
        ? rawEmail.split('@').first
        : rawName.toLowerCase().replaceAll(RegExp(r'[^a-z0-9_]'), '');

    return UserProfile(
      uid: '${json['uid'] ?? json['id'] ?? ''}',
      displayName: rawName.isEmpty ? 'Daybook User' : rawName,
      username: (rawUsername != null && rawUsername.isNotEmpty)
          ? rawUsername
          : (fallbackUsername.isEmpty ? 'user' : fallbackUsername),
      email: (rawEmail != null && rawEmail.isNotEmpty) ? rawEmail : null,
      timezone: (json['timezone'] as String?)?.trim().isNotEmpty == true
          ? (json['timezone'] as String).trim()
          : 'Asia/Jakarta',
      checkInReminder: (json['checkInReminder'] ?? json['check_in_reminder']) as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'uid': uid,
        'displayName': displayName,
        'username': username,
        if (email != null) 'email': email,
        'timezone': timezone,
        'checkInReminder': checkInReminder,
      };
}

/// Offline sample profile from Stage 1 (used as fallback when not signed in).
const sampleUserProfile = UserProfile(
  uid: 'u_raka',
  displayName: 'Raka Pratama',
  username: 'raka',
);

/// Profile used without an account: saved on the phone, or the sample in demo mode.
class DeviceProfileController extends Notifier<UserProfile> {
  @override
  UserProfile build() {
    final store = ref.watch(daybookStoreProvider);
    if (store == null) return sampleUserProfile;
    return UserProfile(uid: '', displayName: store.name, username: '', checkInReminder: store.reminder);
  }

  void set(UserProfile profile) => state = profile;
}

final deviceProfileProvider = NotifierProvider<DeviceProfileController, UserProfile>(
  DeviceProfileController.new,
);

/// Active user profile: the account when signed in, otherwise the one on this phone.
final currentUserProvider = Provider<UserProfile>(
  (ref) => ref.watch(authProvider).user ?? ref.watch(deviceProfileProvider),
);
