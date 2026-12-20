import Foundation
import SwiftUI

enum GoalType: String, Codable, CaseIterable, Identifiable {
    case binary = "BINARY"
    case quantitative = "QUANTITATIVE"
    case timed = "TIMED"
    case quitAbstain = "QUIT_ABSTAIN"
    case quitCap = "QUIT_CAP"

    var id: String { rawValue }

    var shortLabel: String {
        switch self {
        case .binary: return "Yes / No"
        case .quantitative: return "Count"
        case .timed: return "Timer"
        case .quitAbstain: return "Quit"
        case .quitCap: return "Daily cap"
        }
    }
}

enum TimeBucket: String, Codable, CaseIterable, Identifiable {
    case morning = "MORNING"
    case afternoon = "AFTERNOON"
    case evening = "EVENING"
    case anytime = "ANYTIME"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .morning: return "Morning"
        case .afternoon: return "Afternoon"
        case .evening: return "Evening"
        case .anytime: return "Anytime"
        }
    }
}

enum ScheduleKind: String, Codable, CaseIterable, Identifiable {
    case daily = "DAILY"
    case weekdays = "WEEKDAYS"
    case specificDays = "SPECIFIC_DAYS"
    case threePerWeek = "THREE_PER_WEEK"
    case xPerWeek = "X_PER_WEEK"
    case everyOtherDay = "EVERY_OTHER_DAY"
    case everyNDays = "EVERY_N_DAYS"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .daily: return "Every day"
        case .weekdays: return "Mon–Fri"
        case .specificDays: return "Specific days"
        case .threePerWeek: return "3x / week"
        case .xPerWeek: return "Weekly goal"
        case .everyOtherDay: return "Every 2 days"
        case .everyNDays: return "Interval"
        }
    }
}

enum CheckInStatus: String, Codable {
    case completed = "COMPLETED"
    case partial = "PARTIAL"
    case skipped = "SKIPPED"
    case frozen = "FROZEN"
    case missed = "MISSED"
}

enum ProofMethod: String, Codable, CaseIterable, Identifiable {
    case photoReceipt = "PHOTO_RECEIPT"
    case aiPhoto = "AI_PHOTO"
    case friendApproval = "FRIEND_APPROVAL"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .photoReceipt: return "Photo + Receipt"
        case .aiPhoto: return "AI Photo Judge"
        case .friendApproval: return "Friend Vouch"
        }
    }

    var shortLabel: String {
        switch self {
        case .photoReceipt: return "Receipt"
        case .aiPhoto: return "AI Photo"
        case .friendApproval: return "Friend Vouch"
        }
    }

    var shortHint: String {
        switch self {
        case .photoReceipt: return "Live camera photo + written proof note (works offline)"
        case .aiPhoto: return "Live camera photo inspected by AI before unlocking"
        case .friendApproval: return "Friend on Android or iPhone must approve your live photo"
        }
    }

    var strictRank: Int {
        switch self {
        case .photoReceipt: return 1
        case .aiPhoto: return 2
        case .friendApproval: return 3
        }
    }
}

enum ProofStatus: String, Codable {
    case none = "NONE"
    case aiVerified = "AI_VERIFIED"
    case friendVerified = "FRIEND_VERIFIED"
    case partnerPinVerified = "PARTNER_PIN_VERIFIED"
    case photoReceipt = "PHOTO_RECEIPT"
    case timerVerified = "TIMER_VERIFIED"

    var label: String {
        switch self {
        case .none: return ""
        case .aiVerified: return "AI photo verified"
        case .friendVerified: return "Friend vouched"
        case .partnerPinVerified: return "Partner PIN verified"
        case .photoReceipt: return "Photo receipt logged"
        case .timerVerified: return "Full timer verified"
        }
    }
}

struct UserProfile: Codable, Equatable {
    var displayName: String = ""
    var username: String = ""
}

struct CloudAccount: Codable, Equatable {
    var userId: String = ""
    var token: String = ""
    var registeredUsername: String = ""
    var lastSyncedAtMs: Int64 = 0
    var lastGlobalRank: Int? = nil
    var lastTotalPlayers: Int = 0
}

