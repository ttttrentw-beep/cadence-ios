import SwiftUI

struct AppBlockOverlayView: View {
    @EnvironmentObject var store: CadenceStore
    @Environment(\.openURL) private var openURL

    let target: ActiveBlockOverlayTarget
    var onGoToToday: () -> Void

    @State private var showProofGate = false
    @State private var showBreakPassConfirm = false
    @State private var passBreathSecs = 3

    private var rule: AppBlockRule? {
        store.state.appBlocks.first(where: { $0.appKey == target.appKey })
    }

    private var habit: Habit? {
        let id = target.habitId.isEmpty ? (rule?.requiredHabitId ?? "") : target.habitId
        return store.state.habits.first(where: { $0.id == id })
    }

    private var activeReason: BlockReason? {
        if let rule {
            if let live = store.activeBlockReason(for: rule) { return live }
            return target.isPreview ? target.blockReason : nil
        }
        return target.blockReason
    }

    private var isUnlocked: Bool { activeReason == nil }

    var body: some View {
        let usedMins = Int((rule?.usedTodayMs ?? 0) / 60_000)
        let limitMins = max(1, rule?.dailyLimitMinutes ?? 30)
        let remMins = max(0, limitMins - usedMins)
        let usesLimit = rule?.blockMode.usesDailyLimit == true

        ZStack {
            Color.cadenceBg.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 18) {
                    Spacer(minLength: 24)
                    Image(systemName: isUnlocked ? "checkmark.circle.fill" : (activeReason == .alwaysBanned ? "nosign" : ((activeReason == .dailyLimitReached || target.passExpired) ? "hourglass" : "lock.fill")))
                        .font(.system(size: 52))
                        .foregroundColor(isUnlocked ? Color.cadencePrimary : (activeReason == .alwaysBanned ? .red : Color.cadenceTertiary))

                    Text(
                        isUnlocked ? "\(target.appName) is unlocked" :
                        activeReason == .alwaysBanned ? "\(target.appName) is banned" :
                        activeReason == .dailyLimitReached ? "Daily \(target.appName) limit reached" :
                        target.passExpired ? "Your \(store.state.guardConfig.breakPassMinutes)-min \(target.appName) session ended" :
                        "\(target.appName) is paused"
                    )
                    .font(.title2.bold())
                    .multilineTextAlignment(.center)

                    Text(
                        isUnlocked && usesLimit ? "\(remMins) of \(limitMins) min remaining on \(target.appName) today. Pick a timed session below." :
                        isUnlocked ? "Habit verified. Enjoy \(target.appName) guilt-free for the rest of today." :
                        activeReason == .alwaysBanned ? "You outright banned \(target.appName) 24/7 to protect your time. No break passes or quick skips." :
                        activeReason == .dailyLimitReached ? "You used \(usedMins) of your \(limitMins)-minute daily cap on \(target.appName). Resets automatically at midnight." :
                        rule?.blockMode == .habitAndLimit ? "Prove your linked habit first to unlock your \(limitMins)-min daily budget on \(target.appName) (\(remMins)m left today)." :
                        "Prove your linked habit first to unlock \(target.appName)."
                    )
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)

                    if activeReason == .alwaysBanned || activeReason == .dailyLimitReached {
                        if activeReason == .dailyLimitReached {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Text("Today's \(target.appName) budget").font(.caption).foregroundColor(.secondary)
                                    Spacer()
                                    Text("\(usedMins) / \(limitMins) min").font(.caption.monospaced().bold()).foregroundColor(.red)
                                }
                                ProgressView(value: min(1.0, Double(usedMins) / Double(limitMins))).tint(.red)
                                Text("Daily caps stop endless scrolling even after you finish your habits.")
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                            }
                            .padding()
                            .background(Color.cadenceSurface)
                            .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.cadenceTertiary.opacity(0.6)))
                            .cornerRadius(16)
                        }

                        Button {
                            store.recordDistractionResisted(appName: target.appName)
                            store.activeBlockOverlay = nil
                            onGoToToday()
                        } label: {
                            Text("Stay committed · Open Cadence (+15 XP)")
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .fontWeight(.semibold)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(Color.cadencePrimary)
                    } else if let habit, activeReason == .habitIncomplete {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Required habit").font(.caption).foregroundColor(.secondary)
                            Text(habit.name).font(.title3.bold())
                            Text("\(habit.target) \(habit.unit)")
                                .font(.caption.monospaced())
                                .foregroundColor(Color.cadencePrimary)
                        }
                        .padding()
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.cadenceSurface)
                        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.cadenceOutline))
                        .cornerRadius(16)

                        if showProofGate {
                            ProofVerificationView(
                                habit: habit,
                                targetAppLabel: target.appName,
                                onVerified: {
                                    if !usesLimit { launchTargetAppAndClose() } else { showProofGate = false }
                                },
                                onCancel: { showProofGate = false }
                            )
                        } else if showBreakPassConfirm {
                            breakPassCard(habit: habit)
                        } else {
                            VStack(spacing: 10) {
                                Button {
                                    store.recordDistractionResisted(appName: target.appName)
                                    store.activeBlockOverlay = nil
                                    onGoToToday()
                                } label: {
                                    Text("Go do \(habit.name) (+15 XP)")
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 14)
                                        .fontWeight(.semibold)
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(Color.cadencePrimary)

                                Button {
                                    showProofGate = true
                                } label: {
                                    Label("Prove I finished (\(store.state.guardConfig.unlockProofMethod.label))", systemImage: "camera")
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 12)
                                }
                                .buttonStyle(.bordered)

                                let limit = store.state.guardConfig.dailyBreakPassLimit
                                let left = store.remainingBreakPassesToday()
                                let mins = store.state.guardConfig.breakPassMinutes
                                if limit > 0 {
                                    VStack(spacing: 8) {
                                        HStack {
                                            Text("Need a quick break first?").font(.caption.bold())
                                            Spacer()
                                            Text("\(left) / \(limit) left today")
                                                .font(.caption.monospaced())
                                                .foregroundColor(left > 0 ? Color.cadencePrimary : .red)
                                        }
                                        Button {
                                            passBreathSecs = 3
                                            showBreakPassConfirm = true
                                        } label: {
                                            Text(left > 0 ? "I haven't yet — give me a \(mins)-min pass" : "No passes left today — finish \(habit.name)")
                                                .font(.caption.bold())
                                                .frame(maxWidth: .infinity)
                                        }
                                        .buttonStyle(.bordered)
                                        .disabled(left <= 0)
                                    }
                                    .padding(14)
                                    .background(Color.cadenceSurfaceVariant)
                                    .cornerRadius(14)
                                }
                            }
                        }
                    } else if usesLimit {
                        let activePassLeftMs = max(0, (rule?.tempPassUntilEpochMs ?? 0) - store.nowMs())
                        if activePassLeftMs > 0 {
                            let activeMins = max(1, Int((activePassLeftMs + 59_999) / 60_000))
                            VStack(spacing: 10) {
                                Text("Budgeted session active · ~\(activeMins)m left in this pass (\(remMins)m remaining in daily cap).")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                    .multilineTextAlignment(.center)
                                Button {
                                    launchTargetAppAndClose()
                                } label: {
                                    Text("Open \(target.appName)")
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 14)
                                        .fontWeight(.semibold)
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(Color.cadencePrimary)
                            }
                        } else {
                            VStack(spacing: 10) {
                                Text("Start a budgeted \(target.appName) session (\(remMins)m left today):")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                HStack(spacing: 8) {
                                    ForEach([5, 10, 15].filter { $0 <= remMins } + (remMins > 0 && ![5, 10, 15].contains(remMins) ? [remMins] : []), id: \.self) { m in
                                        Button("\(m)m") {
                                            if store.startDailyBudgetSession(appKey: target.appKey, minutes: m) {
                                                launchTargetAppAndClose()
                                            }
                                        }
                                        .buttonStyle(.borderedProminent)
                                        .tint(Color.cadencePrimary)
                                        .frame(maxWidth: .infinity)
                                    }
                                }
                            }
                        }
                    } else {
                        Button {
                            launchTargetAppAndClose()
                        } label: {
                            Text("Open \(target.appName)")
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .fontWeight(.semibold)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(Color.cadencePrimary)
                    }

                    Button("Close") {
                        store.activeBlockOverlay = nil
                    }
                    .foregroundColor(.secondary)
                    .padding(.top, 8)
                }
                .padding(24)
            }
        }
        .onAppear {
            if target.startInProof && activeReason == .habitIncomplete { showProofGate = true }
        }
    }

    private func breakPassCard(habit: Habit) -> some View {
        let left = store.remainingBreakPassesToday()
        let mins = store.state.guardConfig.breakPassMinutes
        return VStack(alignment: .leading, spacing: 12) {
            Text("Use 1 of your \(left) daily passes?").font(.headline)
            Text("You'll get \(mins) intentional minutes on \(target.appName). Cadence notifies you when time is up and pings your friends if break-pass sharing is on.")
                .font(.caption)
                .foregroundColor(.secondary)

            Button {
                if store.startBreakPass(appKey: target.appKey) != nil {
                    launchTargetAppAndClose()
                }
            } label: {
                Text(passBreathSecs > 0 ? "Pause & breathe (\(passBreathSecs))..." : "Start \(mins)-min \(target.appName) session")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .fontWeight(.semibold)
            }
            .buttonStyle(.borderedProminent)
            .tint(Color.cadencePrimary)
            .disabled(passBreathSecs > 0 || left <= 0)

            Button("Back") { showBreakPassConfirm = false }
                .frame(maxWidth: .infinity)
        }
        .padding(16)
        .background(Color.cadenceSurfaceVariant)
        .cornerRadius(16)
        .task(id: showBreakPassConfirm) {
            while passBreathSecs > 0 && showBreakPassConfirm && !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                passBreathSecs -= 1
            }
        }
    }

    private func launchTargetAppAndClose() {
        store.activeBlockOverlay = nil
        if let url = URL(string: target.urlScheme) {
            openURL(url)
        }
    }
}

