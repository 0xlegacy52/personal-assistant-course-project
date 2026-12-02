# Android prototype

From this directory run `flutter pub get` and `flutter run` on an Android device or emulator. Flutter 3.50.1, Android SDK 36 and JDK 21 are the verification toolchain.

- `lib/model.dart` holds typed domain records and summary calculations.
- `lib/controller.dart` coordinates domain writes and the active account.
- `lib/store.dart` implements owner filtering and SQLite transactions.
- `lib/platform.dart` and Android MainActivity handle credentials and notifications.
- `flutter test` runs the acceptance and storage checks with synthetic inputs.

Evaluation and build details are in the project README and Phase 3 report.
