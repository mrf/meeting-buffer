# Meeting Buffer - Architecture

CLI tool that shows time until your next meeting. Answers: "Do I have time to start this task?"

## Why This Exists

You're about to start debugging something. Is it worth it? Do you have 2 hours or 12 minutes? One quick command tells you.

## User Experience

```
$ mtg
🟢 47m until 1:1 with Sarah (2:00 PM)

$ mtg --detail
┌──────────────────────────────────────────┐
│  Next: 1:1 with Sarah                    │
│  in 47 minutes (2:00 PM)                 │
│  ──────────────────────────────────────  │
│  After that:                             │
│  3:00 PM  Sprint Planning (1h)           │
│  4:30 PM  Eng Sync (30m)                 │
│  ──────────────────────────────────────  │
│  🟢 You have time for a medium task      │
└──────────────────────────────────────────┘

$ mtg --json
{"bufferMinutes":47,"status":"free","nextEvent":{...}}
```

## Time Display States

| Time Until | Display | Color | Meaning |
|------------|---------|-------|---------|
| > 2 hours | `2h+` | 🟢 Green | Deep work time |
| 1-2 hours | `1h 23m` | 🟢 Green | Good chunk |
| 30-60 min | `47m` | 🟡 Yellow | Medium task ok |
| 10-30 min | `18m` | 🟠 Orange | Quick task only |
| < 10 min | `6m` | 🔴 Red | Wrap up |
| In meeting | `IN MTG` | 🔵 Blue | Currently busy |
| No meetings | `Clear` | 🟢 Green | No more today |

## Task Suggestions

Based on buffer time, suggest task sizes:

| Buffer | Suggestion |
|--------|------------|
| > 2h | "Deep work: architecture, complex bugs" |
| 1-2h | "Medium task: feature work, code review" |
| 30m-1h | "Small task: PR review, quick fix" |
| 10-30m | "Quick wins: emails, Slack, small PRs" |
| < 10m | "Prep for meeting, grab coffee" |

## Backend: EventKit

Uses Apple's EventKit framework directly for fast calendar access (~0.3s vs 30s+ with AppleScript).

Calendar.app already syncs with Google Calendar - no OAuth needed.

## Components

```
┌─────────────────┐     ┌─────────────────┐
│                 │     │                 │
│  CLI (mtg)      │────▶│  EventKit       │
│  (Swift)        │     │  (Calendar.app) │
│                 │◀────│                 │
└─────────────────┘     └─────────────────┘
```

## Files

```
meeting-buffer/
├── Sources/
│   └── mtg/
│       └── main.swift    # Single-file CLI implementation
├── Package.swift         # Swift Package Manager config
├── config.json           # User settings (optional)
└── ARCHITECTURE.md
```

## Building

```bash
# Build release binary
swift build -c release

# Binary located at
.build/release/mtg

# Install to /usr/local/bin
cp .build/release/mtg /usr/local/bin/
```

## Config Format

Config file searched in order:
1. `./config.json` (current directory)
2. `~/.config/mtg/config.json`
3. `~/.mtgrc.json`

```json
{
  "hoursAhead": 12,
  "calendars": {
    "include": null,
    "exclude": ["Birthdays", "US Holidays", "Siri Suggestions"]
  },
  "ignoredEventPatterns": [
    "Focus Time",
    "Lunch",
    "OOO",
    "Out of Office",
    "Blocked",
    "Hold",
    "Tentative"
  ]
}
```

## CLI Commands

```
mtg                 # Default: show time until next meeting
mtg --detail        # Show detailed view with upcoming events
mtg --json          # Output as JSON (for scripting/integrations)
mtg --no-color      # Disable ANSI colors
mtg --config        # Show current config location
mtg --help          # Show help
```

## JSON Output Structure

```json
{
  "currentEvent": null,
  "nextEvent": {
    "title": "Sprint Planning",
    "start": "2025-12-06T15:00:00Z",
    "end": "2025-12-06T16:00:00Z",
    "calendar": "mark.ferree@hayden.ai",
    "minutesUntil": 47
  },
  "upcomingEvents": [...],
  "bufferMinutes": 47,
  "suggestion": "Medium task: feature work, code review",
  "status": "free"
}
```

## Integration Ideas

### Shell Prompt Integration

Add to `.bashrc` or `.zshrc`:
```bash
mtg_prompt() {
  mtg --no-color 2>/dev/null || echo ""
}
PS1='$(mtg_prompt) \w $ '
```

### tmux Status Bar

Add to `.tmux.conf`:
```
set -g status-right '#(mtg --no-color 2>/dev/null)'
```

### Watch Mode

```bash
watch -n 60 mtg --detail
```

## MVP Scope

1. ✅ Native Swift CLI (~0.3s execution)
2. ✅ Query Calendar.app via EventKit
3. ✅ Calculate time until next event
4. ✅ Display time with ANSI colors
5. ✅ `--detail` flag shows upcoming events
6. ✅ `--json` flag for scripting
7. ✅ Basic event filtering (skip holidays, birthdays)
8. ✅ Config file support

## Future Ideas

- [ ] `mtg watch` - continuous display mode
- [ ] `mtg today` - show all meetings for today
- [ ] Homebrew formula for easy installation
- [ ] Slack status integration

## Platform Notes

**macOS only** - uses EventKit framework.

Requires calendar access permission (granted on first run).

## Privacy

- All data stays local
- No external API calls
- Uses EventKit to read local calendar cache
- Calendar.app handles Google/Exchange sync
