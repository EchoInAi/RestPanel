import Foundation

public enum WorkMode: String, Codable, CaseIterable { case interval, pomodoro }
public enum TrackingMode: String, Codable, CaseIterable { case automatic, continuous }
public enum ReminderStyle: String, Codable, CaseIterable { case strict, flexible, soundOnly }
public enum BackgroundStyle: String, Codable, CaseIterable { case theme, forest, dusk, plain, custom }
public enum AppTheme: String, Codable, CaseIterable {
    case dopamine, twinDial
    public static let defaultTheme: Self = .dopamine
}

public struct Settings: Codable, Equatable {
    public var mode: WorkMode = .interval
    public var tracking: TrackingMode = .automatic
    public var reminderStyle: ReminderStyle = .strict
    public var workMinutes: Double = 30
    public var restMinutes: Double = 3
    public var focusMinutes: Double = 25
    public var shortRestMinutes: Double = 5
    public var longRestMinutes: Double = 15
    public var longRestEvery: Int = 4
    public var warningSeconds: Double = 60
    public var soundEnabled = true
    public var floatingClock = false
    public var shortcutChoice: EmergencyShortcut?
    public var emergencyShortcut: EmergencyShortcut {
        get { shortcutChoice ?? .defaultShortcut }
        set { shortcutChoice = newValue }
    }
    public var background: BackgroundStyle = .theme
    // Optional storage lets snapshots from older versions decode without losing their data.
    public var themeChoice: String? = AppTheme.defaultTheme.rawValue
    public var theme: AppTheme {
        get {
            if themeChoice == "surreal" || themeChoice == "blackTech" { return .twinDial }
            return themeChoice.flatMap(AppTheme.init(rawValue:)) ?? .defaultTheme
        }
        set { themeChoice = newValue.rawValue }
    }
    public var hasStarted = false
    public init() {}

    public mutating func validate() {
        if emergencyShortcut.validationMessage != nil { shortcutChoice = nil }
        if themeChoice == nil {
            if background != .custom { background = .theme }
            theme = .defaultTheme
        }
        // Write the current identifier on the next save, including for retired themes.
        themeChoice = theme.rawValue
        func bound(_ x: Double, _ lo: Double, _ hi: Double, _ fallback: Double) -> Double {
            x.isFinite ? min(hi, max(lo, x)) : fallback
        }
        workMinutes = bound(workMinutes, 1, 240, 30)
        restMinutes = bound(restMinutes, 1, 60, 3)
        focusMinutes = bound(focusMinutes, 1, 240, 25)
        shortRestMinutes = bound(shortRestMinutes, 1, 60, 5)
        longRestMinutes = bound(longRestMinutes, 1, 120, 15)
        longRestEvery = min(12, max(2, longRestEvery))
        warningSeconds = bound(warningSeconds, 10, 120, 60)
    }
    public var workSeconds: Double { (mode == .interval ? workMinutes : focusMinutes) * 60 }
    public var basicRestSeconds: Double { (mode == .interval ? restMinutes : shortRestMinutes) * 60 }

    /// Compare durations in the selected mode so switching alone preserves both timers.
    public func changesCurrentCycle(from old: Settings) -> Bool {
        switch mode {
        case .interval:
            return workMinutes != old.workMinutes || restMinutes != old.restMinutes
        case .pomodoro:
            return focusMinutes != old.focusMinutes || shortRestMinutes != old.shortRestMinutes ||
                longRestMinutes != old.longRestMinutes || longRestEvery != old.longRestEvery
        }
    }
}

public struct DayStats: Codable, Equatable {
    public var usageSeconds: Double = 0
    public var breaksCompleted = 0
    public var naturalBreaks = 0
    public var pomodoros = 0
    public var emergencyExits = 0
    public init() {}
}

public struct RestSession: Codable, Equatable {
    public var startedAt: Date
    public var endsAt: Date
    public var strict: Bool
    public var pomodoro: Bool
    public var longRest: Bool
    public var reminderOnly: Bool? = nil
    public var isReminderOnly: Bool { reminderOnly == true }
    public var duration: Double { endsAt.timeIntervalSince(startedAt) }
}

public enum EngineEvent: Equatable {
    case warning, breakStarted, breakFinished, naturalBreak, emergencyExit
}

private struct Credit: Codable {
    var start: Date
    var end: Date
    var day: String
    var cycle: Int
}

// Only the foreground mode earns time. The other one holds its place, even across launches.
private struct SuspendedCycle: Codable {
    var elapsed: Double
    var paused: Bool
    var warned: Bool
    var graceRemaining: Double
    var idleDeferral: Bool?
}

/// A deterministic clock. No UI, permissions, keyboard contents or network access.
public struct TimerEngine: Codable {
    public private(set) var settings: Settings
    public private(set) var workElapsed: Double = 0
    public private(set) var completedFocusCount = 0
    public private(set) var rest: RestSession?
    public private(set) var dndUntil: Date?
    public private(set) var paused = false
    public private(set) var isAway = false
    public private(set) var statistics: [String: DayStats] = [:]
    public private(set) var lastSample: Date?
    private var awaySince: Date?
    private var awaySatisfied = false
    private var warned = false
    private var graceRemaining: Double = 0
    private var cycle = 0
    private var credits: [Credit] = []
    private var idleDeferral: Bool?
    private var suspended: SuspendedCycle?
    public static let idleThreshold: Double = 120

