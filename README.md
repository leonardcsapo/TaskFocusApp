# TaskFocusApp

A to-do app for iPhone that keeps your next task visible in the Dynamic Island
and on the Lock Screen. Tasks have one order, which you can change, and the first
unfinished one is always the next task.

A task can also have a set start time. The day view shows all tasks on a 24-hour
timeline: timed tasks stay where they are, and the others fill the free time around
them in list order, 30 minutes each unless you change the length. A timed task
becomes the next task when it starts.

Tasks can have a date and can repeat, such as every day, every weekday or every second
week. A repeating task comes back on its next day when you tick it off. Its later days already
show in Upcoming and the day view. Today shows
what is due now, and Upcoming shows the days after it. Tasks for a later day stay out
of the island until that day.

Tasks can be grouped in projects, and a project can have sections. Tasks without a project
are in the inbox. A project shows its tasks in the order of the full list, so moving one
there also moves it in the full list. A priority colors a task's circle. It changes the
order only when you choose "Sort by priority" in a project. Labels group tasks across projects.

A task can have subtasks. The island then shows the first open one, and Done ticks off
only that one. After the last, the task itself is left to tick off.

When another app uses the island too, iOS shrinks both to small bubbles. TaskFocus then shows
the start of the task's name, and holding the bubble opens the full view.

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

- `App` is the task list, Today, Upcoming and the day view.
- `Widgets` is the island and Lock Screen view.
- `Shared` holds the task list storage, the repeat rules, the plan that gives each task a time, and
  the code that updates the island.
