# Quizlet-style Offline Study App

A dark-theme Flutter study app for Android. Study sets, folders, groups, and
per-card review progress are stored locally in SQLite. Flashcards, Learn, Test,
Match, and the library work offline. Optional AI chat and memory-sentence
generation use Gemini when the device has an internet connection.

## Gemini setup

Open your profile, choose **Settings**, and paste your Gemini API key into the
key field. Create a key at <https://aistudio.google.com/apikey>. The app stores
it with Android secure storage and does not bundle it into the APK. AI chat and
memory-sentence generation use `gemini-3.5-flash-lite`; their chat history and
saved sentences are kept in local SQLite.

For a public production app, route Gemini requests through a server so a key
cannot be recovered from a client device. Give each tester their own key for
this direct-to-Gemini build.

## Run

Install Flutter and the Android SDK, then from this project directory run:

```sh
flutter pub get
flutter run
```

## Release APK

```sh
flutter build apk --release
```

The APK is written to `build/app/outputs/flutter-apk/app-release.apk`.

## Verify

```sh
flutter analyze
flutter test
```

The widget checks cover 360×640, 411×891, and tablet-width layouts, plus set
creation, folder assignment, and flashcard, Learn, Test, and Match interactions.