struct Habit: Codable, Identifiable, Equatable {
    var id: String
    var name: String
    var type: GoalType = .binary
    var target: Int = 1
    var unit: String = "done"
    var bucket: TimeBucket = .morning
    var schedule: ScheduleKind = .daily
    var customDays: [Int] = [1, 3, 5] // 1=Mon..7=Sun
    var weeklyTarget: Int = 3
    var intervalDays: Int = 2
    var createdDateIso: String = ""
    var reminderHour: Int? = nil
    var reminderMinute: Int? = nil
    var isHidden: Bool = false
    var lastSlipEpochMs: Int64? = nil
    var cloudSharedHabitId: Int? = nil

    init(
        id: String,
        name: String,
        type: GoalType = .binary,
        target: Int = 1,
        unit: String = "done",
        bucket: TimeBucket = .morning,
        schedule: ScheduleKind = .daily,
        customDays: [Int] = [1, 3, 5],
        weeklyTarget: Int = 3,
        intervalDays: Int = 2,
        createdDateIso: String = "",
        reminderHour: Int? = nil,
        reminderMinute: Int? = nil,
        isHidden: Bool = false,
        lastSlipEpochMs: Int64? = nil,
        cloudSharedHabitId: Int? = nil
    ) {
        self.id = id
        self.name = name
        self.type = type
        self.target = target
        self.unit = unit
        self.bucket = bucket
        self.schedule = schedule
        self.customDays = customDays
        self.weeklyTarget = weeklyTarget
        self.intervalDays = intervalDays
        self.createdDateIso = createdDateIso
        self.reminderHour = reminderHour
        self.reminderMinute = reminderMinute
        self.isHidden = isHidden
        self.lastSlipEpochMs = lastSlipEpochMs
        self.cloudSharedHabitId = cloudSharedHabitId
    }

    enum CodingKeys: String, CodingKey {
        case id, name, type, target, unit, bucket, schedule
        case customDays, weeklyTarget, intervalDays, createdDateIso
        case reminderHour, reminderMinute, isHidden, lastSlipEpochMs
        case cloudSharedHabitId
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        type = try c.decodeIfPresent(GoalType.self, forKey: .type) ?? .binary
        target = try c.decodeIfPresent(Int.self, forKey: .target) ?? 1
        unit = try c.decodeIfPresent(String.self, forKey: .unit) ?? "done"
        bucket = try c.decodeIfPresent(TimeBucket.self, forKey: .bucket) ?? .morning
        schedule = try c.decodeIfPresent(ScheduleKind.self, forKey: .schedule) ?? .daily
        customDays = try c.decodeIfPresent([Int].self, forKey: .customDays) ?? [1, 3, 5]
        weeklyTarget = try c.decodeIfPresent(Int.self, forKey: .weeklyTarget) ?? 3
        intervalDays = try c.decodeIfPresent(Int.self, forKey: .intervalDays) ?? 2
        createdDateIso = try c.decodeIfPresent(String.self, forKey: .createdDateIso) ?? ""
        reminderHour = try c.decodeIfPresent(Int.self, forKey: .reminderHour)
        reminderMinute = try c.decodeIfPresent(Int.self, forKey: .reminderMinute)
        isHidden = try c.decodeIfPresent(Bool.self, forKey: .isHidden) ?? false
        lastSlipEpochMs = try c.decodeIfPresent(Int64.self, forKey: .lastSlipEpochMs)
        cloudSharedHabitId = try c.decodeIfPresent(Int.self, forKey: .cloudSharedHabitId)
    }
}

struct CheckIn: Codable, Equatable {
    var habitId: String
    var dateIso: String
    var status: CheckInStatus
    var value: Int = 0
    var elapsedSeconds: Int = 0
    var frictionTag: String? = nil
    var note: String? = nil
    var mood: Int? = nil
    var proofStatus: ProofStatus = .none
    var proofPhotoFileName: String? = nil
    var proofVerdict: String? = nil
    var proofVerifiedBy: String? = nil
}

enum AppBlockMode: String, Codable, CaseIterable, Identifiable {
    case habitOnly = "HABIT_ONLY"
    case habitAndLimit = "HABIT_AND_LIMIT"
    case timeLimitOnly = "TIME_LIMIT_ONLY"
    case alwaysBan = "ALWAYS_BAN"

    var id: String { rawValue }

    var shortLabel: String {
        switch self {
        case .habitOnly: return "Habit gate"
        case .habitAndLimit: return "Habit + limit"
        case .timeLimitOnly: return "Time limit"
        case .alwaysBan: return "Ban 24/7"
        }
    }

