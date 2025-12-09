import EventKit
import Foundation

// MARK: - Configuration

struct Config: Codable {
    var hoursAhead: Int = 12
    var calendars: CalendarFilter = CalendarFilter()
    var ignoredEventPatterns: [String] = [
        "Focus Time", "Lunch", "OOO", "Out of Office",
        "Blocked", "Hold", "Tentative"
    ]

    struct CalendarFilter: Codable {
        var include: [String]? = nil
        var exclude: [String] = ["Birthdays", "US Holidays", "Siri Suggestions"]
    }
}

func loadConfig() -> Config {
    let configPaths = [
        FileManager.default.currentDirectoryPath + "/config.json",
        NSHomeDirectory() + "/.config/mtg/config.json",
        NSHomeDirectory() + "/.mtgrc.json"
    ]

    for path in configPaths {
        if FileManager.default.fileExists(atPath: path),
           let data = FileManager.default.contents(atPath: path),
           let config = try? JSONDecoder().decode(Config.self, from: data) {
            return config
        }
    }
    return Config()
}

// MARK: - ANSI Colors

struct Colors {
    static let green = "\u{001B}[32m"
    static let yellow = "\u{001B}[33m"
    static let orange = "\u{001B}[38;5;208m"
    static let red = "\u{001B}[31m"
    static let blue = "\u{001B}[34m"
    static let reset = "\u{001B}[0m"
}

// MARK: - Meeting Status

enum MeetingStatus {
    case free
    case inMeeting
    case clear
}

struct CalendarEvent {
    let title: String
    let start: Date
    let end: Date
    let calendar: String
    let isAllDay: Bool
}

struct MeetingState {
    let currentEvent: CalendarEvent?
    let nextEvent: CalendarEvent?
    let upcomingEvents: [CalendarEvent]
    let bufferMinutes: Int?
    let suggestion: String
    let status: MeetingStatus
}

// MARK: - Calendar Access

func getEvents(store: EKEventStore, config: Config) -> [CalendarEvent] {
    let now = Date()
    let endDate = Calendar.current.date(byAdding: .hour, value: config.hoursAhead, to: now)!

    let predicate = store.predicateForEvents(withStart: now, end: endDate, calendars: nil)
    let ekEvents = store.events(matching: predicate)

    return ekEvents.compactMap { event -> CalendarEvent? in
        let calendarName = event.calendar.title

        // Filter by calendar
        if let include = config.calendars.include, !include.contains(calendarName) {
            return nil
        }
        if config.calendars.exclude.contains(calendarName) {
            return nil
        }

        // Skip all-day events
        if event.isAllDay {
            return nil
        }

        return CalendarEvent(
            title: event.title ?? "Untitled",
            start: event.startDate,
            end: event.endDate,
            calendar: calendarName,
            isAllDay: event.isAllDay
        )
    }.sorted { $0.start < $1.start }
}

func filterRealMeetings(_ events: [CalendarEvent], config: Config) -> [CalendarEvent] {
    let patterns = config.ignoredEventPatterns.compactMap { pattern -> NSRegularExpression? in
        try? NSRegularExpression(pattern: pattern, options: .caseInsensitive)
    }

    return events.filter { event in
        let range = NSRange(event.title.startIndex..., in: event.title)
        return !patterns.contains { $0.firstMatch(in: event.title, range: range) != nil }
    }
}

