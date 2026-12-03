# Daybook

A habit-first daily app: track habits, do a 30-second daily check-in, and see weekly insights.

This stage covers the **design and user interaction**. All screens run on local sample data
(Raka, Monday 26 October), so the app works fully offline. The only network call is the
"Quote of the day" card, which reads the public [DummyJSON Quotes API](https://dummyjson.com/docs/quotes).

## Screens

| Screen | What you can do |
|---|---|
| Today | check off habits, add to count habits, see daily progress and the week strip |
| Habits | list of habits with a 12-week heatmap; open a habit for its detail |
| Habit form | create or edit a habit (name, icon, color, type, target, schedule) |
| Habit detail | streak, history, archive or delete the habit |
| Check-in | mood, energy, sleep, tags and a note (bottom sheet) |
| Insights | weekly headline, mood by habit chart, insight cards |
| Profile | user info |

## Project structure

```
lib/
  core/        router, theme, shared widgets, formatting
  features/
    today/       Today screen
    habits/      habit list, detail, form, local data
    check_in/    daily check-in sheet
    insights/    weekly insights
    quotes/      quote of the day (DummyJSON)
    profile/     profile screen
test/          widget, unit and golden tests
```

## Run

```bash
flutter pub get
flutter run
```

## Tests

```bash
flutter test                         # unit, screen behaviour and goldens
flutter test --update-goldens        # regenerate test/goldens after UI changes
```