    var usesHabit: Bool { self == .habitOnly || self == .habitAndLimit }
    var usesDailyLimit: Bool { self == .habitAndLimit || self == .timeLimitOnly }

    var strictRank: Int {
        switch self {
        case .habitOnly, .timeLimitOnly: return 1
        case .habitAndLimit: return 2
        case .alwaysBan: return 3
        }
    }
}

enum BlockReason: String, Codable {
    case habitIncomplete
    case dailyLimitReached
    case alwaysBanned
}

struct AppBlockRule: Codable, Identifiable, Equatable {
    var appKey: String       // e.g. "instagram", "tiktok", "youtube", "x", "reddit", "snapchat"
    var appName: String
    var urlScheme: String    // e.g. "instagram://", "tiktok://", "youtube://"
    var requiredHabitId: String
    var enabled: Bool = false
    var blockedAttemptsToday: Int = 0
    var tempPassUntilEpochMs: Int64 = 0
    var blockMode: AppBlockMode = .habitOnly
    var dailyLimitMinutes: Int = 30
    var usedTodayMs: Int64 = 0

    var id: String { appKey }

    var shortcutDeepLink: String {
        "cadence://block?app=\(appKey)"
    }

    init(
        appKey: String,
        appName: String,
        urlScheme: String,
        requiredHabitId: String,
        enabled: Bool = false,
        blockedAttemptsToday: Int = 0,
        tempPassUntilEpochMs: Int64 = 0,
        blockMode: AppBlockMode = .habitOnly,
        dailyLimitMinutes: Int = 30,
        usedTodayMs: Int64 = 0
    ) {
        self.appKey = appKey
        self.appName = appName
        self.urlScheme = urlScheme
        self.requiredHabitId = requiredHabitId
        self.enabled = enabled
        self.blockedAttemptsToday = blockedAttemptsToday
        self.tempPassUntilEpochMs = tempPassUntilEpochMs
        self.blockMode = blockMode
        self.dailyLimitMinutes = dailyLimitMinutes
        self.usedTodayMs = usedTodayMs
    }

    enum CodingKeys: String, CodingKey {
        case appKey, appName, urlScheme, requiredHabitId, enabled
        case blockedAttemptsToday, tempPassUntilEpochMs
        case blockMode, dailyLimitMinutes, usedTodayMs
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        appKey = try c.decode(String.self, forKey: .appKey)
        appName = try c.decode(String.self, forKey: .appName)
        urlScheme = try c.decode(String.self, forKey: .urlScheme)
        requiredHabitId = try c.decodeIfPresent(String.self, forKey: .requiredHabitId) ?? ""
        enabled = try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? false
        blockedAttemptsToday = try c.decodeIfPresent(Int.self, forKey: .blockedAttemptsToday) ?? 0
        tempPassUntilEpochMs = try c.decodeIfPresent(Int64.self, forKey: .tempPassUntilEpochMs) ?? 0
        blockMode = try c.decodeIfPresent(AppBlockMode.self, forKey: .blockMode) ?? .habitOnly
        dailyLimitMinutes = try c.decodeIfPresent(Int.self, forKey: .dailyLimitMinutes) ?? 30
        usedTodayMs = try c.decodeIfPresent(Int64.self, forKey: .usedTodayMs) ?? 0
    }
}

struct UninstallGuardConfig: Codable, Equatable {
    var strictModeEnabled: Bool = false
    var cooldownMinutes: Int = 60
    var unlockRequestedAtMs: Int64 = 0
    var partnerPin: String = "4829"
    var partnerName: String = ""
    var dailyBreakPassLimit: Int = 3
    var breakPassMinutes: Int = 5
    var breakPassesUsedToday: Int = 0
    var unlockProofMethod: ProofMethod = .aiPhoto
    var notifyFriendsOnBreakPass: Bool = true
    var lockOverrideUntilEpochMs: Int64 = 0
    var commitmentPhrase: String = "I am choosing to stop my habit commitment"
}

struct OnboardingProfile: Codable, Equatable {
    var completed: Bool = false
    var age: Int = 22
    var guessedHoursPerDay: Double = 3.0
    var actualHoursPerDay: Double = 4.5
}

