import EventKit
import Foundation

struct ListInfo: Codable {
    let id: String
    let title: String
    let source: String
    let openCount: Int
}

struct MatchResult: Codable {
    let query: String
    let normalizedQuery: String
    let exact: ListInfo?
    let candidates: [ListInfo]
}

struct ReminderInfo: Codable {
    let id: String
    let title: String
    let notes: String?
    let url: String?
    let priority: Int
    let isCompleted: Bool
    let dueDate: String?
    let createdAt: String?
}

struct FetchResult: Codable {
    let list: ListInfo
    let reminders: [ReminderInfo]
}

struct CompleteResult: Codable {
    let id: String
    let title: String
    let isCompleted: Bool
    let url: String?
    let notes: String?
}

func fail(_ message: String) -> Never {
    fputs("Error: \(message)\n", stderr)
    exit(1)
}

func emitJSON<T: Encodable>(_ value: T) {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    do {
        let data = try encoder.encode(value)
        if let str = String(data: data, encoding: .utf8) {
            print(str)
        }
    } catch {
        fail("Failed to encode JSON: \(error)")
    }
}

func normalize(_ s: String) -> String {
    let folded = s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US_POSIX"))
    let allowed = CharacterSet.alphanumerics
    return String(folded.unicodeScalars.filter { allowed.contains($0) })
}

func requestStore() -> EKEventStore {
    let store = EKEventStore()
    let sem = DispatchSemaphore(value: 0)
    var granted = false
    var authError: Error?

    if #available(macOS 14.0, *) {
        store.requestFullAccessToReminders { ok, err in
            granted = ok
            authError = err
            sem.signal()
        }
    } else {
        store.requestAccess(to: .reminder) { ok, err in
            granted = ok
            authError = err
            sem.signal()
        }
    }
    sem.wait()

    if !granted {
        let detail = authError?.localizedDescription ?? "permission denied"
        fail("Access to Apple Reminders was denied (\(detail)). Grant Reminders access in System Settings > Privacy & Security > Reminders.")
    }
    return store
}

func fetchRemindersSync(store: EKEventStore, calendars: [EKCalendar], includeCompleted: Bool) -> [EKReminder] {
    let predicate = includeCompleted
        ? store.predicateForReminders(in: calendars)
        : store.predicateForIncompleteReminders(withDueDateStarting: nil, ending: nil, calendars: calendars)

    let sem = DispatchSemaphore(value: 0)
    var results: [EKReminder] = []
    store.fetchReminders(matching: predicate) { list in
        results = list ?? []
        sem.signal()
    }
    sem.wait()
    return results
}

func listInfos(store: EKEventStore) -> [(EKCalendar, ListInfo)] {
    let calendars = store.calendars(for: .reminder)
    let allOpen = fetchRemindersSync(store: store, calendars: calendars, includeCompleted: false)
    var counts: [String: Int] = [:]
    for r in allOpen {
        counts[r.calendar.calendarIdentifier, default: 0] += 1
    }
    return calendars.map { cal in
        let info = ListInfo(
            id: cal.calendarIdentifier,
            title: cal.title,
            source: cal.source.title,
            openCount: counts[cal.calendarIdentifier, default: 0]
        )
        return (cal, info)
    }
}

func formatDateComponents(_ comps: DateComponents?) -> String? {
    guard let comps = comps, let date = Calendar.current.date(from: comps) else { return nil }
    let fmt = ISO8601DateFormatter()
    return fmt.string(from: date)
}

func formatDate(_ date: Date?) -> String? {
    guard let date = date else { return nil }
    let fmt = ISO8601DateFormatter()
    return fmt.string(from: date)
}

func toReminderInfo(_ r: EKReminder) -> ReminderInfo {
    let trimmedNotes = r.notes?.trimmingCharacters(in: .whitespacesAndNewlines)
    return ReminderInfo(
        id: r.calendarItemIdentifier,
        title: r.title ?? "",
        notes: (trimmedNotes?.isEmpty == false) ? trimmedNotes : nil,
        url: r.url?.absoluteString,
        priority: r.priority,
        isCompleted: r.isCompleted,
        dueDate: formatDateComponents(r.dueDateComponents),
        createdAt: formatDate(r.creationDate)
    )
}

