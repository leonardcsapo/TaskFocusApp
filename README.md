# TaskFocusApp

A to-do app for iPhone that keeps your next task visible in the Dynamic Island.

Right now this is only a small test app. It shows one task in the Dynamic Island
and on the Lock Screen, to find out whether that works when the app is installed
with a free Apple Account.

## Download

Get `IslandTest.ipa` from the [test build](../../releases/tag/test-build). It is
unsigned, so install it with [Sideloadly](https://sideloadly.io). Leave
"Remove app extensions" off, because the island view is an app extension.

## Build

GitHub Actions builds every push. To build on a Mac, install
[XcodeGen](https://github.com/yonaskolb/XcodeGen), run `xcodegen generate`, and
open `TaskFocus.xcodeproj`.
