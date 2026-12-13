import SwiftUI

struct AppBlockOverlayView: View {
    @EnvironmentObject var store: CadenceStore
    @Environment(\.openURL) private var openURL

    let target: ActiveBlockOverlayTarget
    var onGoToToday: () -> Void

    @State private var showProofGate = false
    @State private var showBreakPassConfirm = false
    @State private var passBreathSecs = 3

    private var habit: Habit? {
        store.state.habits.first(where: { $0.id == target.habitId })
    }

    private var isDone: Bool {
        guard let habit else { return true }
        return store.isCompleted(habit.id)
    }

    var body: some View {
        ZStack {
            Color.cadenceBg.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 18) {
                    Spacer(minLength: 24)
                    Image(systemName: isDone ? "checkmark.circle.fill" : (target.passExpired ? "hourglass" : "lock.fill"))
                        .font(.system(size: 52))
                        .foregroundColor(isDone ? Color.cadencePrimary : Color.cadenceTertiary)

                    Text(isDone ? "\(target.appName) is unlocked" : (target.passExpired ? "Your \(store.state.guardConfig.breakPassMinutes)-min \(target.appName) session ended" : "\(target.appName) is paused"))
                        .font(.title2.bold())
                        .multilineTextAlignment(.center)

                    Text(isDone ? "Habit verified. Enjoy \(target.appName) guilt-free for the rest of today." : "Prove your linked habit first to unlock \(target.appName) for the rest of today.")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)

                    if let habit, !isDone {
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
                                    launchTargetAppAndClose()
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
            if target.startInProof { showProofGate = true }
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

struct FrictionGuardView: View {
    @EnvironmentObject var store: CadenceStore
    let isLockOverride: Bool

    @State private var pinInput = ""
    @State private var phraseInput = ""
    @State private var feedback: String? = nil
    @State private var phraseCountdown = 25
    @State private var nowMs: Int64 = Int64(Date().timeIntervalSince1970 * 1000)

    private var guardCfg: UninstallGuardConfig { store.state.guardConfig }
    private var cooldownStarted: Bool { guardCfg.unlockRequestedAtMs > 0 }
    private var totalCooldownMs: Int64 { Int64(guardCfg.cooldownMinutes) * 60_000 }
    private var remainingMs: Int64 {
        guard cooldownStarted else { return totalCooldownMs }
        return max(0, totalCooldownMs - (nowMs - guardCfg.unlockRequestedAtMs))
    }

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

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Option 1 · Cooldown timer (\(guardCfg.cooldownMinutes) min)").font(.subheadline.bold())
                        if !cooldownStarted {
                            Button("Start \(guardCfg.cooldownMinutes)-minute cooldown") {
                                store.requestStrictModeCooldown()
                            }
                            .buttonStyle(.bordered)
                            .frame(maxWidth: .infinity)
                        } else if remainingMs > 0 {
                            let mins = remainingMs / 60_000
                            let secs = (remainingMs % 60_000) / 1000
                            Text(String(format: "Waiting out impulse · %02d:%02d left", mins, secs))
                                .font(.caption.monospaced())
                                .foregroundColor(Color.cadencePrimary)
                        } else {
                            Button("Cooldown complete · Unlock") {
                                performUnlock("Cooldown completed")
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

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Option 3 · Type commitment phrase").font(.subheadline.bold())
                        Text("\"\(guardCfg.commitmentPhrase)\"")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        TextField("Type exact phrase", text: $phraseInput)
                            .textFieldStyle(.roundedBorder)
                        Button(phraseCountdown > 0 ? "Wait \(phraseCountdown)s before phrase unlock..." : (isLockOverride ? "Unlock 3-min edit pass" : "Unlock via phrase")) {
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
            phraseCountdown = guardCfg.strictModeEnabled ? 45 : 25
        }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                nowMs = store.nowMs()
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