/// Friction Guard for Strict Mode unlock or temporary 3-minute Lock Override (Cooldown / Partner PIN / Timed Phrase)
struct FrictionGuardView: View {
    @EnvironmentObject var store: CadenceStore
    let isLockOverride: Bool

    private let phraseWaitSeconds = 600 // 10 minutes
    @State private var pinInput = ""
    @State private var phraseInput = ""
    @State private var feedback: String? = nil
    @State private var phraseCountdown = 600
    @State private var nowMs: Int64 = Int64(Date().timeIntervalSince1970 * 1000)

    private var guardCfg: UninstallGuardConfig { store.state.guardConfig }
    private var cooldownStatus: CadenceStore.CooldownStatus { store.cooldownStatus(nowMs: nowMs) }

    var body: some View {
        ZStack {
            Color.cadenceBg.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 16) {
                    Image(systemName: "shield.fill")
                        .font(.system(size: 48))
                        .foregroundColor(Color.cadencePrimary)

                    Text(isLockOverride ? "Pause — this habit is locking your apps" : "Pause before unlocking Strict Mode")
                        .font(.title3.bold())
                        .multilineTextAlignment(.center)

                    Text(isLockOverride
                         ? "You can't delete or weaken a locked habit/rule on impulse. Finish & prove your habit first — or pass one intentional friction step for a 3-min edit pass."
                         : "You enabled Strict Mode to stop impulsive changes. Stay committed or complete one friction step below.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)

                    Button {
                        store.showLockOverrideGuard = false
                    } label: {
                        Text("Keep my shield active")
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .fontWeight(.semibold)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Color.cadencePrimary)

                    // Option 1: Cooldown
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Option 1 · Cooldown timer (\(guardCfg.cooldownMinutes) min)").font(.subheadline.bold())
                        switch cooldownStatus {
                        case .idle, .expired:
                            Text("Runs in the background for \(guardCfg.cooldownMinutes) min. Once finished, you have \(CadenceStore.cooldownClaimWindowMinutes) min to tap Unlock or the clock resets.")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            Button("Start \(guardCfg.cooldownMinutes)-minute cooldown") {
                                feedback = nil
                                store.requestStrictModeCooldown()
                            }
                            .buttonStyle(.bordered)
                            .frame(maxWidth: .infinity)

                        case .countingDown(let remMs, let totalMs):
                            let mins = remMs / 60_000
                            let secs = (remMs % 60_000) / 1000
                            let elapsed = Double(max(0, totalMs - remMs))
                            HStack {
                                Text("Waiting out impulse")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                Spacer()
                                Text(String(format: "%02d:%02d left", mins, secs))
                                    .font(.caption.monospaced())
                                    .foregroundColor(Color.cadencePrimary)
                            }
                            ProgressView(value: elapsed, total: Double(max(1, totalMs)))
                                .tint(Color.cadencePrimary)
                            Text("When finished, press Unlock within \(CadenceStore.cooldownClaimWindowMinutes) min or the timer resets to \(guardCfg.cooldownMinutes) min.")
                                .font(.caption2)
                                .foregroundColor(.secondary)

                        case .readyToClaim(let claimRemMs, let claimWinMs):
                            let cMins = claimRemMs / 60_000
                            let cSecs = (claimRemMs % 60_000) / 1000
                            let urgentColor: Color = claimRemMs < 60_000 ? .red : Color.cadenceTertiary
                            HStack {
                                Text("Confirm before timer resets")
                                    .font(.caption.weight(.medium))
                                    .foregroundColor(urgentColor)
                                Spacer()
                                Text(String(format: "%02d:%02d left", cMins, cSecs))
                                    .font(.caption.monospaced().bold())
                                    .foregroundColor(urgentColor)
                            }
                            ProgressView(value: Double(max(0, claimRemMs)), total: Double(max(1, claimWinMs)))
                                .tint(urgentColor)
                            Button(isLockOverride ? "Cooldown complete · Unlock 3-min edit pass" : "Cooldown complete · Unlock Strict Mode") {
                                let clickNow = store.nowMs()
                                if store.isCooldownSatisfied(nowMs: clickNow) {
                                    performUnlock("Cooldown completed")
                                } else {
                                    store.resetExpiredCooldownIfNeeded(nowMs: clickNow)
                                    feedback = "Cooldown expired — Unlock wasn't pressed within \(CadenceStore.cooldownClaimWindowMinutes) min, so the clock reset."
                                }
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(Color.cadencePrimary)
                            .frame(maxWidth: .infinity)
                        }
                    }
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.cadenceSurface)
                    .cornerRadius(14)

                    // Option 2: Partner PIN
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Option 2 · Partner PIN").font(.subheadline.bold())
                        TextField("Enter partner PIN", text: $pinInput)
                            .keyboardType(.numberPad)
                            .textFieldStyle(.roundedBorder)
                        Button("Verify partner PIN") {
                            if pinInput == guardCfg.partnerPin {
                                performUnlock("Partner PIN verified")
                            } else {
                                feedback = "PIN does not match partner PIN."
                            }
                        }
                        .buttonStyle(.bordered)
                        .frame(maxWidth: .infinity)
                    }
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.cadenceSurface)
                    .cornerRadius(14)