func getMeetingState(store: EKEventStore, config: Config) -> MeetingState {
    let now = Date()
    let events = getEvents(store: store, config: config)
    let meetings = filterRealMeetings(events, config: config)

    if meetings.isEmpty {
        return MeetingState(
            currentEvent: nil,
            nextEvent: nil,
            upcomingEvents: [],
            bufferMinutes: nil,
            suggestion: "Deep work: no meetings on calendar",
            status: .clear
        )
    }

    var currentEvent: CalendarEvent? = nil
    var nextEvent: CalendarEvent? = nil
    var upcomingEvents: [CalendarEvent] = []

    for event in meetings {
        if event.start <= now && event.end > now {
            currentEvent = event
        } else if event.start > now {
            if nextEvent == nil {
                nextEvent = event
            }
            upcomingEvents.append(event)
            if upcomingEvents.count >= 5 { break }
        }
    }

    var bufferMinutes: Int? = nil
    var status: MeetingStatus = .free
    var suggestion = ""

    if let current = currentEvent {
        status = .inMeeting
        bufferMinutes = 0
        suggestion = "Currently in a meeting"

        // Find next event after current meeting ends
        for event in meetings {
            if event.start >= current.end {
                nextEvent = event
                break
            }
        }
    } else if let next = nextEvent {
        bufferMinutes = Int(next.start.timeIntervalSince(now) / 60)
        suggestion = getSuggestion(minutes: bufferMinutes!)
    }

    return MeetingState(
        currentEvent: currentEvent,
        nextEvent: nextEvent,
        upcomingEvents: upcomingEvents,
        bufferMinutes: bufferMinutes,
        suggestion: suggestion,
        status: status
    )
}

func getSuggestion(minutes: Int) -> String {
    switch minutes {
    case 120...: return "Deep work: architecture, complex bugs"
    case 60..<120: return "Medium task: feature work, code review"
    case 30..<60: return "Small task: PR review, quick fix"
    case 10..<30: return "Quick wins: emails, Slack, small PRs"
    default: return "Prep for meeting, grab coffee"
    }
}

// MARK: - Display

func getDisplayText(bufferMinutes: Int?, status: MeetingStatus) -> String {
    switch status {
    case .inMeeting: return "IN MTG"
    case .clear: return "Clear"
    case .free:
        guard let minutes = bufferMinutes else { return "Clear" }
        if minutes >= 120 { return "2h+" }
        if minutes >= 60 {
            let h = minutes / 60
            let m = minutes % 60
            return m > 0 ? "\(h)h \(m)m" : "\(h)h"
        }
        return "\(minutes)m"
    }
}

func getStatusColor(bufferMinutes: Int?, status: MeetingStatus, useColor: Bool) -> (color: String, emoji: String) {
    guard useColor else { return ("", "") }

    switch status {
    case .inMeeting: return (Colors.blue, "🔵")
    case .clear: return (Colors.green, "🟢")
    case .free:
        guard let minutes = bufferMinutes else { return (Colors.green, "🟢") }
        switch minutes {
        case 60...: return (Colors.green, "🟢")
        case 30..<60: return (Colors.yellow, "🟡")
        case 10..<30: return (Colors.orange, "🟠")
        default: return (Colors.red, "🔴")
        }
    }
}

func formatTime(_ date: Date) -> String {
    let formatter = DateFormatter()
    formatter.dateFormat = "h:mm a"
    return formatter.string(from: date)
}

func formatDuration(start: Date, end: Date) -> String {
    let minutes = Int(end.timeIntervalSince(start) / 60)
    if minutes >= 60 {
        let h = minutes / 60
        let m = minutes % 60
        return m > 0 ? "\(h)h \(m)m" : "\(h)h"
    }
    return "\(minutes)m"
}

// MARK: - Output Renderers

func renderSimple(_ state: MeetingState, useColor: Bool) -> String {
    let displayText = getDisplayText(bufferMinutes: state.bufferMinutes, status: state.status)
    let (color, emoji) = getStatusColor(bufferMinutes: state.bufferMinutes, status: state.status, useColor: useColor)
    let reset = useColor ? Colors.reset : ""

    var output = ""
    if useColor {
        output += "\(emoji) \(color)\(displayText)\(reset)"
    } else {
        output += displayText
    }

    switch state.status {
    case .clear:
        output += " - no more meetings today"
    case .inMeeting:
        if let next = state.nextEvent {
            output += " - \(next.title) ends at \(formatTime(next.end))"
        }
    case .free:
        if let next = state.nextEvent {
            output += " until \(next.title) (\(formatTime(next.start)))"
        }
    }

    return output
}

