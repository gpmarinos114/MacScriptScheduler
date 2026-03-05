# MacScheduler

A native macOS SwiftUI app for scheduling Python scripts using **launchd** — the proper macOS scheduling system.

## Features

- **Add/Edit/Delete** scheduled Python scripts
- **Multiple schedule types**: every N minutes/hours/days, daily, weekly, monthly
- **launchd integration** — jobs persist across reboots and run even when the app is closed
- **Enable/Disable** individual jobs without deleting them
- **Run Now** — trigger any script immediately
- **Log Viewer** — live-refreshing stdout/stderr output viewer with per-job log files
- **Custom Python path** — use any Python interpreter (virtualenv, pyenv, etc.)
- **Extra CLI arguments** — pass arguments to your scripts

## Building & Running

### One-time setup
Requires Xcode Command Line Tools: `xcode-select --install`

### Run the app
```bash
./run.sh
```
This builds a release binary and launches it.

### Or run directly after building
```bash
swift build -c release
open .build/release/MacScheduler
```

## How scheduling works

Jobs are registered as **launchd user agents** stored in `~/Library/LaunchAgents/`.
- Plists are named `com.macscheduler.<uuid>.plist`
- Logs are stored in `~/Library/Logs/MacScheduler/`
- Jobs reload automatically on login (standard macOS behaviour)

To manually inspect scheduled jobs:
```bash
launchctl list | grep macscheduler
cat ~/Library/LaunchAgents/com.macscheduler.*.plist
```

## Project Structure

```
Sources/MacScheduler/
├── MacSchedulerApp.swift       # @main entry point
├── Models/
│   ├── Job.swift               # Job data model
│   └── Schedule.swift          # Schedule types & launchd building
├── Services/
│   ├── LaunchdService.swift    # plist management & launchctl
│   └── JobStore.swift          # Persistence & state (ObservableObject)
└── Views/
    ├── ContentView.swift       # NavigationSplitView shell
    ├── JobListView.swift       # Sidebar job list
    ├── JobDetailView.swift     # Detail panel
    ├── AddEditJobView.swift    # Add/Edit sheet + ScheduleEditorView
    └── LogView.swift           # Log viewer sheet
```