    public init(settings: Settings = Settings()) {
        var valid = settings
        valid.validate()
        self.settings = valid
    }

    public static func dayKey(_ date: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
    }
    public var workRemaining: Double { max(graceRemaining, max(0, settings.workSeconds - workElapsed)) }
    public var preparingFocus: Bool { settings.mode == .pomodoro && paused && workElapsed == 0 }
    public func remaining(at date: Date) -> Double {
        rest.map { max(0, $0.endsAt.timeIntervalSince(date)) } ?? workRemaining
    }
    public var currentRestSeconds: Double {
        settings.mode == .pomodoro && (completedFocusCount + 1) % settings.longRestEvery == 0
            ? settings.longRestMinutes * 60 : settings.basicRestSeconds
    }
    public func isDND(at date: Date) -> Bool { dndUntil.map { $0 > date } ?? false }

    @discardableResult public mutating func updateSettings(_ new: Settings, at now: Date? = nil) -> Bool {
        guard rest == nil else { return false }
        var valid = new
        valid.validate()
        if valid.mode != settings.mode {
            let previous = suspended
            suspended = SuspendedCycle(elapsed: workElapsed, paused: paused, warned: warned,
                                       graceRemaining: graceRemaining, idleDeferral: idleDeferral)
            cycle += 1
            workElapsed = previous?.elapsed ?? 0
            // Focus always waits for confirmation. Interval timing keeps its previous pause state.
            paused = valid.mode == .pomodoro || previous?.paused == true
            warned = previous?.warned ?? false
            graceRemaining = previous?.graceRemaining ?? 0
            idleDeferral = previous?.idleDeferral
            // An idle sample from the new mode must never retract the previous mode's time.
            credits.removeAll()
            awaySince = nil; isAway = false; awaySatisfied = false
            if let now { lastSample = now }
        }
        if valid.changesCurrentCycle(from: settings) {
            resetCycle()
            if let now { lastSample = now }
        }
        if valid.tracking != settings.tracking { awaySince = nil; isAway = false; awaySatisfied = false }
        settings = valid
        return true
    }

    @discardableResult public mutating func restartCycle(at now: Date) -> Bool {
        guard rest == nil else { return false }
        resetCycle(); lastSample = now
        return true
    }

    @discardableResult public mutating func setPaused(_ value: Bool, at now: Date) -> Bool {
        guard rest == nil else { return false }
        paused = value
        lastSample = now
        return true
    }

    @discardableResult public mutating func setDND(minutes: Double?, at now: Date) -> Bool {
        guard rest == nil else { return false }
        if let minutes { dndUntil = now.addingTimeInterval(min(480, max(1, minutes)) * 60) }
        else if dndUntil != nil {
            dndUntil = nil
            graceRemaining = min(settings.warningSeconds, settings.workSeconds)
            warned = false
        }
        return true
    }

    /// Called after loading a saved snapshot. App-closed time is never counted as screen use.
    public mutating func resume(at now: Date) -> [EngineEvent] {
        settings.validate()
        credits = []
        awaySince = nil; isAway = false; awaySatisfied = false
        if let previous = lastSample, now.timeIntervalSince(previous) >= currentRestSeconds, rest == nil, !paused {
            resetCycle()
        }
        lastSample = now
        if let session = rest, now >= session.endsAt { return finishBreak(at: now) }
        return []
    }

