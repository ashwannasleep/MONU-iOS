# MONU Planner (iOS)

A planner for iPhone that looks and works like a paper one: today's page, the week, the month, and the dreams your daily habits add up to.

[MONU on the App Store](https://apps.apple.com/app/id6749670778) · iOS 18 or later

## What's in the app

- **Today.** Tasks with a time and priority, habits to check off, and this week's focus. Switch to Week for a two-page spread or Month for the calendar and its to-dos. Swipe to turn pages.
- **Vision.** A vision statement and your dreams, each with the habits that move it forward, shown as a list or a 3×3 grid. Monthly goals, a weekly review on Sundays, and a year in review.
- **Bucket.** A bucket list.
- **Pomodoro timer.** A 25-minute focus session, started from any task.
- **Calendars.** Apple Calendar and Google Calendar events show on Today. Timed tasks can be added to Apple Calendar.
- **Reminders.** Optional: a daily reminder at 8:00 AM, the weekly review on Sunday evening, and a nudge at the start of each month.
- **Widget.** "MONU Today" on the Home Screen.
- **Sync.** Sign in with email; tasks, habits, dreams and plans sync to your account.

## Build

Needs Xcode 16 or later.

1. Open `Monu Planner.xcodeproj`. Xcode fetches the Swift packages (Amplify Swift, Google Sign-In) the first time.
2. Choose the **Monu Planner** scheme and run.

`amplifyconfiguration.json` and `awsconfiguration.json` are committed. They hold the API endpoint and the Cognito pool and client IDs, no secrets, and Xcode Cloud builds from them.

## Project layout

```
Monu Planner/            App target: sign-in, calendar providers, notifications
  MONU/Screens/          Today, Vision, Bucket, Settings, add and edit sheets
  MONU/Store/            MONUStore, planning rhythm, account sync
  MONU/DesignSystem/     Paper theme, tab bar, shared controls
MonuWidget/              Home Screen widget
amplify/                 Amplify backend: GraphQL schema, Cognito
AppStore/                App Store screenshot composer
```

## Architecture

- SwiftUI throughout.
- `MONUStore` holds tasks, habits, dreams and goals, and saves each change through the Amplify GraphQL API (AppSync).
- Sign-in uses Amazon Cognito through Amplify Auth.
- The planning rhythm (vision, monthly goals, reviews) is kept on the device and synced to the account (`MONUPlanSync.swift`).
- Apple Calendar goes through EventKit; Google Calendar through its REST API after Google Sign-In.

## App Store screenshots

Debug builds take launch arguments that load sample data and save nothing:

| Argument | Opens |
| --- | --- |
| `-monuUIPreview` | Sample data (required for the others) |
| `-monuScope Week` / `Month` | Today in Week or Month view |
| `-monuTab Vision -monuMandala` | Vision, scrolled to the dreams grid |
| `-monuOpen review` / `monthGoals` | Weekly review or monthly goals sheet |

Capture on the iPhone 16 Pro Max simulator into `AppStore/raw/`, then run `swift AppStore/compose.swift` to write the 1320×2868 images.

## Related Work

- **MONU Planner Website** — marketing site + App Store compliance
- **AI Chat Demo** — UX-state–driven chat interface (separate repository)

## About the Author

Built by Ashley Chang, a full-stack engineer focused on building production-ready products with strong UX foundations.

Open to software engineering internships.
