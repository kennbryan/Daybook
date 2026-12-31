# Daybook

A habit-first daily app: track habits, do a 30-second daily check-in, and see weekly insights.

People sign in first. Their data is kept in Firebase (Authentication and Cloud Firestore), so it is there on
other phones, and on the phone itself, so the app works offline. Changes are saved on the phone first and sent
when there is internet. Data from before accounts were required can be added to the account. Streaks, heatmaps and insights are always computed from the user's own data. The "Quote of the day"
card reads the public [DummyJSON Quotes API](https://dummyjson.com/docs/quotes) once a day, and only shows
quotes from a list picked by hand (`QuoteRepository.quoteIds`).

## Screens

| Screen | What you can do |
|---|---|
| Splash and sign in | opening animation, then sign in or create an account |
| Today | check in, check off habits, add to count habits, run a timer for minutes habits, see daily progress and the week strip |
| Habits | list of habits with a 12-week heatmap; open a habit for its detail |
| Habit form | create or edit a habit, from an idea or your own (name, 135 searchable icons, 10 colors, goal, schedule) |
| Habit detail | streak, history, archive or delete the habit |
| Check-in | mood, energy, sleep, tags and a note (bottom sheet) |
| Insights | weekly headline, mood by habit chart, insight cards |
| Profile | name (the username is fixed), daily reminder, reset a forgotten password, sign out, delete account, privacy policy |

## Project structure

```
lib/
  core/        router, theme, shared widgets, formatting, on-device storage
  features/
    today/       Today screen
    habits/      habit list, detail, form, local data
    check_in/    daily check-in sheet
    insights/    weekly insights
    quotes/      quote of the day (DummyJSON)
    auth/        sign in, sign up, session
    profile/     profile and reminder settings
test/          widget, unit and golden tests
hosting/       privacy policy and account deletion web pages
firestore.rules  who may read and write what in Firestore
```

## Run

```bash
flutter pub get
flutter run
flutter run --dart-define=DEMO=true   # sample data (Raka), nothing is saved
```

On Windows, turn on Developer Mode once (`start ms-settings:developers`) before the first `flutter pub get`.
Without it that command stops with "Building with plugins requires symlink support"; running it a second time
is enough for Android.

Nothing else has to be set up: the Firebase settings are in the repository. `android/key.properties` is only needed
to sign a release for the Play Store.

## Firebase

Project `daybook-26ea9`. `firebase.json` holds the settings, so they can be published again with:

```bash
firebase deploy --only firestore:rules,auth
firebase deploy --only hosting   # puts the pages in hosting/ online
```

| Document | Content |
|---|---|
| `users/{uid}` | name, username, email, time zone, reminder |
| `users/{uid}/habits/{id}` | one habit |
| `users/{uid}/logs/{date}` | that day's progress: `values: {habitId: [value, target]}` |
| `users/{uid}/journals/{date}` | that day's check-in |
| `usernames/{username}` | who has the username |

`firestore.rules` lets people reach only their own documents and checks every field. New passwords need at
least 8 characters with an uppercase letter, a lowercase letter, a number and a symbol; Firebase enforces this
too (Authentication > Settings > Password policy). After changing the privacy policy, run
`dart run tool/build_hosting.dart`.

### Backup and restore

`tool/backup` saves every account (with password hashes) and all Firestore data to your computer, and puts back
what is missing. People then sign in with the same email and password. See `tool/backup/README.md`. The
backups hold personal data and are ignored by git.

## Release build

Create a signing key once and keep it safe: updates must be signed with the same key.

```bash
keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

Put its details in `android/key.properties` (ignored by git), with the full path in `storeFile`:

```
storeFile=C:/path/to/upload-keystore.jks
storePassword=...
keyAlias=upload
keyPassword=...
```

Then run `flutter build appbundle --release`. Without `key.properties` the build falls back to the debug key.

The package name is `id.daybook.app`. It can't be changed after the first upload to the Play Store.

## Tests

```bash
flutter test                         # unit, screen behaviour and goldens
flutter test --update-goldens        # regenerate test/goldens after UI changes
node --test tool/backup/firebase-backup.test.js   # backup and restore, with made-up accounts
```