func renderDetail(_ state: MeetingState, useColor: Bool) -> String {
    let (color, emoji) = getStatusColor(bufferMinutes: state.bufferMinutes, status: state.status, useColor: useColor)
    let reset = useColor ? Colors.reset : ""

    var lines: [String] = []
    let width = 42

    func pad(_ s: String, _ len: Int) -> String {
        if s.count >= len { return String(s.prefix(len)) }
        return s + String(repeating: " ", count: len - s.count)
    }

    func line(_ content: String) -> String {
        return "│  \(pad(content, width - 4))│"
    }

    let top = "┌" + String(repeating: "─", count: width) + "┐"
    let sep = "│  " + String(repeating: "─", count: width - 4) + "  │"
    let bottom = "└" + String(repeating: "─", count: width) + "┘"

    lines.append(top)

    switch state.status {
    case .inMeeting:
        if let current = state.currentEvent {
            lines.append(line("Currently in: \(current.title)"))
            lines.append(line("ends at \(formatTime(current.end))"))
        }
    case .clear:
        lines.append(line("\(emoji) No more meetings today"))
    case .free:
        if let next = state.nextEvent {
            lines.append(line("Next: \(next.title)"))
            let displayText = getDisplayText(bufferMinutes: state.bufferMinutes, status: state.status)
            lines.append(line("in \(displayText) (\(formatTime(next.start)))"))
        }
    }

    // Show upcoming events
    let eventsToShow = state.status == .inMeeting
        ? Array(state.upcomingEvents.prefix(3))
        : Array(state.upcomingEvents.dropFirst().prefix(3))

    if !eventsToShow.isEmpty {
        lines.append(sep)
        lines.append(line("After that:"))
        for event in eventsToShow {
            let time = formatTime(event.start)
            let duration = formatDuration(start: event.start, end: event.end)
            let titleMax = 20
            let title = event.title.count > titleMax
                ? String(event.title.prefix(titleMax - 1)) + "…"
                : event.title
            lines.append(line("\(time)  \(title) (\(duration))"))
        }
    }

    // Suggestion
    if state.status != .inMeeting && !state.suggestion.isEmpty {
        lines.append(sep)
        let suggestionLine = "\(emoji) \(state.suggestion)"
        lines.append(line(String(suggestionLine.prefix(width - 4))))
    }

    lines.append(bottom)

    if useColor {
        return lines.map { "\(color)\($0)\(reset)" }.joined(separator: "\n")
    }
    return lines.joined(separator: "\n")
}

func renderJSON(_ state: MeetingState) -> String {
    let formatter = ISO8601DateFormatter()
    formatter.formatOptions = [.withInternetDateTime]

    func eventToDict(_ event: CalendarEvent?) -> [String: Any]? {
        guard let e = event else { return nil }
        return [
            "title": e.title,
            "start": formatter.string(from: e.start),
            "end": formatter.string(from: e.end),
            "calendar": e.calendar,
            "isAllDay": e.isAllDay
        ]
    }

    var dict: [String: Any] = [
        "bufferMinutes": state.bufferMinutes as Any,
        "suggestion": state.suggestion,
        "status": {
            switch state.status {
            case .free: return "free"
            case .inMeeting: return "in_meeting"
            case .clear: return "clear"
            }
        }()
    ]

    if let current = eventToDict(state.currentEvent) {
        dict["currentEvent"] = current
    }
    if let next = eventToDict(state.nextEvent) {
        var nextDict = next
        if let buffer = state.bufferMinutes {
            nextDict["minutesUntil"] = buffer
        }
        dict["nextEvent"] = nextDict
    }
    dict["upcomingEvents"] = state.upcomingEvents.compactMap { eventToDict($0) }

    if let data = try? JSONSerialization.data(withJSONObject: dict, options: [.prettyPrinted, .sortedKeys]),
       let json = String(data: data, encoding: .utf8) {
        return json
    }
    return "{}"
}