struct ActiveTimerSession: Codable, Equatable {
    var habitId: String
    var dateIso: String
    var startedAtMs: Int64
    var baseElapsedSeconds: Int
}

struct PendingProofTracker: Codable, Equatable, Identifiable {
    var requestId: Int
    var habitId: String
    var reviewerUserId: String
    var reviewerUsername: String
    var photoFileName: String = ""
    var submittedAtMs: Int64 = 0

    var id: Int { requestId }
}

struct StarterPack: Identifiable {
    let id: String
    let title: String
    let subtitle: String
    let habits: [Habit]
}

struct CadenceState: Codable, Equatable {
    var schemaVersion: Int = 2
    var profile: UserProfile = UserProfile()
    var cloud: CloudAccount = CloudAccount()
    var onboarding: OnboardingProfile = OnboardingProfile()
    var habits: [Habit] = []
    var checkIns: [String: CheckIn] = [:]
    var appBlocks: [AppBlockRule] = []
    var guardConfig: UninstallGuardConfig = UninstallGuardConfig()
    var activeTimer: ActiveTimerSession? = nil
    var freezeShields: Int = 2
    var autoUseFreezeShield: Bool = true
    var vacationMode: Bool = false
    var xp: Int = 0
    var weeklyXp: Int = 0
    var weeklyXpWeekIso: String = ""
    var dailySweepClaimedDateIso: String = ""
    var lastCelebratedRankIndex: Int = 0
    var xpMilestonesClaimed: Int = 0
    var pendingProofTrackers: [PendingProofTracker] = []
    var lastActiveDateIso: String = ""
    var activityFeed: [String] = []
}

let MAX_HABIT_NAME_LENGTH = 40

// MARK: - Rank System (matches Android RankSystem.kt 1:1)

struct RankTier: Identifiable, Equatable {
    let index: Int
    let name: String
    let minXp: Int
    let colorHex: UInt

    var id: Int { index }

    var color: Color {
        Color(hex: colorHex)
    }
}

enum RankSystem {
    static let tiers: [RankTier] = [
        RankTier(index: 0, name: "Seed", minXp: 0, colorHex: 0x7A8B82),
        RankTier(index: 1, name: "Bronze", minXp: 150, colorHex: 0xC98A55),
        RankTier(index: 2, name: "Silver", minXp: 450, colorHex: 0x9BB0C1),
        RankTier(index: 3, name: "Gold", minXp: 900, colorHex: 0xEAB308),
        RankTier(index: 4, name: "Platinum", minXp: 1600, colorHex: 0x38BDF8),
        RankTier(index: 5, name: "Diamond", minXp: 2600, colorHex: 0x818CF8),
        RankTier(index: 6, name: "Master", minXp: 4200, colorHex: 0xF472B6),
        RankTier(index: 7, name: "Mythic", minXp: 6500, colorHex: 0x10B981),
    ]

    static func tierForXp(_ xp: Int) -> RankTier {
        tiers.last(where: { xp >= $0.minXp }) ?? tiers[0]
    }

    static func nextTier(_ tier: RankTier) -> RankTier? {
        tiers.first(where: { $0.index == tier.index + 1 })
    }

    static func xpForHabitCompletion(_ type: GoalType, streak: Int) -> Int {
        let base: Int
        switch type {
        case .timed: base = 30
        case .quantitative: base = 25
        case .binary: base = 20
        case .quitAbstain, .quitCap: base = 20
        }
        let streakBonus = min(streak, 10) * 2
        return base + streakBonus
    }
}

// MARK: - Date & Analytics Helpers

enum CadenceDate {
    private static let isoFormatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .iso8601)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone.current
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    static func iso(_ date: Date = Date()) -> String {
        isoFormatter.string(from: date)
    }

    static func parse(_ iso: String) -> Date? {
        isoFormatter.date(from: iso)
    }

    static func addingDays(_ days: Int, to date: Date = Date()) -> Date {
        Calendar(identifier: .iso8601).date(byAdding: .day, value: days, to: date) ?? date
    }

    static func isoWeekday(_ date: Date) -> Int {
        // Calendar weekday: 1=Sun..7=Sat -> ISO 1=Mon..7=Sun
        let w = Calendar(identifier: .iso8601).component(.weekday, from: date)
        return w == 1 ? 7 : w - 1
    }

    static func mondayIso(of date: Date = Date()) -> String {
        let w = isoWeekday(date)
        return iso(addingDays(-(w - 1), to: date))
    }

    static func shortDayLabel(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "EEE, MMM d"
        return f.string(from: date)
    }

    static func narrowWeekday(_ date: Date) -> String {
        let symbols = ["M", "T", "W", "T", "F", "S", "S"]
        let idx = max(0, min(6, isoWeekday(date) - 1))
        return symbols[idx]
    }
}

