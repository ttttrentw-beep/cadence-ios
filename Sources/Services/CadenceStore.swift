import Foundation
import SwiftUI
import UserNotifications

struct ActiveBlockOverlayTarget: Identifiable {
    let id = UUID()
    let appKey: String
    let appName: String
    let urlScheme: String
    let habitId: String
    let passExpired: Bool
    let startInProof: Bool
    let blockReason: BlockReason?
    var isPreview: Bool = false
}

@MainActor
final class CadenceStore: ObservableObject {
    @Published private(set) var state: CadenceState
    @Published var pendingRankUp: RankTier? = nil
    @Published var activeBlockOverlay: ActiveBlockOverlayTarget? = nil
    @Published var showLockOverrideGuard: Bool = false
    @Published var guardIsStrictUnlock: Bool = false

    private let stateURL: URL
    private let proofsDirURL: URL
    private var lastResistBonusMs: Int64 = 0
    private var idCounter: Int = 1
    private var cloudSyncTask: Task<Void, Never>? = nil

    static let starterCatalog: [Habit] = {
        let today = CadenceDate.iso()
        return [
            Habit(id: "h-meditate", name: "Meditate", type: .timed, target: 10, unit: "min", bucket: .morning, schedule: .daily, createdDateIso: today),
            Habit(id: "h-water", name: "Drink water", type: .quantitative, target: 8, unit: "glasses", bucket: .anytime, schedule: .daily, createdDateIso: today),
            Habit(id: "h-read", name: "Read 20 pages", type: .quantitative, target: 20, unit: "pages", bucket: .evening, schedule: .daily, createdDateIso: today),
            Habit(id: "h-workout", name: "Exercise", type: .timed, target: 20, unit: "min", bucket: .afternoon, schedule: .xPerWeek, weeklyTarget: 4, createdDateIso: today),
            Habit(id: "h-vitamins", name: "Take vitamins", type: .binary, target: 1, unit: "done", bucket: .morning, schedule: .daily, createdDateIso: today),
            Habit(id: "h-coffee", name: "Max 2 coffees", type: .quitCap, target: 2, unit: "coffees", bucket: .afternoon, schedule: .daily, createdDateIso: today),
            Habit(id: "h-noscroll", name: "No morning scrolling", type: .binary, target: 1, unit: "done", bucket: .morning, schedule: .daily, createdDateIso: today),
        ]
    }()

    static let starterPacks: [StarterPack] = [
        StarterPack(
            id: "pack-sleep",
            title: "Better Sleep",
            subtitle: "Wind down screens and protect morning energy",
            habits: [
                Habit(id: "pack-sleep-1", name: "No phone 30m before bed", type: .binary, target: 1, unit: "done", bucket: .evening, schedule: .daily),
                Habit(id: "pack-sleep-2", name: "Read 15 pages", type: .quantitative, target: 15, unit: "pages", bucket: .evening, schedule: .daily),
                Habit(id: "pack-sleep-3", name: "Max 2 coffees", type: .quitCap, target: 2, unit: "coffees", bucket: .afternoon, schedule: .daily),
            ]
        ),
        StarterPack(
            id: "pack-deepwork",
            title: "Deep Work",
            subtitle: "Guard focus before opening feeds",
            habits: [
                Habit(id: "pack-dw-1", name: "Deep focus block", type: .timed, target: 25, unit: "min", bucket: .morning, schedule: .weekdays),
                Habit(id: "pack-dw-2", name: "Plan top 3 tasks", type: .binary, target: 1, unit: "done", bucket: .morning, schedule: .weekdays),
                Habit(id: "pack-dw-3", name: "No doomscrolling", type: .quitAbstain, target: 0, unit: "slips", bucket: .anytime, schedule: .daily, lastSlipEpochMs: Int64(Date().timeIntervalSince1970 * 1000)),
            ]
        ),
        StarterPack(
            id: "pack-detox",
            title: "Phone Detox",
            subtitle: "Break the reflexive scroll loop",
            habits: [
                Habit(id: "pack-detox-1", name: "No phone first 30m", type: .binary, target: 1, unit: "done", bucket: .morning, schedule: .daily),
                Habit(id: "pack-detox-2", name: "Meditate", type: .timed, target: 10, unit: "min", bucket: .morning, schedule: .daily),
                Habit(id: "pack-detox-3", name: "Journal 3 lines", type: .binary, target: 1, unit: "done", bucket: .evening, schedule: .daily),
            ]
        ),
    ]

    init() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        self.stateURL = docs.appendingPathComponent("cadence_state_v1.json")
        self.proofsDirURL = docs.appendingPathComponent("proofs", isDirectory: true)
        try? FileManager.default.createDirectory(at: proofsDirURL, withIntermediateDirectories: true)

