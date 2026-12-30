#if STANDALONE_TEST
import Foundation
class XCTestCase {}
private var failureCount = 0
func check(_ condition: Bool, _ message: String, file: StaticString, line: UInt) {
    if !condition { failureCount += 1; print("FAIL \(file):\(line) \(message)") }
}
func XCTAssertEqual<T: Equatable>(_ lhs: T, _ rhs: T, file: StaticString = #file, line: UInt = #line) {
    check(lhs == rhs, "\(lhs) != \(rhs)", file: file, line: line)
}
func XCTAssertTrue(_ value: Bool, file: StaticString = #file, line: UInt = #line) { check(value, "Expected true", file: file, line: line) }
func XCTAssertFalse(_ value: Bool, file: StaticString = #file, line: UInt = #line) { check(!value, "Expected false", file: file, line: line) }
func XCTAssertNil<T>(_ value: T?, file: StaticString = #file, line: UInt = #line) { check(value == nil, "Expected nil", file: file, line: line) }
func XCTAssertNotNil<T>(_ value: T?, file: StaticString = #file, line: UInt = #line) { check(value != nil, "Expected non-nil", file: file, line: line) }
#else
import XCTest
@testable import RestCore
#endif

final class TimerEngineTests: XCTestCase {
    private let base = Date(timeIntervalSince1970: 1_800_000_000)

    private func make(_ configure: (inout Settings) -> Void = { _ in }) -> TimerEngine {
        var settings = Settings(); settings.hasStarted = true; configure(&settings)
        var engine = TimerEngine(settings: settings)
        _ = engine.tick(at: base, idleSeconds: 0)
        return engine
    }

    @discardableResult
    private func advance(
        _ engine: inout TimerEngine, from start: Int, seconds: Int,
        idle: Bool = false, unavailable: Bool = false
    ) -> [EngineEvent] {
        guard seconds > 0 else { return [] }
        var events: [EngineEvent] = []
        for i in 1...seconds {
            events += engine.tick(
                at: base.addingTimeInterval(Double(start + i)),
                idleSeconds: idle ? Double(i) : 0,
                unavailable: unavailable
            )
        }
        return events
    }

    func testAutomaticMonitoringStartsOnlyAfterOnboarding() {
        var e = TimerEngine()
        _ = e.tick(at: base, idleSeconds: 0)
        advance(&e, from: 0, seconds: 30)
        XCTAssertEqual(e.workElapsed, 0)
        XCTAssertTrue(e.statistics.isEmpty)
    }
    func testActiveWorkTriggersWarningThenStrictRest() {
        var e = make { $0.workMinutes = 2 }
        let first = advance(&e, from: 0, seconds: 60)
        XCTAssertEqual(first, [.warning]); XCTAssertNil(e.rest)
        let second = advance(&e, from: 60, seconds: 60)
        XCTAssertTrue(second.contains(.breakStarted)); XCTAssertEqual(e.rest?.strict, true)
        XCTAssertEqual(e.remaining(at: base.addingTimeInterval(120)), 180)
    }
    func testIdleTimeIsRetractedFromCycleAndDailyStats() {
        var e = make()
        advance(&e, from: 0, seconds: 60)
        advance(&e, from: 60, seconds: 119, idle: true)
        XCTAssertEqual(e.workElapsed, 179)
        _ = e.tick(at: base.addingTimeInterval(180), idleSeconds: 120)
        XCTAssertEqual(e.workElapsed, 60)
        XCTAssertEqual(e.statistics.values.reduce(0) { $0 + $1.usageSeconds }, 60)
        XCTAssertTrue(e.isAway)
    }
    func testLongAbsenceCompletesOneNaturalRestOnly() {
        var e = make()
        advance(&e, from: 0, seconds: 60)
        let events = advance(&e, from: 60, seconds: 600, idle: true)
        XCTAssertEqual(events.filter { $0 == .naturalBreak }.count, 1)
        XCTAssertEqual(e.workElapsed, 0)
        XCTAssertEqual(e.statistics.values.reduce(0) { $0 + $1.naturalBreaks }, 1)
    }
    func testContinuousModeCountsReadingWithoutInput() {
        var e = make { $0.tracking = .continuous }
        advance(&e, from: 0, seconds: 180, idle: true)
        XCTAssertEqual(e.workElapsed, 180)
        XCTAssertFalse(e.isAway)
    }
    func testTrackingSwitchPreservesProgressPauseAndReminderStyle() {
        var e = make { $0.reminderStyle = .flexible }
        advance(&e, from: 0, seconds: 90)
        _ = e.setPaused(true, at: base.addingTimeInterval(90))
        let statistics = e.statistics
        let remaining = e.workRemaining
        var s = e.settings; s.tracking = .continuous
        XCTAssertTrue(e.updateSettings(s, at: base.addingTimeInterval(90)))
        XCTAssertEqual(e.workRemaining, remaining)
        XCTAssertEqual(e.statistics, statistics)
        XCTAssertTrue(e.paused)
        XCTAssertEqual(e.settings.reminderStyle, .flexible)
        _ = e.setPaused(false, at: base.addingTimeInterval(90))
        advance(&e, from: 90, seconds: 180, idle: true)
        XCTAssertEqual(e.workElapsed, 270)
        XCTAssertFalse(e.isAway)
        s = e.settings; s.tracking = .automatic
        XCTAssertTrue(e.updateSettings(s, at: base.addingTimeInterval(270)))
        XCTAssertEqual(e.workElapsed, 270)
        XCTAssertEqual(e.settings.reminderStyle, .flexible)
    }
    func testSleepNeverCountsAsUsageInEitherMode() {
        for mode in TrackingMode.allCases {
            var e = make { $0.tracking = mode }
            advance(&e, from: 0, seconds: 30)
            advance(&e, from: 30, seconds: 200, unavailable: true)
            XCTAssertEqual(e.statistics.values.reduce(0) { $0 + $1.usageSeconds }, 30)
            XCTAssertEqual(e.workElapsed, 0)
        }
    }
    func testLargeTimerGapDoesNotInventActivity() {
        var e = make()
        advance(&e, from: 0, seconds: 30)
        _ = e.tick(at: base.addingTimeInterval(3600), idleSeconds: 0)
        XCTAssertEqual(e.statistics.values.reduce(0) { $0 + $1.usageSeconds }, 30)
        XCTAssertEqual(e.workElapsed, 0)
    }
    func testDNDDefersBreakAndProvidesFreshWarning() {
        var e = make { $0.workMinutes = 1 }
        XCTAssertTrue(e.setDND(minutes: 2, at: base))
        let suppressed = advance(&e, from: 0, seconds: 119)
        XCTAssertTrue(suppressed.isEmpty); XCTAssertNil(e.rest)
        let warning = advance(&e, from: 119, seconds: 1)
        XCTAssertEqual(warning, [.warning]); XCTAssertNil(e.rest)
        advance(&e, from: 120, seconds: 58)
        XCTAssertNil(e.rest)
        advance(&e, from: 178, seconds: 1)
        XCTAssertNotNil(e.rest)
    }
    func testStrictSessionRejectsSettingsPauseAndDNDChanges() {
        var e = make { $0.workMinutes = 1 }
        advance(&e, from: 0, seconds: 60)
        let original = e.rest
        var s = e.settings; s.reminderStyle = .flexible; s.restMinutes = 1
        XCTAssertFalse(e.updateSettings(s))
        XCTAssertFalse(e.setPaused(true, at: base.addingTimeInterval(60)))
        XCTAssertFalse(e.setDND(minutes: 60, at: base.addingTimeInterval(60)))
        XCTAssertFalse(e.skipFlexibleBreak(at: base.addingTimeInterval(60)))
        XCTAssertEqual(e.rest, original)
    }
    func testEmergencyExitIsNotACompletedBreakOrPomodoro() {
        var e = make { $0.mode = .pomodoro; $0.focusMinutes = 1 }
        advance(&e, from: 0, seconds: 60)
        XCTAssertEqual(e.emergencyExit(at: base.addingTimeInterval(61)), [.emergencyExit])
        XCTAssertNil(e.rest)
        XCTAssertEqual(e.statistics.values.reduce(0) { $0 + $1.emergencyExits }, 1)
        XCTAssertEqual(e.statistics.values.reduce(0) { $0 + $1.breaksCompleted + $1.pomodoros }, 0)
    }
    func testPomodoroLongRestAfterFourthFocus() {
        var e = make { $0.mode = .pomodoro; $0.focusMinutes = 1; $0.shortRestMinutes = 1; $0.longRestMinutes = 2 }
        var second = 0
        for count in 1...4 {
            advance(&e, from: second, seconds: 60); second += 60
            XCTAssertEqual(e.rest?.duration, count == 4 ? 120 : 60)
            XCTAssertEqual(e.rest?.longRest, count == 4)
            let duration = count == 4 ? 120 : 60
            advance(&e, from: second, seconds: duration); second += duration
            XCTAssertNil(e.rest)
        }
        XCTAssertEqual(e.completedFocusCount, 4)
        XCTAssertEqual(e.statistics.values.reduce(0) { $0 + $1.pomodoros }, 4)
    }
    func testReminderOnlyPomodoroHasRestPhasesAndLongBreaks() {
        var e = make { $0.mode = .pomodoro; $0.focusMinutes = 1; $0.shortRestMinutes = 1; $0.longRestMinutes = 2; $0.reminderStyle = .soundOnly }
        var second = 0
        for count in 1...4 {
            advance(&e, from: second, seconds: 60); second += 60
            XCTAssertTrue(e.rest?.isReminderOnly == true)
            XCTAssertFalse(e.rest?.strict ?? true)
            XCTAssertEqual(e.rest?.duration, count == 4 ? 120 : 60)
            advance(&e, from: second, seconds: count == 4 ? 120 : 60)
            second += count == 4 ? 120 : 60
            XCTAssertNil(e.rest)
        }
        XCTAssertEqual(e.completedFocusCount, 4)
        XCTAssertEqual(e.statistics.values.reduce(0) { $0 + $1.pomodoros }, 4)
    }
    func testReminderOnlySkipDoesNotCountAndScreenUseStillRecorded() {
        var e = make { $0.mode = .pomodoro; $0.focusMinutes = 1; $0.reminderStyle = .soundOnly }
        advance(&e, from: 0, seconds: 60)
        advance(&e, from: 60, seconds: 20)
        XCTAssertEqual(e.statistics.values.reduce(0) { $0 + $1.usageSeconds }, 80)
        XCTAssertTrue(e.skipFlexibleBreak(at: base.addingTimeInterval(80)))
        XCTAssertEqual(e.completedFocusCount, 0)
        XCTAssertEqual(e.statistics.values.reduce(0) { $0 + $1.breaksCompleted }, 0)
    }
    func testReminderOnlyRoundTripAndLegacySession() throws {
        var e = make { $0.workMinutes = 1; $0.restMinutes = 1; $0.reminderStyle = .soundOnly }
        advance(&e, from: 0, seconds: 60)
        var restored = try JSONDecoder().decode(TimerEngine.self, from: JSONEncoder().encode(e))
        XCTAssertTrue(restored.rest?.isReminderOnly == true)
        XCTAssertEqual(restored.resume(at: base.addingTimeInterval(121)), [.breakFinished])
        XCTAssertEqual(restored.statistics.values.reduce(0) { $0 + $1.breaksCompleted }, 1)
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(e)) as! [String: Any]
        var session = json["rest"] as! [String: Any]
        session.removeValue(forKey: "reminderOnly"); json["rest"] = session
        let legacy = try JSONDecoder().decode(TimerEngine.self, from: JSONSerialization.data(withJSONObject: json))
        XCTAssertFalse(legacy.rest?.isReminderOnly ?? true)
    }
    func testIdleAtDeadlineWaitsAndWarnsOnReturn() {
        var e = make { $0.workMinutes = 1 }
        advance(&e, from: 0, seconds: 30)
        advance(&e, from: 30, seconds: 30, idle: true)
        XCTAssertNil(e.rest)
        let returned = advance(&e, from: 60, seconds: 1)
        XCTAssertTrue(returned.contains(.warning))
        XCTAssertEqual(e.workRemaining, 10)
        advance(&e, from: 61, seconds: 10)
        XCTAssertNotNil(e.rest)
    }
    func testEmergencyPracticeAndRealHoldShareReleaseRules() {
        var hold = EmergencyHold(shortcut: .defaultShortcut)
        XCTAssertTrue(hold.receive(keyCode: 53, modifiers: 1, event: .down, at: 0))
        XCTAssertEqual(hold.progress(at: 4, active: true, modifiers: 1), 0.8)
        _ = hold.receive(keyCode: 53, modifiers: 1, event: .up, at: 4)
        XCTAssertEqual(hold.progress(at: 6, active: true, modifiers: 1), 0)
        _ = hold.receive(keyCode: 53, modifiers: 1, event: .down, at: 10)
        _ = hold.receive(keyCode: 53, modifiers: 1, event: .down, at: 12)
        XCTAssertEqual(hold.progress(at: 15, active: true, modifiers: 1), 1)
        XCTAssertEqual(hold.progress(at: 16, active: false, modifiers: 1), 0)
        _ = hold.receive(keyCode: 53, modifiers: 1, event: .down, at: 20)
        XCTAssertEqual(hold.progress(at: 25, active: true, modifiers: 0), 0)
    }
    func testLegacyWaterSettingsAreIgnored() throws {
        var old = make { $0.workMinutes = 60 }
        advance(&old, from: 0, seconds: 100)
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(old)) as! [String: Any]
        var settings = json["settings"] as! [String: Any]
        settings["waterEnabled"] = true; settings["waterMinutes"] = 5
        json["settings"] = settings; json["waterElapsed"] = 299; json["waterCycle"] = 2
        var migrated = try JSONDecoder().decode(TimerEngine.self, from: JSONSerialization.data(withJSONObject: json))
        XCTAssertEqual(migrated.workElapsed, 100)
        XCTAssertEqual(migrated.statistics, old.statistics)
        let events = advance(&migrated, from: 100, seconds: 300)
        XCTAssertTrue(events.isEmpty)
        XCTAssertEqual(migrated.workElapsed, 400)
        let saved = String(data: try JSONEncoder().encode(migrated), encoding: .utf8)!
        XCTAssertFalse(saved.contains("water"))
    }
    func testDefaultThemeIsDopamineAndSavedChoiceWins() throws {
        XCTAssertEqual(Settings().theme, .dopamine)
        XCTAssertEqual(TimerEngine().settings.theme, .dopamine)
        XCTAssertEqual(AppTheme.allCases, [.dopamine, .twinDial])
        var existing = Settings()
        existing.background = .custom
        existing.themeChoice = "blackTech"
        XCTAssertEqual(existing.theme, .twinDial)
        existing.themeChoice = "surreal"
        XCTAssertEqual(existing.theme, .twinDial)
        let snapshot = try JSONEncoder().encode(TimerEngine(settings: existing))
        var restored = try JSONDecoder().decode(TimerEngine.self, from: snapshot)
        _ = restored.resume(at: base)
        XCTAssertEqual(restored.settings.theme, .twinDial)
        XCTAssertEqual(restored.settings.themeChoice, "twinDial")
        XCTAssertEqual(restored.settings.background, .custom)
    }
    func testThemeSwitchPreservesClockAndRoundTrips() throws {
        var e = make()
        advance(&e, from: 0, seconds: 100)
        _ = e.setPaused(true, at: base.addingTimeInterval(100))
        _ = e.setDND(minutes: 30, at: base.addingTimeInterval(100))
        let usage = e.statistics
        let until = e.dndUntil
        for theme in AppTheme.allCases {
            var settings = e.settings
            settings.theme = theme
            XCTAssertFalse(settings.changesCurrentCycle(from: e.settings))
            XCTAssertTrue(e.updateSettings(settings, at: base.addingTimeInterval(100)))
            let saved = try JSONDecoder().decode(TimerEngine.self, from: JSONEncoder().encode(e))
            XCTAssertEqual(saved.settings.theme, theme)
            XCTAssertEqual(saved.workElapsed, 100)
            XCTAssertEqual(saved.statistics, usage)
            XCTAssertEqual(saved.dndUntil, until)
            XCTAssertTrue(saved.paused)
        }
    }
    func testLegacyThemeMigrationPreservesCustomWallpaper() throws {
        for background in [BackgroundStyle.forest, .custom] {
            var e = make { $0.workMinutes = 47; $0.background = background }
            advance(&e, from: 0, seconds: 100)
            var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(e)) as! [String: Any]
            var settings = json["settings"] as! [String: Any]
            settings.removeValue(forKey: "themeChoice")
            json["settings"] = settings
            var restored = try JSONDecoder().decode(TimerEngine.self, from: JSONSerialization.data(withJSONObject: json))
            _ = restored.resume(at: base.addingTimeInterval(100))
            XCTAssertEqual(restored.settings.theme, .dopamine)
            XCTAssertEqual(restored.settings.background, background == .custom ? .custom : .theme)
            XCTAssertEqual(restored.settings.workMinutes, 47)
            XCTAssertEqual(restored.workElapsed, 100)
            XCTAssertEqual(restored.statistics, e.statistics)
        }
    }
    func testUnknownThemeFallsBackAndStrictBreakRejectsSwitch() {
        var settings = Settings()
        settings.themeChoice = "future-theme"
        XCTAssertEqual(settings.theme, .dopamine)
        var e = make { $0.workMinutes = 1 }
        advance(&e, from: 0, seconds: 60)
        settings = e.settings
        settings.theme = .twinDial
        XCTAssertFalse(e.updateSettings(settings))
        XCTAssertEqual(e.settings.theme, .dopamine)
        XCTAssertNotNil(e.rest)
    }
    func testCustomEmergencyShortcutPersistsWithoutRestart() throws {
        var e = make()
        advance(&e, from: 0, seconds: 100)
        var s = e.settings
        let shortcut = EmergencyShortcut(keyCode: 6, modifiers: EmergencyShortcut.control | EmergencyShortcut.option, keyName: "Z")
        s.emergencyShortcut = shortcut
        XCTAssertFalse(s.changesCurrentCycle(from: e.settings))
        XCTAssertTrue(e.updateSettings(s))
        let loaded = try JSONDecoder().decode(TimerEngine.self, from: JSONEncoder().encode(e))
        XCTAssertEqual(loaded.settings.emergencyShortcut, shortcut)
        XCTAssertEqual(loaded.workElapsed, 100)
        XCTAssertEqual(loaded.statistics, e.statistics)
        XCTAssertEqual(shortcut.display, "⌃⌥Z")
        XCTAssertTrue(shortcut.matches(keyCode: 6, modifiers: 3))
        XCTAssertFalse(shortcut.matches(keyCode: 6, modifiers: 1))
        XCTAssertFalse(shortcut.matches(keyCode: 6, modifiers: 7))
        XCTAssertFalse(shortcut.matches(keyCode: 53, modifiers: 3))
    }
    func testLegacyShortcutDefaultsAndInvalidShortcutRecovery() throws {
        let e = make { $0.workMinutes = 47 }
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(e)) as! [String: Any]
        var s = json["settings"] as! [String: Any]
        s.removeValue(forKey: "shortcutChoice")
        json["settings"] = s
        let old = try JSONDecoder().decode(TimerEngine.self, from: JSONSerialization.data(withJSONObject: json))
        XCTAssertEqual(old.settings.emergencyShortcut, .defaultShortcut)
        XCTAssertEqual(old.settings.workMinutes, 47)
        var invalid = old.settings
        invalid.emergencyShortcut = EmergencyShortcut(keyCode: 999, modifiers: 0, keyName: "")
        invalid.validate()
        XCTAssertEqual(invalid.emergencyShortcut, .defaultShortcut)
    }
    func testReservedEmergencyShortcutsAreRejected() {
        XCTAssertNil(EmergencyShortcut.defaultShortcut.validationMessage)
        for (key, mask) in [(12, 8), (13, 8), (49, 8), (53, 10), (21, 12), (0, 4), (48, 1)] {
            let candidate = EmergencyShortcut(keyCode: UInt16(key), modifiers: mask, keyName: "Key")
            XCTAssertNotNil(candidate.validationMessage)
        }
        var e = make { $0.workMinutes = 1 }
        advance(&e, from: 0, seconds: 60)
        var s = e.settings
        s.emergencyShortcut = EmergencyShortcut(keyCode: 6, modifiers: 3, keyName: "Z")
        XCTAssertFalse(e.updateSettings(s))
        XCTAssertEqual(e.settings.emergencyShortcut, .defaultShortcut)
    }
    func testPauseDoesNotAccumulateUsage() {
        var e = make()
        advance(&e, from: 0, seconds: 30)
        _ = e.setPaused(true, at: base.addingTimeInterval(30))
        advance(&e, from: 30, seconds: 300)
        XCTAssertEqual(e.workElapsed, 30)
        _ = e.setPaused(false, at: base.addingTimeInterval(330))
        advance(&e, from: 330, seconds: 10)
        XCTAssertEqual(e.workElapsed, 40)
    }
    func testPersistencePreservesActiveStrictBreak() throws {
        var e = make { $0.workMinutes = 1 }
        advance(&e, from: 0, seconds: 60)
        let data = try JSONEncoder().encode(e)
        var restored = try JSONDecoder().decode(TimerEngine.self, from: data)
        _ = restored.resume(at: base.addingTimeInterval(100))
        XCTAssertEqual(restored.rest?.strict, true)
        XCTAssertEqual(restored.remaining(at: base.addingTimeInterval(100)), 140)
        XCTAssertEqual(restored.resume(at: base.addingTimeInterval(250)), [.breakFinished])
    }
    func testFocusWaitsForStartAndRestoresInterval() {
        var e = make()
        advance(&e, from: 0, seconds: 30)
        var s = e.settings; s.mode = .pomodoro
        XCTAssertTrue(e.updateSettings(s, at: base.addingTimeInterval(30)))
        XCTAssertTrue(e.preparingFocus)
        s.focusMinutes = 50; s.shortRestMinutes = 8
        XCTAssertTrue(e.updateSettings(s, at: base.addingTimeInterval(35)))
        XCTAssertTrue(advance(&e, from: 35, seconds: 400).isEmpty)
        XCTAssertEqual(e.workElapsed, 0)
        XCTAssertEqual(e.workRemaining, 3000)
        XCTAssertEqual(e.statistics.values.reduce(0) { $0 + $1.usageSeconds }, 30)
        XCTAssertTrue(e.setPaused(false, at: base.addingTimeInterval(435)))
        advance(&e, from: 435, seconds: 75)
        s.mode = .interval
        XCTAssertTrue(e.updateSettings(s, at: base.addingTimeInterval(510)))
        XCTAssertFalse(e.paused)
        XCTAssertEqual(e.workRemaining, 1770)
        advance(&e, from: 510, seconds: 10)
        XCTAssertEqual(e.workElapsed, 40)
        s.mode = .pomodoro
        XCTAssertTrue(e.updateSettings(s, at: base.addingTimeInterval(520)))
        XCTAssertTrue(e.paused)
        XCTAssertFalse(e.preparingFocus)
        advance(&e, from: 520, seconds: 60)
        XCTAssertEqual(e.workRemaining, 2925)
        XCTAssertEqual(e.statistics.values.reduce(0) { $0 + $1.usageSeconds }, 115)
    }
    func testPausedModesAndWarningSurviveRelaunch() throws {
        var e = make { $0.workMinutes = 2 }
        XCTAssertEqual(advance(&e, from: 0, seconds: 75), [.warning])
        _ = e.setPaused(true, at: base.addingTimeInterval(75))
        var s = e.settings; s.mode = .pomodoro
        _ = e.updateSettings(s, at: base.addingTimeInterval(75))
        _ = e.setPaused(false, at: base.addingTimeInterval(75))
        advance(&e, from: 75, seconds: 25)
        _ = e.setPaused(true, at: base.addingTimeInterval(100))
        let data = try JSONEncoder().encode(e)
        var restored = try JSONDecoder().decode(TimerEngine.self, from: data)
        _ = restored.resume(at: base.addingTimeInterval(3600))
        XCTAssertEqual(restored.workElapsed, 25)
        s.mode = .interval
        _ = restored.updateSettings(s, at: base.addingTimeInterval(3600))
        XCTAssertTrue(restored.paused)
        advance(&restored, from: 3600, seconds: 10)
        XCTAssertEqual(restored.workRemaining, 45)
        _ = restored.setPaused(false, at: base.addingTimeInterval(3610))
        XCTAssertEqual(advance(&restored, from: 3610, seconds: 45), [.breakStarted])
        s.mode = .pomodoro
        XCTAssertFalse(restored.updateSettings(s))
        XCTAssertEqual(restored.settings.mode, .interval)
    }
    func testPomodoroRoundSurvivesModeChange() {
        var e = make { $0.mode = .pomodoro; $0.focusMinutes = 1; $0.shortRestMinutes = 1; $0.longRestEvery = 2 }
        advance(&e, from: 0, seconds: 120)
        XCTAssertEqual(e.completedFocusCount, 1)
        var s = e.settings; s.mode = .interval
        _ = e.updateSettings(s, at: base.addingTimeInterval(120))
        advance(&e, from: 120, seconds: 30)
        s.mode = .pomodoro
        _ = e.updateSettings(s, at: base.addingTimeInterval(150))
        XCTAssertTrue(e.preparingFocus)
        XCTAssertEqual(e.currentRestSeconds, 900)
        _ = e.setPaused(false, at: base.addingTimeInterval(150))
        advance(&e, from: 150, seconds: 60)
        XCTAssertEqual(e.rest?.longRest, true)
    }
    func testOldSnapshotAndIdleIsolation() throws {
        var e = make()
        advance(&e, from: 0, seconds: 20)
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(e)) as! [String: Any]
        json.removeValue(forKey: "suspended")
        var restored = try JSONDecoder().decode(TimerEngine.self, from: JSONSerialization.data(withJSONObject: json))
        var s = restored.settings; s.mode = .pomodoro
        _ = restored.updateSettings(s, at: base.addingTimeInterval(20))
        _ = restored.setPaused(false, at: base.addingTimeInterval(20))
        _ = restored.tick(at: base.addingTimeInterval(21), idleSeconds: 121)
        s.mode = .interval
        _ = restored.updateSettings(s, at: base.addingTimeInterval(21))
        XCTAssertFalse(restored.isAway)
        XCTAssertEqual(restored.workElapsed, 20)
        XCTAssertEqual(restored.statistics.values.reduce(0) { $0 + $1.usageSeconds }, 20)
    }
    func testWorkDurationChangeRestartsFullCycleAndKeepsStats() {
        var e = make()
        advance(&e, from: 0, seconds: 100)
        var s = e.settings; s.workMinutes = 1
        XCTAssertTrue(e.updateSettings(s, at: base.addingTimeInterval(100)))
        XCTAssertEqual(e.workRemaining, 60)
        XCTAssertEqual(e.statistics.values.reduce(0) { $0 + $1.usageSeconds }, 100)
        advance(&e, from: 100, seconds: 59)
        XCTAssertNil(e.rest)
        advance(&e, from: 159, seconds: 1)
        XCTAssertNotNil(e.rest)
    }
    func testRestDurationChangeRestartsCycle() {
        var e = make()
        advance(&e, from: 0, seconds: 100)
        var s = e.settings; s.restMinutes = 5
        XCTAssertTrue(e.updateSettings(s))
        XCTAssertEqual(e.workElapsed, 0)
        XCTAssertEqual(e.workRemaining, 1800)
        XCTAssertEqual(e.currentRestSeconds, 300)
    }
    func testPausedEditStaysPaused() {
        var e = make()
        advance(&e, from: 0, seconds: 20)
        _ = e.setPaused(true, at: base.addingTimeInterval(20))
        var s = e.settings; s.workMinutes = 60
        _ = e.updateSettings(s)
        advance(&e, from: 20, seconds: 20)
        XCTAssertTrue(e.paused)
        XCTAssertEqual(e.workRemaining, 3600)
    }
    func testUnrelatedSettingsDoNotResetWorkCycle() {
        var e = make()
        advance(&e, from: 0, seconds: 100)
        var s = e.settings
        s.soundEnabled = false; s.background = .dusk
        s.focusMinutes = 50; s.warningSeconds = 30
        _ = e.updateSettings(s)
        XCTAssertEqual(e.workElapsed, 100)
    }
    func testSameValueDoesNotResetAndManualRestartKeepsStatistics() {
        var e = make()
        advance(&e, from: 0, seconds: 100)
        _ = e.updateSettings(e.settings)
        XCTAssertEqual(e.workElapsed, 100)
        XCTAssertTrue(e.restartCycle(at: base.addingTimeInterval(100)))
        XCTAssertEqual(e.workElapsed, 0)
        XCTAssertEqual(e.statistics.values.reduce(0) { $0 + $1.usageSeconds }, 100)
    }
    func testPomodoroTimingEditAndStrictRestartGuard() {
        var e = make { $0.mode = .pomodoro; $0.focusMinutes = 1 }
        advance(&e, from: 0, seconds: 20)
        var s = e.settings; s.longRestMinutes = 20
        _ = e.updateSettings(s)
        XCTAssertEqual(e.workElapsed, 0)
        advance(&e, from: 20, seconds: 60)
        XCTAssertNotNil(e.rest)
        XCTAssertFalse(e.restartCycle(at: base.addingTimeInterval(80)))
    }
    func testBackwardsClockDoesNotCreateNegativeUsage() {
        var e = make()
        advance(&e, from: 0, seconds: 10)
        _ = e.tick(at: base.addingTimeInterval(-50), idleSeconds: 0)
        XCTAssertEqual(e.workElapsed, 10)
    }
    func testSettingsAreClamped() {
        var s = Settings(); s.workMinutes = -.infinity; s.restMinutes = 0; s.longRestEvery = 0
        s.validate()
        XCTAssertEqual(s.workMinutes, 30); XCTAssertEqual(s.restMinutes, 1)
        XCTAssertEqual(s.longRestEvery, 2)
    }
    func testDailyUsageIsSplitAtMidnight() {
        var s = Settings(); s.hasStarted = true
        var e = TimerEngine(settings: s)
        let midnight = Calendar.current.startOfDay(for: base)
        _ = e.tick(at: midnight.addingTimeInterval(-2), idleSeconds: 0)
        _ = e.tick(at: midnight.addingTimeInterval(2), idleSeconds: 0)
        XCTAssertEqual(e.statistics.count, 2)
        XCTAssertTrue(e.statistics.values.allSatisfy { $0.usageSeconds == 2 })
    }
}