func resolveCalendar(store: EKEventStore, query: String) -> (EKCalendar, ListInfo) {
    let entries = listInfos(store: store)
    if let byId = entries.first(where: { $0.0.calendarIdentifier.caseInsensitiveCompare(query) == .orderedSame }) {
        return byId
    }
    if let byExactTitle = entries.first(where: { $0.0.title.caseInsensitiveCompare(query) == .orderedSame }) {
        return byExactTitle
    }
    let norm = normalize(query)
    if !norm.isEmpty, let byNorm = entries.first(where: { normalize($0.0.title) == norm }) {
        return byNorm
    }
    let available = entries.map { $0.1.title }.joined(separator: ", ")
    fail("Reminder list '\(query)' not found. Available lists: \(available)")
}

func usage() -> Never {
    let text = """
    Usage:
      reminders.sh lists
      reminders.sh match <repo-or-list-name>
      reminders.sh fetch <list-name-or-id> [--all]
      reminders.sh complete <reminder-id> [--url <url>] [--note <text>] [--keep-open]
    """
    fputs(text + "\n", stderr)
    exit(2)
}

let args = Array(CommandLine.arguments.dropFirst())
guard let command = args.first else { usage() }

let store = requestStore()

switch command {
case "lists":
    let entries = listInfos(store: store)
    emitJSON(entries.map { $0.1 })

case "match":
    guard args.count >= 2 else { usage() }
    let query = args[1]
    let normQuery = normalize(query)
    let entries = listInfos(store: store)
    let exact = entries.first(where: { normalize($0.0.title) == normQuery })?.1
    let candidates = entries.map { $0.1 }.filter { info in
        let normTitle = normalize(info.title)
        if normTitle == normQuery { return true }
        if !normQuery.isEmpty && !normTitle.isEmpty {
            return normTitle.contains(normQuery) || normQuery.contains(normTitle)
        }
        return false
    }
    emitJSON(MatchResult(query: query, normalizedQuery: normQuery, exact: exact, candidates: candidates))

case "fetch":
    guard args.count >= 2 else { usage() }
    let target = args[1]
    let includeCompleted = args.dropFirst(2).contains("--all")
    let (cal, info) = resolveCalendar(store: store, query: target)
    let reminders = fetchRemindersSync(store: store, calendars: [cal], includeCompleted: includeCompleted)
        .sorted { ($0.creationDate ?? .distantPast) < ($1.creationDate ?? .distantPast) }
        .map(toReminderInfo)
    emitJSON(FetchResult(list: info, reminders: reminders))

case "complete":
    guard args.count >= 2 else { usage() }
    let reminderId = args[1]
    var issueUrl: String?
    var extraNote: String?
    var keepOpen = false

    var i = 2
    while i < args.count {
        switch args[i] {
        case "--url":
            guard i + 1 < args.count else { fail("Missing value for --url") }
            issueUrl = args[i + 1]
            i += 2
        case "--note":
            guard i + 1 < args.count else { fail("Missing value for --note") }
            extraNote = args[i + 1]
            i += 2
        case "--keep-open":
            keepOpen = true
            i += 1
        default:
            fail("Unknown option: \(args[i])")
        }
    }

    guard let item = store.calendarItem(withIdentifier: reminderId) as? EKReminder else {
        fail("Reminder with id '\(reminderId)' not found.")
    }

    var notesParts: [String] = []
    if let existing = item.notes?.trimmingCharacters(in: .whitespacesAndNewlines), !existing.isEmpty {
        notesParts.append(existing)
    }

    if let urlStr = issueUrl {
        if item.url == nil, let parsed = URL(string: urlStr) {
            item.url = parsed
        }
        let line = "GitHub Issue: \(urlStr)"
        if !(item.notes ?? "").contains(urlStr) {
            notesParts.append(line)
        }
    }

    if let note = extraNote, !note.isEmpty {
        notesParts.append(note)
    }

    if !notesParts.isEmpty {
        item.notes = notesParts.joined(separator: "\n")
    }

    if !keepOpen {
        item.isCompleted = true
        item.completionDate = Date()
    }

    do {
        try store.save(item, commit: true)
    } catch {
        fail("Failed to save reminder: \(error.localizedDescription)")
    }

    emitJSON(CompleteResult(
        id: item.calendarItemIdentifier,
        title: item.title ?? "",
        isCompleted: item.isCompleted,
        url: item.url?.absoluteString,
        notes: item.notes
    ))

default:
    usage()
}
