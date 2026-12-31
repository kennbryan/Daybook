/// The privacy policy as (heading, text). hosting/index.html is made from it:
/// run `dart run tool/build_hosting.dart` after a change.
const privacyUpdated = '31 December 2026';

/// [firebase] tells where accounts are kept: in Firebase, or on a REST server.
List<(String, String)> privacyPolicy({required bool firebase}) => [
  (
    'On your phone',
    'The app keeps a copy of what you enter on your phone, so it also works without internet. If Android backup '
        'is on, Google may keep a copy in your own Google account.',
  ),
  (
    'Online',
    'We store your name, username, email address, time zone, reminder time, habits, daily progress and '
        'check-ins (mood, energy, sleep, tags and notes) online, so you can use them on another phone. '
        '${firebase ? 'They are kept in Google Firebase, in the Jakarta region. Google Firebase also handles signing '
            'in: we never see your password.' : 'They are kept on our server. '
            'Your password is only stored as a bcrypt hash that nobody can read back.'}',
  ),
  if (!firebase) (
    'Cloud backup',
    'When Profile shows "Cloud backup: On", a second copy of your check-ins is kept in Google Cloud Firestore. '
        'Only you can open it.',
  ),
  (
    'Other services',
    'The quote of the day is loaded from dummyjson.com, which receives your IP address but nothing you entered. '
        'If you ask for a password reset, ${firebase ? 'Google Firebase' : 'an email service'} sends you the email.',
  ),
  (
    'What we do not do',
    'Daybook has no ads and no tracking. We do not sell your data or share it with anyone else.',
  ),
  (
    'Security',
    firebase
        ? 'Data travels over HTTPS. Access rules in the database let you, and no other user, reach your data. '
            'Google may process your IP address to protect accounts.'
        : 'Data travels over HTTPS. Your sign-in is stored encrypted on your phone and ends after 60 days. '
            'Your IP address is only kept in memory for a short time, to stop password guessing.',
  ),
  (
    'Deleting your data',
    'Delete your account in the app under Profile, or on our account deletion web page. Your account, '
        'habits, progress and check-ins are then removed for good. Removing the app or clearing its storage '
        'deletes the copy on your phone.',
  ),
  (
    'Questions',
    "Use the contact address on Daybook's store page.",
  ),
];
