# Kairo

**Build better habits. One commit at a time.** A native macOS habit tracker and to-do app (SwiftUI, SwiftData, Swift Charts), with a GitHub-style contribution graph built from your own habit data.

![Dashboard](docs/dash-light.png)

## Run

Open `Kairo.xcodeproj` in Xcode (26 or later) and press **⌘R**. Requires macOS 15.

```bash
xcodebuild -project Kairo.xcodeproj -scheme Kairo -destination 'platform=macOS' test
```

To see what Kairo can do, open **Settings › Try Kairo › Switch to Demo** (also in the profile menu). The demo account loads five habits, almost a year of history and sample tasks into a separate in-memory store. Your own data stays untouched, demo changes are discarded on exit, and demo mode never schedules notifications. *Exit Demo* in the banner returns to your data. The launch argument `-KairoDemoData YES` starts directly in demo mode.

## Structure

```
Kairo/
  App/            KairoApp, AppState (navigation), AppCommands (menus & shortcuts)
  DesignSystem/   Colors, Typography, Spacing, Components (cards, buttons, checkbox…), ThemeManager
  Models/         Habit, HabitCompletion, TodoTask, TaskTimeSession, HabitFrequency, versioned schema
  Services/       AnalyticsEngine (pure logic), HabitService, TaskService, NotificationService,
                  DataTransferService (export/import/backup), DemoData
  Components/     ContributionGrid, HabitCard, TaskRow, StatisticCard, ProgressChart, CustomModal
  Views/          Sidebar, Dashboard, Habits, Tasks, Analytics, Settings, Shared (search, day detail)
  Utilities/      DayKey/DayRange calendar math, formatting
KairoTests/       43 Swift Testing tests
```

## Design decisions

- **Day keys, not dates.** Each completion stores `dayKey` (yyyymmdd in the user's calendar at logging time). Changing time zone never moves history, and day arithmetic runs at midday, so daylight-saving changes can't duplicate or skip days.
- **Planned vs. completed.** A habit counts as planned on a day if its frequency schedules it (from its start date, until it was archived), *or* if it was completed that day. Changing a habit's frequency or archiving it therefore never erases past contributions. Days with nothing planned show as outlined cells and never count as failures.
- **Intensity levels:** 0 = planned but nothing done; 1 = up to ⅓ done; 2 = under ⅔; 3 = ⅔ or more but not all; 4 = everything planned was done. This uses integer arithmetic.
- **Streaks:** consecutive *planned* days completed. Unplanned days are skipped, and today doesn't break a streak until it's over. The overall "current streak" counts consecutive days with at least one completion.
- **One source of truth.** Every screen builds `HabitSnapshot`s and calls `AnalyticsEngine`, so the dashboard, habit pages and analytics always agree.
- **Insights** appear only with at least 14 active days and 10 completions in the period.
- **Timer state is persisted.** A running `TaskTimeSession` has no end date, so the timer survives navigation and app restarts. Only one task is timed at a time.
- **Recurring tasks** spawn their next instance when completed, exactly once.
- **Naming:** the task model is `TodoTask`, so it doesn't shadow Swift's `Task`. Descriptions are stored as `details`.
- **CloudKit-ready:** every attribute has a default, there are no unique constraints, relationships are optional, and the schema is versioned with a migration plan.
- **Deleting** a habit asks first and offers to archive it instead. Restore and reset ask for confirmation, and restore rolls back if it fails.
- **Integrations** (iCloud, Calendar, GitHub) are shown as *Planned*. They are not fake buttons.