                    // Option 3: 10-Minute Commitment Phrase
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("Option 3 · Commitment phrase (10 min)").font(.subheadline.bold())
                            Spacer()
                            if phraseCountdown > 0 {
                                Text(String(format: "%02d:%02d", phraseCountdown / 60, phraseCountdown % 60))
                                    .font(.caption.monospaced().bold())
                                    .foregroundColor(Color.cadenceTertiary)
                            }
                        }
                        if phraseCountdown > 0 {
                            ProgressView(value: Double(phraseWaitSeconds - phraseCountdown), total: Double(phraseWaitSeconds))
                                .tint(Color.cadenceTertiary)
                        }
                        Text("\"\(guardCfg.commitmentPhrase)\"")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        TextField("Type exact phrase", text: $phraseInput)
                            .textFieldStyle(.roundedBorder)
                            .disabled(phraseCountdown > 0)
                        Button(
                            phraseCountdown > 0
                                ? String(format: "Wait %02d:%02d before phrase unlock...", phraseCountdown / 60, phraseCountdown % 60)
                                : (isLockOverride ? "Unlock 3-min edit pass" : "Unlock via phrase")
                        ) {
                            if phraseInput.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == guardCfg.commitmentPhrase.lowercased() {
                                performUnlock("Commitment phrase typed")
                            } else {
                                feedback = "Phrase does not match exactly."
                            }
                        }
                        .buttonStyle(.bordered)
                        .disabled(phraseCountdown > 0)
                        .frame(maxWidth: .infinity)
                    }
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.cadenceSurface)
                    .cornerRadius(14)

                    if let fb = feedback {
                        Text(fb).font(.caption).foregroundColor(.red)
                    }
                }
                .padding(24)
            }
        }
        .onAppear {
            phraseCountdown = phraseWaitSeconds
            let current = store.nowMs()
            nowMs = current
            if store.resetExpiredCooldownIfNeeded(nowMs: current) {
                feedback = "Cooldown expired — Unlock wasn't pressed within \(CadenceStore.cooldownClaimWindowMinutes) min, so the clock reset."
            }
        }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                let current = store.nowMs()
                nowMs = current
                if store.resetExpiredCooldownIfNeeded(nowMs: current) {
                    feedback = "Cooldown expired — Unlock wasn't pressed within \(CadenceStore.cooldownClaimWindowMinutes) min, so the clock reset."
                }
                if phraseCountdown > 0 { phraseCountdown -= 1 }
            }
        }
    }

    private func performUnlock(_ method: String) {
        if isLockOverride {
            store.grantTemporaryLockOverride(method: method, durationMinutes: 3)
        } else {
            store.unlockStrictModeNow(method: method)
        }
        store.showLockOverrideGuard = false
    }
}
