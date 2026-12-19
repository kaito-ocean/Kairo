<p align="center">
  <img src="Kairo/Assets.xcassets/AppIcon.appiconset/icon_128x128@2x.png" width="128" alt="Kairo app icon">
</p>

<h1 align="center">Kairo</h1>

<p align="center">
  <b>Build better habits. One commit at a time.</b><br>
  A habit tracker and to-do list for Mac, with a GitHub-style activity graph made from your own habits.
</p>

<p align="center">
  <a href="https://github.com/kaito-ocean/Kairo/releases/latest/download/Kairo.dmg"><b>⬇️ Download Kairo for Mac</b></a>
  &nbsp;·&nbsp; macOS 15 or later &nbsp;·&nbsp; Apple silicon and Intel &nbsp;·&nbsp; Free
</p>

![Kairo dashboard](docs/dash-light.png)

## Install in 3 steps

1. **Download** [Kairo.dmg](https://github.com/kaito-ocean/Kairo/releases/latest/download/Kairo.dmg) and double-click it.
2. **Drag** the Kairo icon onto the **Applications** folder in the window that opens.
3. **Open** Kairo from your Applications folder or Launchpad.

### "Kairo Not Opened" the first time?

Kairo isn't distributed through the Mac App Store yet, so macOS asks you to confirm the first time you open it. You only need to do this once:

1. Try to open Kairo, then click **Done** on the message.
2. Open **System Settings › Privacy & Security**.
3. Scroll down to the message about Kairo and click **Open Anyway**, then confirm.

<details>
<summary>Prefer Terminal? One command does the same thing.</summary>

After copying Kairo to Applications, run:

```bash
xattr -dr com.apple.quarantine /Applications/Kairo.app
```

</details>

<details>
<summary>Can't use the .dmg? Download the .zip instead.</summary>

Download [Kairo.zip](https://github.com/kaito-ocean/Kairo/releases/latest/download/Kairo.zip), double-click it to unzip, and drag **Kairo.app** into your Applications folder. The first-launch step above still applies.

</details>

## First steps

- **Not sure where to start?** Open **Settings › Try Kairo › Switch to Demo**. It loads a demo account with five habits, almost a year of history and some tasks, so you can try every feature. Your own data is not touched, and **Exit Demo** brings you back.
- **Create a habit** with **⇧⌘N**, and **add a task** with **⌘N**.
- **Check things off** on the Home page. Each completed habit lights up a square in your activity graph.

| Shortcut | Action |
| --- | --- |
| ⌘N / ⇧⌘N | New task / new habit |
| ⌘1 – ⌘4 | Home, Habits, Tasks, Analytics |
| ⌘, | Settings |
| ⌘F | Search habits and tasks |

## What's inside

- **Activity graph.** Every completed habit lights up that day, from last 30 days up to a full year. Hover over a day for details or click it to see what you did.
- **Habits.** Track every day, specific weekdays or every few days. Habits can be simple check-offs or amounts (for example 2 liters of water or 20 pages), with streaks, reminders and a full history.
- **Tasks.** Today / Upcoming / Completed lists, priorities, due dates, repeating tasks and a focus timer.
- **Analytics.** Completion rate trends, a breakdown by habit, your best days and streaks, and plain-language insights.
- **Your data stays on your Mac.** No account is needed. You can export, back up and restore from Settings.

<p>
  <img src="docs/habits.png" width="49%" alt="Habits page">
  <img src="docs/analytics.png" width="49%" alt="Analytics page">
</p>

### Uninstall

Drag Kairo from Applications to the Trash. To also remove its data, delete the folder `~/Library/Containers/app.kairo.Kairo` (first back up from **Settings › Data** if you want to keep your history).

---

## For developers

Open `Kairo.xcodeproj` in Xcode 26 or later and press **⌘R**. Run the tests with:

```bash
xcodebuild -project Kairo.xcodeproj -scheme Kairo -destination 'platform=macOS' test
```

Build the downloadable `Kairo.dmg` and `Kairo.zip` into `dist/` with:

```bash
./scripts/package.sh
```

To publish a new version, upload both files to a GitHub release (keeping the names `Kairo.dmg` and `Kairo.zip`, so the download links above always point to the newest version):

```bash
gh release create v1.1.0 dist/Kairo.dmg dist/Kairo.zip --title "Kairo 1.1.0"
```

The launch argument `-KairoDemoData YES` starts directly in the demo account.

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