enum CadenceAnalytics {
    static func keyFor(habitId: String, dateIso: String) -> String {
        "\(habitId)::\(dateIso)"
    }

    static func isCompleted(habitId: String, dateIso: String, state: CadenceState) -> Bool {
        state.checkIns[keyFor(habitId: habitId, dateIso: dateIso)]?.status == .completed
    }

    static func isScheduledOn(habit: Habit, date: Date) -> Bool {
        let w = CadenceDate.isoWeekday(date)
        switch habit.schedule {
        case .daily, .threePerWeek, .xPerWeek:
            return true
        case .weekdays:
            return w >= 1 && w <= 5
        case .specificDays:
            return habit.customDays.contains(w)
        case .everyOtherDay:
            let start = CadenceDate.parse(habit.createdDateIso) ?? date
            let days = Calendar(identifier: .iso8601).dateComponents([.day], from: start, to: date).day ?? 0
            return abs(days) % 2 == 0
        case .everyNDays:
            let start = CadenceDate.parse(habit.createdDateIso) ?? date
            let days = Calendar(identifier: .iso8601).dateComponents([.day], from: start, to: date).day ?? 0
            return abs(days) % max(2, habit.intervalDays) == 0
        }
    }

    static func computeHabitStreak(_ habit: Habit, state: CadenceState, asOf: Date = Date()) -> Int {
        var streak = 0
        for offset in 0..<365 {
            let d = CadenceDate.addingDays(-offset, to: asOf)
            let iso = CadenceDate.iso(d)
            if let entry = state.checkIns[keyFor(habitId: habit.id, dateIso: iso)] {
                if entry.status == .completed || entry.status == .frozen || entry.status == .skipped {
                    if entry.status == .completed { streak += 1 }
                    continue
                } else if offset == 0 {
                    continue
                } else {
                    break
                }
            } else if offset == 0 {
                continue
            } else {
                break
            }
        }
        return streak
    }

    static func compute30DayConsistency(state: CadenceState, asOf: Date = Date()) -> Int {
        guard !state.habits.isEmpty, !state.checkIns.isEmpty else { return 0 }
        var scheduledSlots = 0
        var completedSlots = 0
        for offset in 0..<30 {
            let d = CadenceDate.addingDays(-offset, to: asOf)
            let iso = CadenceDate.iso(d)
            for h in state.habits {
                if let created = CadenceDate.parse(h.createdDateIso), d < created { continue }
                if !isScheduledOn(habit: h, date: d) { continue }
                scheduledSlots += 1
                if isCompleted(habitId: h.id, dateIso: iso, state: state) {
                    completedSlots += 1
                }
            }
        }
        guard scheduledSlots > 0 else { return 0 }
        return Int((Double(completedSlots) / Double(scheduledSlots) * 100.0).rounded())
    }

    static func lifeYearsOnPhone(age: Int, hoursPerDay: Double) -> Double {
        let remainingYears = max(5.0, 80.0 - Double(age))
        return remainingYears * (hoursPerDay / 24.0)
    }

    static func lifeYearsSaved(age: Int, hoursPerDay: Double) -> Double {
        lifeYearsOnPhone(age: age, hoursPerDay: hoursPerDay) * 0.42
    }
}

// MARK: - Brand Palette (matches Android CadenceTheme)

extension Color {
    init(hex: UInt, alpha: Double = 1.0) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: alpha
        )
    }

    static let cadenceBg = Color(hex: 0x0C110F)
    static let cadenceSurface = Color(hex: 0x151D1A)
    static let cadenceSurfaceVariant = Color(hex: 0x1E2925)
    static let cadencePrimary = Color(hex: 0x22C58B)
    static let cadenceTertiary = Color(hex: 0xF59E0B)
    static let cadenceOutline = Color(hex: 0x2A3832)
}