// MARK: - CLI

func printHelp() {
    print("""
    mtg - Meeting Buffer CLI

    Shows time until your next meeting. Answers: "Do I have time to start this task?"

    USAGE:
      mtg [OPTIONS]

    OPTIONS:
      -d, --detail     Show detailed view with upcoming events
      -j, --json       Output as JSON (for scripting/integrations)
          --no-color   Disable ANSI colors
      -c, --config     Show current config location and settings
      -h, --help       Show this help message

    EXAMPLES:
      mtg              # Quick view: time until next meeting
      mtg --detail     # Detailed view with upcoming events
      mtg --json       # JSON output for scripting
      mtg --no-color   # Plain text (for shell prompts)

    CONFIG:
      Config file is searched in order:
        1. ./config.json (current directory)
        2. ~/.config/mtg/config.json
        3. ~/.mtgrc.json

    TIME COLORS:
      🟢 Green   > 1 hour    Deep work time
      🟡 Yellow  30-60 min   Medium task ok
      🟠 Orange  10-30 min   Quick task only
      🔴 Red     < 10 min    Wrap up
      🔵 Blue    In meeting  Currently busy
    """)
}

func printConfig() {
    let configPaths = [
        FileManager.default.currentDirectoryPath + "/config.json",
        NSHomeDirectory() + "/.config/mtg/config.json",
        NSHomeDirectory() + "/.mtgrc.json"
    ]

    print("Meeting Buffer Config\n")

    var foundPath: String? = nil
    for path in configPaths {
        if FileManager.default.fileExists(atPath: path) {
            foundPath = path
            break
        }
    }

    if let path = foundPath {
        print("Loaded from: \(path)\n")
    } else {
        print("No config file found. Using defaults.\n")
        print("Searched paths:")
        for path in configPaths {
            print("  - \(path)")
        }
        print("")
    }

    let config = loadConfig()
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    if let data = try? encoder.encode(config),
       let json = String(data: data, encoding: .utf8) {
        print("Current settings:")
        print(json)
    }
}

// MARK: - Main

func requestCalendarAccess(store: EKEventStore, completion: @escaping (Bool, Error?) -> Void) {
    if #available(macOS 14.0, *) {
        store.requestFullAccessToEvents(completion: completion)
    } else {
        store.requestAccess(to: .event, completion: completion)
    }
}

func main() {
    let args = CommandLine.arguments

    var showDetail = false
    var showJSON = false
    var useColor = true
    var showConfig = false
    var showHelp = false

    for arg in args.dropFirst() {
        switch arg {
        case "-d", "--detail": showDetail = true
        case "-j", "--json": showJSON = true
        case "--no-color": useColor = false
        case "-c", "--config": showConfig = true
        case "-h", "--help": showHelp = true
        default: break
        }
    }

    if showHelp {
        printHelp()
        exit(0)
    }

    if showConfig {
        printConfig()
        exit(0)
    }

    let store = EKEventStore()
    let semaphore = DispatchSemaphore(value: 0)

    requestCalendarAccess(store: store) { granted, error in
        defer { semaphore.signal() }

        guard granted else {
            fputs("Error: Calendar access not granted. Please grant access in System Settings > Privacy & Security > Calendars\n", stderr)
            exit(1)
        }

        let config = loadConfig()
        let state = getMeetingState(store: store, config: config)

        if showJSON {
            print(renderJSON(state))
        } else if showDetail {
            print(renderDetail(state, useColor: useColor))
        } else {
            print(renderSimple(state, useColor: useColor))
        }
    }

    semaphore.wait()
}

main()