#if STANDALONE_TEST
@main struct CoreTestRunner {
    static func main() throws {
        let suite = TimerEngineTests()
        let tests: [(String, () throws -> Void)] = [
            ("onboarding", suite.testAutomaticMonitoringStartsOnlyAfterOnboarding),
            ("warning and strict rest", suite.testActiveWorkTriggersWarningThenStrictRest),
            ("idle retraction", suite.testIdleTimeIsRetractedFromCycleAndDailyStats),
            ("natural rest", suite.testLongAbsenceCompletesOneNaturalRestOnly),
            ("continuous tracking", suite.testContinuousModeCountsReadingWithoutInput),
            ("tracking switch preserves progress", suite.testTrackingSwitchPreservesProgressPauseAndReminderStyle),
            ("sleep", suite.testSleepNeverCountsAsUsageInEitherMode),
            ("timer gaps", suite.testLargeTimerGapDoesNotInventActivity),
            ("DND grace", suite.testDNDDefersBreakAndProvidesFreshWarning),
            ("strict mutations", suite.testStrictSessionRejectsSettingsPauseAndDNDChanges),
            ("emergency exit", suite.testEmergencyExitIsNotACompletedBreakOrPomodoro),
            ("long pomodoro rest", suite.testPomodoroLongRestAfterFourthFocus),
            ("reminder phases", suite.testReminderOnlyPomodoroHasRestPhasesAndLongBreaks),
            ("reminder skip and usage", suite.testReminderOnlySkipDoesNotCountAndScreenUseStillRecorded),
            ("reminder persistence", { try! suite.testReminderOnlyRoundTripAndLegacySession() }),
            ("idle deadline deferral", suite.testIdleAtDeadlineWaitsAndWarnsOnReturn),
            ("shared emergency hold", suite.testEmergencyPracticeAndRealHoldShareReleaseRules),
            ("legacy water migration", suite.testLegacyWaterSettingsAreIgnored),
            ("default and saved theme", suite.testDefaultThemeIsDopamineAndSavedChoiceWins),
            ("theme persistence and clock preservation", suite.testThemeSwitchPreservesClockAndRoundTrips),
            ("legacy theme and custom wallpaper migration", suite.testLegacyThemeMigrationPreservesCustomWallpaper),
            ("unknown theme and strict break guard", suite.testUnknownThemeFallsBackAndStrictBreakRejectsSwitch),
            ("custom shortcut persistence and exact matching", suite.testCustomEmergencyShortcutPersistsWithoutRestart),
            ("legacy shortcut and invalid recovery", suite.testLegacyShortcutDefaultsAndInvalidShortcutRecovery),
            ("reserved shortcuts and strict protection", suite.testReservedEmergencyShortcutsAreRejected),
            ("pause", suite.testPauseDoesNotAccumulateUsage),
            ("persistence", suite.testPersistencePreservesActiveStrictBreak),
            ("focus waits for start and restores interval", suite.testFocusWaitsForStartAndRestoresInterval),
            ("paused modes and warning across relaunch", suite.testPausedModesAndWarningSurviveRelaunch),
            ("preserve pomodoro rounds", suite.testPomodoroRoundSurvivesModeChange),
            ("legacy snapshots and idle isolation", suite.testOldSnapshotAndIdleIsolation),
            ("work duration restart", suite.testWorkDurationChangeRestartsFullCycleAndKeepsStats),
            ("rest duration restart", suite.testRestDurationChangeRestartsCycle),
            ("paused edit", suite.testPausedEditStaysPaused),
            ("unrelated settings", suite.testUnrelatedSettingsDoNotResetWorkCycle),
            ("explicit restart", suite.testSameValueDoesNotResetAndManualRestartKeepsStatistics),
            ("pomodoro edit and strict guard", suite.testPomodoroTimingEditAndStrictRestartGuard),
            ("clock rollback", suite.testBackwardsClockDoesNotCreateNegativeUsage),
            ("settings validation", suite.testSettingsAreClamped),
            ("midnight accounting", suite.testDailyUsageIsSplitAtMidnight)
        ]
        for (name, test) in tests {
            let before = failureCount
            try test()
            print("\(failureCount == before ? "PASS" : "FAIL") \(name)")
        }
        print("\(tests.count) tests; \(failureCount) failures")
        if failureCount > 0 { exit(1) }
    }
}
#endif