    public mutating func tick(at now: Date, idleSeconds: Double, unavailable: Bool = false) -> [EngineEvent] {
        guard let previous = lastSample else { lastSample = now; return [] }
        lastSample = now
        let rawDelta = now.timeIntervalSince(previous)
        guard rawDelta >= 0 else { credits = []; return [] }
        if let session = rest {
            // A non-blocking break may still include screen use, but never focus progress.
            if session.isReminderOnly && settings.hasStarted && !paused {
                let idle = idleSeconds.isFinite ? max(0, idleSeconds) : 0
                if settings.tracking == .automatic && idle >= Self.idleThreshold {
                    retractCredits(since: now.addingTimeInterval(-idle))
                } else if !unavailable && rawDelta <= 10 {
                    let end = min(now, session.endsAt)
                    if end > previous { addCredit(from: previous, to: end) }
                }
                pruneCredits(at: now)
            }
            if now >= session.endsAt { return finishBreak(at: now) }
            return []
        }
        guard settings.hasStarted, !paused else { return [] }

        var events: [EngineEvent] = []
        if let end = dndUntil, now >= end {
            dndUntil = nil
            graceRemaining = min(settings.warningSeconds, settings.workSeconds)
            warned = false
        }
        let idle = idleSeconds.isFinite ? max(0, idleSeconds) : 0
        let autoAway = settings.tracking == .automatic && idle >= Self.idleThreshold
        // Large tick gaps are sleep/stall time, never invented active usage.
        let gap = rawDelta > 10
        if unavailable || autoAway || gap {
            if awaySince == nil {
                awaySince = autoAway ? now.addingTimeInterval(-idle) : previous
            } else if autoAway {
                awaySince = min(awaySince!, now.addingTimeInterval(-idle))
            }
            if autoAway { retractCredits(since: now.addingTimeInterval(-idle)) }
            isAway = true
            if !awaySatisfied, let since = awaySince, now.timeIntervalSince(since) >= currentRestSeconds {
                if workElapsed > 0 {
                    statistics[Self.dayKey(now), default: DayStats()].naturalBreaks += 1
                    events.append(.naturalBreak)
                }
                resetCycle()
                awaySatisfied = true
            }
            pruneCredits(at: now)
            return events
        }
        if isAway {
            if !awaySatisfied, let since = awaySince, now.timeIntervalSince(since) >= currentRestSeconds {
                if workElapsed > 0 {
                    statistics[Self.dayKey(now), default: DayStats()].naturalBreaks += 1
                    events.append(.naturalBreak)
                }
                resetCycle()
            }
            awaySince = nil; awaySatisfied = false; isAway = false
            return events // The transition interval may still include time away.
        }

        addCredit(from: previous, to: now)
        workElapsed += rawDelta
        graceRemaining = max(0, graceRemaining - rawDelta)
        pruneCredits(at: now)
        guard !isDND(at: now) else { return events }
        // 到点时已经一段时间没有输入，等待确认离开；恢复操作后留出预告时间。
        if settings.tracking == .automatic && workRemaining <= 0 && idle >= min(30, settings.workSeconds / 2) {
            idleDeferral = true
            return events
        }
        if idleDeferral == true {
            idleDeferral = nil
            graceRemaining = min(10, settings.warningSeconds)
            warned = false
        }
        if !warned && workRemaining <= min(settings.warningSeconds, settings.workSeconds) {
            warned = true
            events.append(.warning)
        }
        if workRemaining <= 0 {
            let duration = currentRestSeconds
            rest = RestSession(startedAt: now, endsAt: now.addingTimeInterval(duration),
                               strict: settings.reminderStyle == .strict,
                               pomodoro: settings.mode == .pomodoro,
                               longRest: settings.mode == .pomodoro && duration == settings.longRestMinutes * 60
                                   && (completedFocusCount + 1) % settings.longRestEvery == 0,
                               reminderOnly: settings.reminderStyle == .soundOnly)
            events.append(.breakStarted)
        }
        return events
    }

    public mutating func emergencyExit(at now: Date) -> [EngineEvent] {
        guard rest != nil else { return [] }
        statistics[Self.dayKey(now), default: DayStats()].emergencyExits += 1
        rest = nil; resetCycle(); lastSample = now
        return [.emergencyExit]
    }
    public mutating func skipFlexibleBreak(at now: Date) -> Bool {
        guard let session = rest, !session.strict else { return false }
        rest = nil; resetCycle(); lastSample = now
        return true
    }
    private mutating func finishBreak(at now: Date) -> [EngineEvent] {
        guard let session = rest else { return [] }
        statistics[Self.dayKey(session.endsAt), default: DayStats()].breaksCompleted += 1
        if session.pomodoro {
            completedFocusCount += 1
            statistics[Self.dayKey(session.endsAt), default: DayStats()].pomodoros += 1
        }
        rest = nil; resetCycle(); lastSample = now
        isAway = false; awaySince = nil; awaySatisfied = false
        return [.breakFinished]
    }
    private mutating func resetCycle() {
        workElapsed = 0; warned = false; graceRemaining = 0; idleDeferral = nil; cycle += 1
    }
    private mutating func addCredit(from start: Date, to end: Date) {
        var cursor = start
        while cursor < end {
            let day = Self.dayKey(cursor)
            let next = Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: cursor))!
            let stop = min(end, next)
            statistics[day, default: DayStats()].usageSeconds += stop.timeIntervalSince(cursor)
            credits.append(Credit(start: cursor, end: stop, day: day, cycle: cycle))
            cursor = stop
        }
    }
    private mutating func retractCredits(since cutoff: Date) {
        var retained: [Credit] = []
        for var credit in credits {
            if credit.end > cutoff {
                let remove = credit.end.timeIntervalSince(max(cutoff, credit.start))
                statistics[credit.day, default: DayStats()].usageSeconds = max(0, (statistics[credit.day]?.usageSeconds ?? 0) - remove)
                if credit.cycle == cycle { workElapsed = max(0, workElapsed - remove) }
                credit.end = max(credit.start, cutoff)
            }
            if credit.end > credit.start { retained.append(credit) }
        }
        credits = retained
    }
    private mutating func pruneCredits(at date: Date) {
        credits.removeAll { $0.end < date.addingTimeInterval(-Self.idleThreshold - 10) }
    }
}
