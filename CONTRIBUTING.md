# Contributing

Bug reports and ideas are welcome as GitHub issues. For a bug, please say which TV box you have, its Android or Fire OS
version, the HomeDeck version (**Settings > About**) and the steps that cause it.

## Changing the code

1. Install Flutter (the Dart version is in `app/pubspec.yaml`) and the Android SDK.
2. In `app/`, run `flutter pub get`, `flutter analyze` and `flutter test`. All must pass.
3. For Kotlin changes, build once, then run `gradlew :app:testDebugUnitTest` in `app/android/`.
4. For the PC scripts, run the Pester tests in `tools/tests/`.
5. Check the change with a remote only: arrows, OK, Back, Home and Menu.

Keep a pull request to one change, add a test for it, and update the page in `design/` that describes it. The look is
described in [design/design-guidelines.md](design/design-guidelines.md).

Never commit signing keys, passwords or your TV's address. By contributing, you agree that your work is under the
[GNU GPL 3](LICENSE), the same licence as HomeDeck.