        if let data = try? Data(contentsOf: stateURL),
           let decoded = try? JSONDecoder().decode(CadenceState.self, from: data) {
            self.state = decoded
        } else {
            self.state = Self.createCleanInitialState()
        }
        ensureDailyRollover()
    }

    static func createCleanInitialState() -> CadenceState {
        CadenceState(
            schemaVersion: 2,
            profile: UserProfile(),
            cloud: CloudAccount(),
            onboarding: OnboardingProfile(completed: false),
            habits: [],
            checkIns: [:],
            appBlocks: [
                AppBlockRule(appKey: "instagram", appName: "Instagram", urlScheme: "instagram://", requiredHabitId: "", enabled: false),
                AppBlockRule(appKey: "tiktok", appName: "TikTok", urlScheme: "snssdk1233://", requiredHabitId: "", enabled: false),
                AppBlockRule(appKey: "youtube", appName: "YouTube", urlScheme: "youtube://", requiredHabitId: "", enabled: false),
                AppBlockRule(appKey: "x", appName: "X", urlScheme: "twitter://", requiredHabitId: "", enabled: false),
                AppBlockRule(appKey: "reddit", appName: "Reddit", urlScheme: "reddit://", requiredHabitId: "", enabled: false),
                AppBlockRule(appKey: "snapchat", appName: "Snapchat", urlScheme: "snapchat://", requiredHabitId: "", enabled: false),
            ],
            lastActiveDateIso: CadenceDate.iso()
        )
    }

    func nowMs() -> Int64 {
        Int64(Date().timeIntervalSince1970 * 1000)
    }

    func todayIso() -> String {
        CadenceDate.iso()
    }

    func keyFor(_ habitId: String, dateIso: String? = nil) -> String {
        CadenceAnalytics.keyFor(habitId: habitId, dateIso: dateIso ?? todayIso())
    }

    func isCompleted(_ habitId: String, dateIso: String? = nil) -> Bool {
        CadenceAnalytics.isCompleted(habitId: habitId, dateIso: dateIso ?? todayIso(), state: state)
    }

    func proofPhotoURL(fileName: String?) -> URL? {
        guard let fileName, !fileName.isEmpty else { return nil }
        return proofsDirURL.appendingPathComponent(fileName)
    }

    func saveProofPhotoData(_ jpegData: Data) -> String? {
        let name = "proof_\(nowMs()).jpg"
        let url = proofsDirURL.appendingPathComponent(name)
        do {
            try jpegData.write(to: url)
            return name
        } catch {
            return nil
        }
    }

    // MARK: - Persistence & Rollover

    private func mutate(_ transform: (inout CadenceState) -> Void) {
        let prev = state
        var next = prev
        transform(&next)
        maybeAwardDailySweep(&next)
        awardEarnedFreezeShields(&next)
        checkRankUp(&next)
        state = next
        if let data = try? JSONEncoder().encode(next) {
            try? data.write(to: stateURL, options: .atomic)
        }
        if !next.cloud.token.isEmpty && (next.xp != prev.xp || next.weeklyXp != prev.weeklyXp || next.checkIns.count != prev.checkIns.count) {
            scheduleCloudSync(immediate: false)
        }
    }

    func ensureDailyRollover() {
        let today = todayIso()
        guard state.lastActiveDateIso != today else { return }
        mutate { st in
            if st.lastActiveDateIso.isEmpty {
                st.lastActiveDateIso = today
                return
            }
            let monday = CadenceDate.mondayIso()
            if !st.weeklyXpWeekIso.isEmpty && st.weeklyXpWeekIso != monday {
                st.weeklyXp = 0
            }
            st.weeklyXpWeekIso = monday
            st.lastActiveDateIso = today
            st.guardConfig.breakPassesUsedToday = 0
            st.pendingProofTrackers = []
            st.appBlocks = st.appBlocks.map { r in
                var copy = r
                copy.blockedAttemptsToday = 0
                copy.tempPassUntilEpochMs = 0
                copy.usedTodayMs = 0
                return copy
            }
        }
    }

    private func addXp(_ st: inout CadenceState, delta: Int) {
        let monday = CadenceDate.mondayIso()
        let baseWeekly = (st.weeklyXpWeekIso == monday || st.weeklyXpWeekIso.isEmpty) ? st.weeklyXp : 0
        st.xp = max(0, st.xp + delta)
        st.weeklyXp = max(0, baseWeekly + delta)
        st.weeklyXpWeekIso = monday
    }

    private func maybeAwardDailySweep(_ st: inout CadenceState) {
        let today = todayIso()
        guard st.dailySweepClaimedDateIso != today else { return }
        let scheduled = st.habits.filter { !$0.isHidden && CadenceAnalytics.isScheduledOn(habit: $0, date: Date()) }
        guard !scheduled.isEmpty else { return }
        guard scheduled.allSatisfy({ CadenceAnalytics.isCompleted(habitId: $0.id, dateIso: today, state: st) }) else { return }
        addXp(&st, delta: 50)
        st.dailySweepClaimedDateIso = today
        st.activityFeed = Array((["Daily sweep complete (+50 XP)"] + st.activityFeed).prefix(15))
    }

    private func awardEarnedFreezeShields(_ st: inout CadenceState) {
        let earnedTotal = st.xp / 250
        if earnedTotal > st.xpMilestonesClaimed {
            let gain = earnedTotal - st.xpMilestonesClaimed
            st.freezeShields += gain
            st.xpMilestonesClaimed = earnedTotal
            st.activityFeed = Array((["Earned +\(gain) Freeze Shield for hitting \(earnedTotal * 250) XP"] + st.activityFeed).prefix(15))
        }
    }

    private func checkRankUp(_ st: inout CadenceState) {
        let tier = RankSystem.tierForXp(st.xp)
        if tier.index > st.lastCelebratedRankIndex {
            st.lastCelebratedRankIndex = tier.index
            st.activityFeed = Array((["Ranked up to \(tier.name)!"] + st.activityFeed).prefix(15))
            pendingRankUp = tier
        }
    }

    // MARK: - Cloud Account & Sync

    func saveCloudAccount(userId: String, token: String, username: String, displayName: String) {
        let cleanHandle = username.hasPrefix("@") ? username : "@\(username)"
        mutate { st in
            st.profile = UserProfile(displayName: String(displayName.trimmingCharacters(in: .whitespacesAndNewlines).prefix(28)), username: cleanHandle)
            st.cloud.userId = userId
            st.cloud.token = token
            st.cloud.registeredUsername = cleanHandle
            st.cloud.lastSyncedAtMs = nowMs()
        }
    }

    func updateCloudRankMeta(globalRank: Int, totalPlayers: Int) {
        mutate { st in
            st.cloud.lastSyncedAtMs = nowMs()
            st.cloud.lastGlobalRank = globalRank
            st.cloud.lastTotalPlayers = totalPlayers
        }
    }

    func scheduleCloudSync(immediate: Bool = false) {
        guard !state.cloud.token.isEmpty else { return }
        cloudSyncTask?.cancel()
        cloudSyncTask = Task {
            if !immediate {
                try? await Task.sleep(nanoseconds: 1_500_000_000)
            }
            guard !Task.isCancelled else { return }
            let st = self.state
            guard !st.cloud.token.isEmpty else { return }
            let today = self.todayIso()
            let topStreak = st.habits.map { CadenceAnalytics.computeHabitStreak($0, state: st) }.max() ?? 0
            let doneToday = st.habits.filter { CadenceAnalytics.isCompleted(habitId: $0.id, dateIso: today, state: st) }.count
            let consistency = CadenceAnalytics.compute30DayConsistency(state: st)
            if let res = try? await CadenceCloudApi.syncStats(
                token: st.cloud.token,
                totalXp: st.xp,
                weeklyXp: st.weeklyXp,
                topStreak: topStreak,
                doneToday: doneToday,
                consistencyScore: consistency
            ) {
                self.updateCloudRankMeta(globalRank: res.globalRank, totalPlayers: res.totalPlayers)
            }
        }
    }

    // MARK: - Active-Lock Tamper Protection & Deep-Link App Blocker

    func lockedAppNamesForHabit(_ habitId: String) -> [String] {
        state.appBlocks.filter { $0.enabled && $0.blockMode.usesHabit && $0.requiredHabitId == habitId }.map { $0.appName }
    }

    func hasActiveLockOverride() -> Bool {
        state.guardConfig.lockOverrideUntilEpochMs > nowMs()
    }

    func isHabitActivelyLocked(_ habitId: String) -> Bool {
        if hasActiveLockOverride() { return false }
        if isCompleted(habitId, dateIso: todayIso()) { return false }
        return !lockedAppNamesForHabit(habitId).isEmpty
    }

    func isAppRuleActivelyLocked(_ appKey: String) -> Bool {
        if hasActiveLockOverride() { return false }
        guard let rule = state.appBlocks.first(where: { $0.appKey == appKey }), rule.enabled else { return false }
        if rule.blockMode == .alwaysBan || rule.blockMode.usesDailyLimit { return true }
        if rule.blockMode.usesHabit {
            guard !rule.requiredHabitId.isEmpty,
                  state.habits.contains(where: { $0.id == rule.requiredHabitId }) else { return false }
            return !isCompleted(rule.requiredHabitId, dateIso: todayIso())
        }
        return false
    }

    func hasAnyActiveAppLock() -> Bool {
        if hasActiveLockOverride() { return false }
        return state.appBlocks.contains { r in isAppRuleActivelyLocked(r.appKey) }
    }

    func remainingDailyLimitMs(_ rule: AppBlockRule) -> Int64 {
        guard rule.blockMode.usesDailyLimit else { return Int64.max }
        let limitMs = Int64(max(1, min(360, rule.dailyLimitMinutes))) * 60_000
        return max(0, limitMs - rule.usedTodayMs)
    }

    func activeBlockReason(for rule: AppBlockRule, now: Int64? = nil) -> BlockReason? {
        guard rule.enabled else { return nil }
        let ts = now ?? nowMs()
        if rule.blockMode == .alwaysBan { return .alwaysBanned }
        if rule.blockMode.usesDailyLimit && remainingDailyLimitMs(rule) <= 0 {
            if rule.tempPassUntilEpochMs > ts { return nil }
            return .dailyLimitReached
        }
        if rule.blockMode.usesHabit {
            if !rule.requiredHabitId.isEmpty,
               state.habits.contains(where: { $0.id == rule.requiredHabitId }),
               !isCompleted(rule.requiredHabitId, dateIso: todayIso()) {
                if rule.tempPassUntilEpochMs > ts { return nil }
                return .habitIncomplete
            }
        }
        return nil
    }

    func startDailyBudgetSession(appKey: String, minutes: Int) -> Bool {
        guard let rule = state.appBlocks.first(where: { $0.appKey == appKey }),
              rule.blockMode.usesDailyLimit else { return false }
        let remMins = Int(remainingDailyLimitMs(rule) / 60_000)
        guard remMins > 0 else { return false }
        let grant = max(1, min(minutes, remMins))
        let addMs = Int64(grant) * 60_000
        let expiresAt = nowMs() + addMs
        mutate { st in
            st.appBlocks = st.appBlocks.map { r in
                var copy = r
                if copy.appKey == appKey {
                    copy.usedTodayMs += addMs
                    copy.tempPassUntilEpochMs = expiresAt
                }
                return copy
            }
        }
        let habitName = state.habits.first(where: { $0.id == rule.requiredHabitId })?.name ?? "your daily cap"
        schedulePassExpiryNotification(appName: rule.appName, habitName: habitName, minutes: grant)
        return true
    }

    @discardableResult
    func updateAppBlockPolicy(appKey: String, blockMode: AppBlockMode? = nil, dailyLimitMinutes: Int? = nil) -> Bool {
        guard let existing = state.appBlocks.first(where: { $0.appKey == appKey }) else { return false }
        let nextMode = blockMode ?? existing.blockMode
        let nextLimit = max(5, min(360, dailyLimitMinutes ?? existing.dailyLimitMinutes))
        if isAppRuleActivelyLocked(appKey) {
            let weakening = nextMode.strictRank < existing.blockMode.strictRank ||
                (existing.blockMode == .timeLimitOnly && nextMode == .habitOnly && isCompleted(existing.requiredHabitId))
            let raising = existing.blockMode.usesDailyLimit && nextMode.usesDailyLimit && nextLimit > existing.dailyLimitMinutes
            if weakening || raising { return false }
        }
        mutate { st in
            let fallback = st.habits.first?.id ?? ""
            st.appBlocks = st.appBlocks.map { r in
                var copy = r
                if copy.appKey == appKey {
                    copy.blockMode = nextMode
                    copy.dailyLimitMinutes = nextLimit
                    if copy.requiredHabitId.isEmpty { copy.requiredHabitId = fallback }
                }
                return copy
            }
        }
        return true
    }

    func requiresProofToComplete(_ habitId: String, dateIso: String? = nil) -> Bool {
        let targetDate = dateIso ?? todayIso()
        guard targetDate == todayIso() else { return false }
        if isCompleted(habitId, dateIso: targetDate) { return false }
        return !lockedAppNamesForHabit(habitId).isEmpty
    }

    func remainingBreakPassesToday() -> Int {
        max(0, state.guardConfig.dailyBreakPassLimit - state.guardConfig.breakPassesUsedToday)
    }

    func handleDeepLink(_ url: URL) {
        ensureDailyRollover()
        guard url.scheme?.lowercased() == "cadence" else { return }
        if url.host?.lowercased() == "block" {
            let comps = URLComponents(url: url, resolvingAgainstBaseURL: false)
            let rawApp = comps?.queryItems?.first(where: { $0.name == "app" })?.value?.lowercased() ?? "instagram"
            let rule = state.appBlocks.first(where: {
                $0.appKey.lowercased() == rawApp || $0.appName.lowercased() == rawApp
            })
            guard let rule, rule.enabled else { return }
            let now = nowMs()
            let reason = activeBlockReason(for: rule, now: now)
            let justExpired = reason == .habitIncomplete && rule.tempPassUntilEpochMs > 0 && rule.tempPassUntilEpochMs <= now
            if reason != nil {
                mutate { st in
                    st.appBlocks = st.appBlocks.map { r in
                        var copy = r
                        if copy.appKey == rule.appKey { copy.blockedAttemptsToday += 1 }
                        return copy
                    }
                }
            }
            activeBlockOverlay = ActiveBlockOverlayTarget(
                appKey: rule.appKey,
                appName: rule.appName,
                urlScheme: rule.urlScheme,
                habitId: rule.requiredHabitId,
                passExpired: justExpired,
                startInProof: false,
                blockReason: reason
            )
        }
    }

    func startBreakPass(appKey: String) -> Int64? {
        let remaining = remainingBreakPassesToday()
        guard remaining > 0 else { return nil }
        let mins = max(1, min(30, state.guardConfig.breakPassMinutes))
        let expiresAt = nowMs() + Int64(mins * 60_000)
        let rule = state.appBlocks.first(where: { $0.appKey == appKey })
        let appName = rule?.appName ?? "app"
        let habitName = state.habits.first(where: { $0.id == rule?.requiredHabitId })?.name ?? "habit"
        let leftAfter = remaining - 1

        mutate { st in
            st.guardConfig.breakPassesUsedToday += 1
            st.appBlocks = st.appBlocks.map { r in
                var copy = r
                if copy.appKey == appKey { copy.tempPassUntilEpochMs = expiresAt }
                return copy
            }
            st.activityFeed = Array((["Started \(mins)m pass for \(appName) (\(leftAfter)/\(st.guardConfig.dailyBreakPassLimit) left)"] + st.activityFeed).prefix(15))
        }

        // Schedule local notification when 5-min pass expires
        schedulePassExpiryNotification(appName: appName, habitName: habitName, minutes: mins)

        // Social accountability ping to cloud friends
        if state.guardConfig.notifyFriendsOnBreakPass && !state.cloud.token.isEmpty {
            let token = state.cloud.token
            let limit = state.guardConfig.dailyBreakPassLimit
            Task {
                _ = try? await CadenceCloudApi.sendAccountabilityPing(
                    token: token,
                    kind: "break_pass",
                    appName: appName,
                    habitName: habitName,
                    detail: "\(mins)m break pass (\(leftAfter)/\(limit) left)"
                )
            }
        }
        return expiresAt
    }

    private func schedulePassExpiryNotification(appName: String, habitName: String, minutes: Int) {
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else { return }
            let content = UNMutableNotificationContent()
            content.title = "Your \(minutes)-min \(appName) pass ended"
            content.body = "Time to finish \"\(habitName)\" to unlock \(appName) for the rest of today."
            content.sound = .default
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: TimeInterval(minutes * 60), repeats: false)
            let req = UNNotificationRequest(identifier: "cadence.pass.\(appName)", content: content, trigger: trigger)
            center.add(req)
        }
    }

    func recordDistractionResisted(appName: String) {
        let now = nowMs()
        guard now - lastResistBonusMs >= 5 * 60_000 else { return }
        lastResistBonusMs = now
        mutate { st in
            addXp(&st, delta: 15)
            st.activityFeed = Array((["Resisted \(appName) distraction (+15 XP)"] + st.activityFeed).prefix(15))
        }
    }

    func awardCloudCheerXp(friendName: String) {
        mutate { st in
            addXp(&st, delta: 10)
            st.activityFeed = Array((["Cheered \(friendName) (+10 XP)"] + st.activityFeed).prefix(15))
        }
    }

    // MARK: - Proof-Verified Completion & Habit Operations

    func completeHabitWithProof(
        habitId: String,
        proofStatus: ProofStatus,
        photoFileName: String? = nil,
        verdict: String? = nil,
        verifiedBy: String? = nil,
        note: String? = nil,
        dateIso: String? = nil
    ) {
        let day = dateIso ?? todayIso()
        mutate { st in
            guard let habit = st.habits.first(where: { $0.id == habitId }) else { return }
            let k = CadenceAnalytics.keyFor(habitId: habitId, dateIso: day)
            let prev = st.checkIns[k]
            let wasDone = prev?.status == .completed
            let cleanNote = note?.trimmingCharacters(in: .whitespacesAndNewlines)
            st.checkIns[k] = CheckIn(
                habitId: habitId,
                dateIso: day,
                status: .completed,
                value: (habit.type == .quitAbstain || habit.type == .quitCap) ? (prev?.value ?? 0) : habit.target,
                elapsedSeconds: habit.type == .timed ? habit.target * 60 : (prev?.elapsedSeconds ?? 0),
                note: (cleanNote?.isEmpty == false ? cleanNote : prev?.note),
                mood: prev?.mood,
                proofStatus: proofStatus,
                proofPhotoFileName: photoFileName ?? prev?.proofPhotoFileName,
                proofVerdict: verdict ?? proofStatus.label,
                proofVerifiedBy: verifiedBy ?? prev?.proofVerifiedBy
            )
            if st.activeTimer?.habitId == habitId { st.activeTimer = nil }
            st.pendingProofTrackers.removeAll(where: { $0.habitId == habitId })
            if !wasDone {
                let streak = CadenceAnalytics.computeHabitStreak(habit, state: st)
                let bonus: Int
                switch proofStatus {
                case .friendVerified: bonus = 20
                case .aiVerified, .partnerPinVerified: bonus = 15
                case .photoReceipt: bonus = 5
                default: bonus = 0
                }
                addXp(&st, delta: RankSystem.xpForHabitCompletion(habit.type, streak: streak) + bonus)
                st.activityFeed = Array((["Verified \(habit.name) (\(proofStatus.label))"] + st.activityFeed).prefix(15))
            }
        }
        syncCloudSharedCheckIn(habitId: habitId, dateIso: day, completed: true)
    }

    private func syncCloudSharedCheckIn(habitId: String, dateIso: String, completed: Bool) {
        let token = state.cloud.token
        guard !token.isEmpty,
              let sharedId = state.habits.first(where: { $0.id == habitId })?.cloudSharedHabitId else { return }
        Task {
            _ = try? await CadenceCloudApi.syncSharedHabitCheckIn(
                token: token,
                sharedHabitId: sharedId,
                dayIso: dateIso,
                completed: completed
            )
        }
    }

    func linkHabitToSharedCloud(habitId: String, sharedHabitId: Int) {
        mutate { st in
            st.habits = st.habits.map { h in
                var copy = h
                if copy.id == habitId { copy.cloudSharedHabitId = sharedHabitId }
                return copy
            }
        }
        if isCompleted(habitId, dateIso: todayIso()) {
            syncCloudSharedCheckIn(habitId: habitId, dateIso: todayIso(), completed: true)
        }
    }

    func unlinkSharedHabit(_ sharedHabitId: Int) {
        mutate { st in
            st.habits = st.habits.map { h in
                var copy = h
                if copy.cloudSharedHabitId == sharedHabitId { copy.cloudSharedHabitId = nil }
                return copy
            }
        }
    }

    @discardableResult
    func ensureLocalHabitForShared(
        sharedHabitId: Int,
        name: String,
        goalType: String,
        target: Int,
        unit: String,
        bucket: String,
        schedule: String
    ) -> Habit {
        if let existing = state.habits.first(where: { $0.cloudSharedHabitId == sharedHabitId }) {
            return existing
        }
        let parsedType = GoalType(rawValue: goalType) ?? .binary
        let parsedBucket = TimeBucket(rawValue: bucket) ?? .anytime
        let parsedSchedule = ScheduleKind(rawValue: schedule) ?? .daily
        return addHabit(
            name: name,
            type: parsedType,
            target: target,
            unit: unit,
            bucket: parsedBucket,
            schedule: parsedSchedule,
            cloudSharedHabitId: sharedHabitId
        )
    }

    func savePendingProofTracker(_ tracker: PendingProofTracker) {
        mutate { st in
            st.pendingProofTrackers.removeAll(where: { $0.habitId == tracker.habitId })
            st.pendingProofTrackers.insert(tracker, at: 0)
            st.activityFeed = Array((["Sent live proof to \(tracker.reviewerUsername)"] + st.activityFeed).prefix(15))
        }
    }

    func removePendingProofTracker(habitId: String) {
        mutate { st in
            st.pendingProofTrackers.removeAll(where: { $0.habitId == habitId })
        }
    }

    func toggleBinaryHabit(_ habitId: String, dateIso: String? = nil) {
        let day = dateIso ?? todayIso()
        mutate { st in
            guard let habit = st.habits.first(where: { $0.id == habitId }) else { return }
            let k = CadenceAnalytics.keyFor(habitId: habitId, dateIso: day)
            let existing = st.checkIns[k]
            let completing = existing?.status != .completed
            if completing {
                st.checkIns[k] = CheckIn(
                    habitId: habitId,
                    dateIso: day,
                    status: .completed,
                    value: (habit.type == .quitAbstain || habit.type == .quitCap) ? (existing?.value ?? 0) : habit.target,
                    elapsedSeconds: habit.type == .timed ? habit.target * 60 : 0,
                    note: existing?.note,
                    mood: existing?.mood
                )
                if st.activeTimer?.habitId == habitId { st.activeTimer = nil }
                let streak = CadenceAnalytics.computeHabitStreak(habit, state: st)
                addXp(&st, delta: RankSystem.xpForHabitCompletion(habit.type, streak: streak))
            } else {
                st.checkIns.removeValue(forKey: k)
                addXp(&st, delta: -RankSystem.xpForHabitCompletion(habit.type, streak: 0))
            }
        }
        syncCloudSharedCheckIn(habitId: habitId, dateIso: day, completed: isCompleted(habitId, dateIso: day))
    }

    func stepQuantitative(_ habitId: String, delta: Int, dateIso: String? = nil) {
        let day = dateIso ?? todayIso()
        mutate { st in
            guard let habit = st.habits.first(where: { $0.id == habitId }) else { return }
            let k = CadenceAnalytics.keyFor(habitId: habitId, dateIso: day)
            let prev = st.checkIns[k]
            let nextVal = max(0, (prev?.value ?? 0) + delta)
            let nextStatus: CheckInStatus
            if habit.type == .quitCap {
                nextStatus = nextVal <= habit.target ? .completed : .missed
            } else if nextVal >= habit.target {
                nextStatus = .completed
            } else if nextVal > 0 {
                nextStatus = .partial
            } else {
                nextStatus = .missed
            }
            let wasDone = prev?.status == .completed
            st.checkIns[k] = CheckIn(
                habitId: habitId,
                dateIso: day,
                status: nextStatus,
                value: nextVal,
                note: prev?.note,
                mood: prev?.mood
            )
            if !wasDone && nextStatus == .completed {
                let streak = CadenceAnalytics.computeHabitStreak(habit, state: st)
                addXp(&st, delta: RankSystem.xpForHabitCompletion(habit.type, streak: streak))
            }
        }
        syncCloudSharedCheckIn(habitId: habitId, dateIso: day, completed: isCompleted(habitId, dateIso: day))
    }

    func toggleTimerSession(_ habitId: String, dateIso: String? = nil) {
        let day = dateIso ?? todayIso()
        let now = nowMs()
        mutate { st in
            if let active = st.activeTimer, active.habitId == habitId && active.dateIso == day {
                let elapsed = active.baseElapsedSeconds + max(0, Int((now - active.startedAtMs) / 1000))
                let habit = st.habits.first(where: { $0.id == habitId })
                let targetSecs = (habit?.target ?? 10) * 60
                let done = elapsed >= targetSecs
                let k = CadenceAnalytics.keyFor(habitId: habitId, dateIso: day)
                let prev = st.checkIns[k]
                let wasDone = prev?.status == .completed
                st.activeTimer = nil
                st.checkIns[k] = CheckIn(
                    habitId: habitId,
                    dateIso: day,
                    status: done ? .completed : .partial,
                    value: elapsed / 60,
                    elapsedSeconds: elapsed,
                    note: prev?.note,
                    mood: prev?.mood,
                    proofStatus: done ? .timerVerified : (prev?.proofStatus ?? .none),
                    proofVerdict: done ? "Completed live timer (\(habit?.target ?? 0)m)" : prev?.proofVerdict
                )
                if !wasDone && done, let habit {
                    let streak = CadenceAnalytics.computeHabitStreak(habit, state: st)
                    addXp(&st, delta: RankSystem.xpForHabitCompletion(habit.type, streak: streak))
                }
            } else {
                let existingElapsed = st.checkIns[CadenceAnalytics.keyFor(habitId: habitId, dateIso: day)]?.elapsedSeconds ?? 0
                st.activeTimer = ActiveTimerSession(habitId: habitId, dateIso: day, startedAtMs: now, baseElapsedSeconds: existingElapsed)
            }
        }
        if isCompleted(habitId, dateIso: day) {
            syncCloudSharedCheckIn(habitId: habitId, dateIso: day, completed: true)
        }
    }

    func syncRunningTimerTick() {
        guard let active = state.activeTimer,
              let habit = state.habits.first(where: { $0.id == active.habitId }) else { return }
        let elapsed = active.baseElapsedSeconds + max(0, Int((nowMs() - active.startedAtMs) / 1000))
        let targetSecs = habit.target * 60
        let clamped = min(elapsed, targetSecs)
        let done = clamped >= targetSecs
        mutate { st in
            let k = CadenceAnalytics.keyFor(habitId: active.habitId, dateIso: active.dateIso)
            let prev = st.checkIns[k]
            let wasDone = prev?.status == .completed
            st.checkIns[k] = CheckIn(
                habitId: active.habitId,
                dateIso: active.dateIso,
                status: done ? .completed : .partial,
                value: clamped / 60,
                elapsedSeconds: clamped,
                note: prev?.note,
                mood: prev?.mood,
                proofStatus: done ? .timerVerified : (prev?.proofStatus ?? .none),
                proofVerdict: done ? "Completed live timer (\(habit.target)m)" : prev?.proofVerdict
            )
            if done {
                st.activeTimer = nil
                if !wasDone {
                    let streak = CadenceAnalytics.computeHabitStreak(habit, state: st)
                    addXp(&st, delta: RankSystem.xpForHabitCompletion(habit.type, streak: streak))
                }
            }
        }
        if done {
            syncCloudSharedCheckIn(habitId: active.habitId, dateIso: active.dateIso, completed: true)
        }
    }

    func logQuitSlip(_ habitId: String, dateIso: String? = nil) {
        let day = dateIso ?? todayIso()
        mutate { st in
            st.habits = st.habits.map { h in
                var copy = h
                if copy.id == habitId { copy.lastSlipEpochMs = nowMs() }
                return copy
            }
            st.checkIns[CadenceAnalytics.keyFor(habitId: habitId, dateIso: day)] = CheckIn(
                habitId: habitId,
                dateIso: day,
                status: .missed,
                value: 1,
                note: "Slip logged — timer reset"
            )
        }
    }

    func skipHabit(_ habitId: String, tag: String, dateIso: String? = nil) {
        let day = dateIso ?? todayIso()
        mutate { st in
            let k = CadenceAnalytics.keyFor(habitId: habitId, dateIso: day)
            let prev = st.checkIns[k]
            st.checkIns[k] = CheckIn(habitId: habitId, dateIso: day, status: .skipped, frictionTag: tag, note: prev?.note, mood: prev?.mood)
        }
    }

    func updateCheckInMeta(_ habitId: String, dateIso: String, mood: Int?, note: String?) {
        mutate { st in
            let k = CadenceAnalytics.keyFor(habitId: habitId, dateIso: dateIso)
            let clean = note?.trimmingCharacters(in: .whitespacesAndNewlines)
            if var existing = st.checkIns[k] {
                existing.mood = mood
                existing.note = clean?.isEmpty == false ? clean : nil
                st.checkIns[k] = existing
            } else {
                st.checkIns[k] = CheckIn(habitId: habitId, dateIso: dateIso, status: .partial, note: clean?.isEmpty == false ? clean : nil, mood: mood)
            }
        }
    }

    func applyFreezeShield(_ habitId: String, dateIso: String) -> Bool {
        guard state.freezeShields > 0 else { return false }
        mutate { st in
            guard st.freezeShields > 0 else { return }
            st.freezeShields -= 1
            let k = CadenceAnalytics.keyFor(habitId: habitId, dateIso: dateIso)
            st.checkIns[k] = CheckIn(habitId: habitId, dateIso: dateIso, status: .frozen, note: "Protected with Freeze Shield")
        }
        return true
    }

    @discardableResult
    func addHabit(
        name: String,
        type: GoalType,
        target: Int,
        unit: String,
        bucket: TimeBucket,
        schedule: ScheduleKind,
        cloudSharedHabitId: Int? = nil
    ) -> Habit {
        let id = "h-\(nowMs())-\(idCounter)"
        idCounter += 1
        let cleanName = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(MAX_HABIT_NAME_LENGTH))
        let h = Habit(
            id: id,
            name: cleanName.isEmpty ? "Habit" : cleanName,
            type: type,
            target: type == .binary ? 1 : (type == .quitAbstain ? 0 : max(1, target)),
            unit: unit.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? (type == .timed ? "min" : "done") : unit,
            bucket: bucket,
            schedule: schedule,
            createdDateIso: todayIso(),
            lastSlipEpochMs: type == .quitAbstain ? nowMs() : nil,
            cloudSharedHabitId: cloudSharedHabitId
        )
        mutate { st in
            st.habits.insert(h, at: 0)
            st.appBlocks = st.appBlocks.map { r in
                var copy = r
                if copy.requiredHabitId.isEmpty { copy.requiredHabitId = h.id }
                return copy
            }
        }
        return h
    }

    @discardableResult
    func updateHabit(_ updated: Habit) -> Bool {
        guard !isHabitActivelyLocked(updated.id) else { return false }
        mutate { st in
            st.habits = st.habits.map { $0.id == updated.id ? updated : $0 }
        }
        return true
    }

    @discardableResult
    func deleteHabit(_ habitId: String) -> Bool {
        guard !isHabitActivelyLocked(habitId) else { return false }
        mutate { st in
            st.habits.removeAll(where: { $0.id == habitId })
            st.checkIns = st.checkIns.filter { $0.value.habitId != habitId }
            if st.activeTimer?.habitId == habitId { st.activeTimer = nil }
            let fallback = st.habits.first?.id ?? ""
            st.appBlocks = st.appBlocks.map { r in
                var copy = r
                if copy.requiredHabitId == habitId {
                    if fallback.isEmpty {
                        if copy.blockMode.usesHabit { copy.enabled = false }
                        copy.requiredHabitId = ""
                    } else {
                        copy.requiredHabitId = fallback
                    }
                }
                return copy
            }
        }
        return true
    }

    func applyStarterPack(_ packId: String) {
        guard let pack = Self.starterPacks.first(where: { $0.id == packId }) else { return }
        let existing = Set(state.habits.map { $0.name.lowercased() })
        for h in pack.habits where !existing.contains(h.name.lowercased()) {
            addHabit(name: h.name, type: h.type, target: h.target, unit: h.unit, bucket: h.bucket, schedule: h.schedule)
        }
    }

    // MARK: - Shield & Guard Settings

    @discardableResult
    func toggleAppBlock(_ appKey: String) -> Bool {
        if let rule = state.appBlocks.first(where: { $0.appKey == appKey }),
           rule.enabled && isAppRuleActivelyLocked(appKey) {
            return false
        }
        mutate { st in
            let fallback = st.habits.first?.id ?? ""
            st.appBlocks = st.appBlocks.map { r in
                var copy = r
                if copy.appKey == appKey {
                    copy.enabled.toggle()
                    if copy.requiredHabitId.isEmpty { copy.requiredHabitId = fallback }
                }
                return copy
            }
        }
        return true
    }

    @discardableResult
    func setAppBlockHabit(appKey: String, habitId: String) -> Bool {
        if isAppRuleActivelyLocked(appKey) && isCompleted(habitId, dateIso: todayIso()) {
            return false
        }
        mutate { st in
            st.appBlocks = st.appBlocks.map { r in
                var copy = r
                if copy.appKey == appKey { copy.requiredHabitId = habitId }
                return copy
            }
        }
        return true
    }

    func updateProofPolicy(method: ProofMethod? = nil, notifyFriendsOnBreakPass: Bool? = nil) {
        mutate { st in
            if let method { st.guardConfig.unlockProofMethod = method }
            if let notifyFriendsOnBreakPass { st.guardConfig.notifyFriendsOnBreakPass = notifyFriendsOnBreakPass }
        }
    }

    func updateBreakPassPolicy(dailyLimit: Int? = nil, durationMinutes: Int? = nil) {
        mutate { st in
            if let dailyLimit { st.guardConfig.dailyBreakPassLimit = max(0, min(10, dailyLimit)) }
            if let durationMinutes { st.guardConfig.breakPassMinutes = max(1, min(30, durationMinutes)) }
        }
    }

    func updateStrictMode(enabled: Bool, cooldownMinutes: Int? = nil, partnerName: String? = nil) {
        mutate { st in
            st.guardConfig.strictModeEnabled = enabled
            if let cooldownMinutes { st.guardConfig.cooldownMinutes = cooldownMinutes }
            if let partnerName { st.guardConfig.partnerName = partnerName }
            if !enabled { st.guardConfig.unlockRequestedAtMs = 0 }
        }
    }

    func regeneratePartnerPin() {
        let pin = String(Int.random(in: 1000...9999))
        mutate { st in st.guardConfig.partnerPin = pin }
    }

    static let cooldownClaimWindowMinutes: Int = 5
    static let cooldownClaimWindowMs: Int64 = Int64(cooldownClaimWindowMinutes) * 60_000

    enum CooldownStatus: Equatable {
        case idle
        case countingDown(remainingMs: Int64, totalMs: Int64)
        case readyToClaim(claimRemainingMs: Int64, claimWindowMs: Int64)
        case expired
    }

    func requestStrictModeCooldown() {
        let ts = nowMs()
        mutate { st in
            st.guardConfig.unlockRequestedAtMs = ts
            st.activityFeed = Array((["Started \(st.guardConfig.cooldownMinutes)m unlock cooldown (\(Self.cooldownClaimWindowMinutes)m claim window)"] + st.activityFeed).prefix(15))
        }
    }

    func cooldownStatus(nowMs overrideNow: Int64? = nil) -> CooldownStatus {
        let req = state.guardConfig.unlockRequestedAtMs
        guard req > 0 else { return .idle }
        let totalMs = Int64(max(1, state.guardConfig.cooldownMinutes)) * 60_000
        let current = overrideNow ?? nowMs()
        let elapsedMs = current - req
        if elapsedMs < 0 {
            return .countingDown(remainingMs: totalMs, totalMs: totalMs)
        }
        if elapsedMs < totalMs {
            return .countingDown(remainingMs: totalMs - elapsedMs, totalMs: totalMs)
        }
        let pastCooldownMs = elapsedMs - totalMs
        if pastCooldownMs < Self.cooldownClaimWindowMs {
            return .readyToClaim(
                claimRemainingMs: Self.cooldownClaimWindowMs - pastCooldownMs,
                claimWindowMs: Self.cooldownClaimWindowMs
            )
        }
        return .expired
    }

    func isCooldownSatisfied(nowMs overrideNow: Int64? = nil) -> Bool {
        if case .readyToClaim = cooldownStatus(nowMs: overrideNow) {
            return true
        }
        return false
    }

    @discardableResult
    func resetExpiredCooldownIfNeeded(nowMs overrideNow: Int64? = nil) -> Bool {
        let current = overrideNow ?? nowMs()
        guard case .expired = cooldownStatus(nowMs: current) else { return false }
        mutate { st in
            st.guardConfig.unlockRequestedAtMs = 0
            st.activityFeed = Array((["Cooldown expired (not pressed within \(Self.cooldownClaimWindowMinutes)m) — clock reset"] + st.activityFeed).prefix(15))
        }
        return true
    }

    func unlockStrictModeNow(method: String) {
        mutate { st in
            st.guardConfig.strictModeEnabled = false
            st.guardConfig.unlockRequestedAtMs = 0
            st.activityFeed = Array((["Strict Mode unlocked (\(method))"] + st.activityFeed).prefix(15))
        }
    }

    func grantTemporaryLockOverride(method: String, durationMinutes: Int = 3) {
        let untilMs = nowMs() + Int64(durationMinutes * 60_000)
        let lockedApps = state.appBlocks.filter { isAppRuleActivelyLocked($0.appKey) }.map { $0.appName }
        mutate { st in
            st.guardConfig.lockOverrideUntilEpochMs = untilMs
            st.guardConfig.unlockRequestedAtMs = 0
            st.activityFeed = Array((["Lock edit override granted for \(durationMinutes)m (\(method))"] + st.activityFeed).prefix(15))
        }
        if state.guardConfig.notifyFriendsOnBreakPass && !state.cloud.token.isEmpty && !lockedApps.isEmpty {
            let token = state.cloud.token
            Task {
                _ = try? await CadenceCloudApi.sendAccountabilityPing(
                    token: token,
                    kind: "break_pass",
                    appName: lockedApps[0],
                    habitName: "Lock override (\(method))",
                    detail: "Unlocked editing while \(lockedApps.joined(separator: ", ")) was locked"
                )
            }
        }
    }

    func completeOnboarding(
        age: Int,
        guessedHours: Double,
        actualHours: Double,
        selectedStarterIds: Set<String>,
        customHabits: [Habit],
        skipHabits: Bool,
        selectedAppKeys: Set<String>
    ) {
        let today = todayIso()
        mutate { st in
            st.onboarding = OnboardingProfile(completed: true, age: age, guessedHoursPerDay: guessedHours, actualHoursPerDay: actualHours)
            if !skipHabits {
                let starters = Self.starterCatalog.filter { selectedStarterIds.contains($0.id) }.map { h -> Habit in
                    var copy = h
                    copy.createdDateIso = today
                    return copy
                }
                let customs = customHabits.map { h -> Habit in
                    var copy = h
                    copy.createdDateIso = today
                    return copy
                }
                var merged = customs + starters
                for old in st.habits where !merged.contains(where: { $0.id == old.id }) {
                    merged.append(old)
                }
                st.habits = merged
            }
            let fallbackId = st.habits.first?.id ?? ""
            st.appBlocks = st.appBlocks.map { r in
                var copy = r
                let linked = st.habits.contains(where: { $0.id == copy.requiredHabitId }) ? copy.requiredHabitId : fallbackId
                copy.requiredHabitId = linked
                copy.enabled = selectedAppKeys.contains(copy.appKey) && !linked.isEmpty
                return copy
            }
            st.lastActiveDateIso = today
        }
    }

    func skipOnboarding() {
        mutate { st in
            st.onboarding.completed = true
            st.lastActiveDateIso = todayIso()
        }
    }

    func replayOnboarding() {
        mutate { st in st.onboarding.completed = false }
    }

    func toggleVacationMode() {
        mutate { st in st.vacationMode.toggle() }
    }

    func toggleAutoFreezeShield() {
        mutate { st in st.autoUseFreezeShield.toggle() }
    }

    func resetAllData() {
        state = Self.createCleanInitialState()
        if let data = try? JSONEncoder().encode(state) {
            try? data.write(to: stateURL, options: .atomic)
        }
    }

    func exportJsonBackup() -> String {
        var safe = state
        safe.cloud.token = "" // never leak per-device auth token
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? enc.encode(safe) else { return "{}" }
        return String(data: data, encoding: .utf8) ?? "{}"
    }
}
