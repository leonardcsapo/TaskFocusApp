# TaskFocusApp

A to-do app for iPhone that keeps your next task visible in the Dynamic Island
and on the Lock Screen. Tasks have one order, which you can change, and the first
unfinished one is always the next task.

## Download

Get `TaskFocus.ipa` from the [latest build](../../releases/tag/app-build). It is
unsigned, so install it with [Sideloadly](https://sideloadly.io). Leave
"Remove app extensions" off, because the island view is an app extension. With a
free Apple Account, the app has to be installed again every 7 days. Installing it
over the old copy keeps your tasks.

## Keeping the island on

iOS removes a Live Activity after 8 hours. Changing a task, tapping Done or opening
the app starts a new one. The "Show Next Task" action in Shortcuts does the same
without opening the app, so an automation can run it every morning.

## Build

GitHub Actions builds and tests every push. To build on a Mac, install
[XcodeGen](https://github.com/yonaskolb/XcodeGen), run `xcodegen generate`, and
open `TaskFocus.xcodeproj`.

- `App` is the task list.
- `Widgets` is the island and Lock Screen view.
- `Shared` holds the task list storage and the code that updates the island.
