import SwiftUI
import UIKit

struct ShieldView: View {
    @EnvironmentObject var store: CadenceStore

    @State private var habitPickerRule: AppBlockRule? = nil
    @State private var showShortcutsGuide = false
    @State private var partnerNameDraft = ""
    @State private var copiedLink: String? = nil

    private var strictActive: Bool { store.state.guardConfig.strictModeEnabled }
    private var anyActiveLock: Bool { store.hasAnyActiveAppLock() }

    private func openGuard(strictUnlock: Bool = false) {
        store.guardIsStrictUnlock = strictUnlock || strictActive
        store.showLockOverrideGuard = true
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Color.cadenceBg.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 14) {
                        shortcutsSetupBanner
                        appBlocksSection
                        proofModeCard
                        breakPassesCard
                        strictModeCard
                        iosUninstallFrictionCard
                    }
                    .padding(16)
                }
            }
            .navigationTitle("App Shield")
            .sheet(item: $habitPickerRule) { rule in
                linkedHabitPickerSheet(rule: rule)
            }
            .sheet(isPresented: $showShortcutsGuide) {
                ShortcutsSetupGuideSheet()
                    .environmentObject(store)
            }
            .onAppear {
                partnerNameDraft = store.state.guardConfig.partnerName
            }
        }
    }

    private var shortcutsSetupBanner: some View {
        Button {
            showShortcutsGuide = true
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "bolt.shield.fill")
                    .font(.title2)
                    .foregroundColor(Color.cadencePrimary)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Connect iOS Shortcuts App Blocker (optional)")
                        .font(.subheadline.bold())
                    Text("Not required for tracking habits or shared habits with friends — set this up in 10 seconds only if you turn on an app block below.")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.leading)
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundColor(.secondary)
            }
            .padding(14)
            .background(Color.cadenceSurfaceVariant)
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.cadencePrimary.opacity(0.45)))
            .cornerRadius(14)
        }
        .foregroundColor(.primary)
    }

    private var appBlocksSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Ban 24/7, daily limits, or habit-gated")
                .font(.headline)

            ForEach(store.state.appBlocks) { rule in
                let habit = store.state.habits.first(where: { $0.id == rule.requiredHabitId })
                let reason = store.activeBlockReason(for: rule)
                let isBanned = rule.enabled && rule.blockMode == .alwaysBan
                let usedMins = Int(rule.usedTodayMs / 60_000)
                let limitMins = max(5, rule.dailyLimitMinutes)
                let limitHit = rule.enabled && rule.blockMode.usesDailyLimit && usedMins >= limitMins
                let isLockedNow = reason != nil

                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Image(systemName: isBanned ? "nosign" : (isLockedNow ? "lock.fill" : "lock.open.fill"))
                            .foregroundColor(isBanned || limitHit ? .red : (isLockedNow ? Color.cadenceTertiary : Color.cadencePrimary))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(rule.appName).font(.subheadline.bold())
                            Text(
                                !rule.enabled ? "Rule paused" :
                                isBanned ? "Outright banned 24/7" :
                                limitHit ? "Daily limit reached (\(usedMins)/\(limitMins)m)" :
                                rule.blockMode == .timeLimitOnly ? "Daily limit: \(usedMins)/\(limitMins)m used today" :
                                habit == nil ? "Pick a habit or switch to Ban / Time limit" :
                                reason == .habitIncomplete && rule.blockMode == .habitAndLimit ? "Locked until \(habit!.name) · then \(limitMins)m/day cap" :
                                reason == .habitIncomplete ? "Locked until: \(habit!.name)" :
                                rule.blockMode == .habitAndLimit ? "Unlocked · \(max(0, limitMins - usedMins))/\(limitMins)m left today" :
                                "Unlocked for today"
                            )
                            .font(.caption2)
                            .foregroundColor(isBanned || limitHit ? .red : (isLockedNow ? Color.cadenceTertiary : .secondary))
                        }
                        Spacer()
                        Toggle("", isOn: Binding(
                            get: { rule.enabled },
                            set: { wantOn in
                                if wantOn && store.state.habits.isEmpty && rule.blockMode.usesHabit {
                                    _ = store.updateAppBlockPolicy(appKey: rule.appKey, blockMode: .alwaysBan)
                                }
                                if !wantOn && store.isAppRuleActivelyLocked(rule.appKey) {
                                    openGuard()
                                } else {
                                    _ = store.toggleAppBlock(rule.appKey)
                                }
                            }
                        ))
                        .labelsHidden()
                        .tint(Color.cadencePrimary)
                    }

                    if rule.enabled {
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                            ForEach([AppBlockMode.habitOnly, .habitAndLimit, .timeLimitOnly, .alwaysBan]) { mode in
                                Button(mode.shortLabel) {
                                    if !store.updateAppBlockPolicy(appKey: rule.appKey, blockMode: mode) {
                                        openGuard()
                                    }
                                }
                                .font(.caption2.bold())
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                                .background(rule.blockMode == mode ? (mode == .alwaysBan ? Color.red.opacity(0.25) : Color.cadencePrimary.opacity(0.24)) : Color.cadenceSurfaceVariant)
                                .foregroundColor(rule.blockMode == mode ? (mode == .alwaysBan ? .red : Color.cadencePrimary) : .primary)
                                .cornerRadius(8)
                            }
                        }

                        if rule.blockMode.usesDailyLimit {
                            HStack(spacing: 5) {
                                Text("Cap:").font(.caption2).foregroundColor(.secondary)
                                ForEach([15, 30, 45, 60, 90], id: \.self) { m in
                                    Button("\(m)m") {
                                        if !store.updateAppBlockPolicy(appKey: rule.appKey, dailyLimitMinutes: m) {
                                            openGuard()
                                        }
                                    }
                                    .font(.caption2.bold())
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 5)
                                    .background(rule.dailyLimitMinutes == m ? Color.cadencePrimary.opacity(0.24) : Color.cadenceSurfaceVariant)
                                    .cornerRadius(7)
                                }
                            }
                        }

                        HStack(spacing: 8) {
                            if rule.blockMode.usesHabit && !store.state.habits.isEmpty {
                                Button("Habit: \(habit?.name ?? "Pick")") {
                                    habitPickerRule = rule
                                }
                                .font(.caption)
                                .buttonStyle(.bordered)
                                .lineLimit(1)
                            } else {
                                Text(isBanned ? "24/7 ban" : "Resets midnight")
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                            }

                            Spacer()

                            Button(copiedLink == rule.appKey ? "Copied!" : "Copy URL") {
                                UIPasteboard.general.string = rule.shortcutDeepLink
                                copiedLink = rule.appKey
                            }
                            .font(.caption2)
                            .buttonStyle(.bordered)

                            Button("Test") {
                                let previewOnly = reason == nil && rule.blockMode == .habitOnly
                                store.activeBlockOverlay = ActiveBlockOverlayTarget(
                                    appKey: rule.appKey,
                                    appName: rule.appName,
                                    urlScheme: rule.urlScheme,
                                    habitId: rule.requiredHabitId,
                                    passExpired: false,
                                    startInProof: false,
                                    blockReason: reason ?? (previewOnly ? .habitIncomplete : nil),
                                    isPreview: previewOnly
                                )
                            }
                            .font(.caption)
                            .buttonStyle(.borderedProminent)
                            .tint(Color.cadencePrimary)
                        }
                    }
                }
                .padding(14)
                .background(Color.cadenceSurface)
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(isBanned ? Color.red.opacity(0.65) : (isLockedNow ? Color.cadenceTertiary.opacity(0.6) : Color.cadenceOutline)))
                .cornerRadius(14)
            }
        }
    }

    private var proofModeCard: some View {
        let active = store.state.guardConfig.unlockProofMethod
        return VStack(alignment: .leading, spacing: 10) {
            Text("Accountability proof to unlock").font(.subheadline.bold())
            Text("You can't just tap \"Yes I did it\" — unlocking a blocked app requires real proof:")
                .font(.caption)
                .foregroundColor(.secondary)

            HStack(spacing: 8) {
                ForEach([ProofMethod.aiPhoto, .friendApproval, .photoReceipt]) { m in
                    let selected = active == m
                    Button(m.shortLabel) {
                        if (strictActive || anyActiveLock) && m.strictRank < active.strictRank {
                            openGuard()
                        } else {
                            store.updateProofPolicy(method: m)
                        }
                    }
                    .font(.caption.bold())
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(selected ? Color.cadencePrimary.opacity(0.24) : Color.cadenceSurfaceVariant)
                    .foregroundColor(selected ? Color.cadencePrimary : .primary)
                    .cornerRadius(10)
                }
            }

            Text("\(active.label): \(active.shortHint)")
                .font(.caption2)
                .foregroundColor(Color.cadencePrimary)

            Divider()

            Toggle(isOn: Binding(
                get: { store.state.guardConfig.notifyFriendsOnBreakPass },
                set: { wantOn in
                    if !wantOn && (strictActive || anyActiveLock) {
                        openGuard()
                    } else {
                        store.updateProofPolicy(notifyFriendsOnBreakPass: wantOn)
                    }
                }
            )) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Share break passes with friends").font(.caption.bold())
                    Text("Posts a heads-up in your Android & iPhone friends' feed if you peek before finishing")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }
            .tint(Color.cadencePrimary)
        }
        .padding(14)
        .background(Color.cadenceSurface)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.cadencePrimary.opacity(0.45)))
        .cornerRadius(14)
    }

    private var breakPassesCard: some View {
        let limit = store.state.guardConfig.dailyBreakPassLimit
        let mins = store.state.guardConfig.breakPassMinutes
        let left = store.remainingBreakPassesToday()
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Short break passes").font(.subheadline.bold())
                Spacer()
                Text("\(left)/\(limit) left").font(.caption.monospaced()).foregroundColor(Color.cadencePrimary)
            }
            HStack(spacing: 6) {
                ForEach([0, 1, 2, 3, 5], id: \.self) { count in
                    Button(count == 0 ? "Off" : "\(count)") {
                        if (strictActive || anyActiveLock) && count > limit {
                            openGuard()
                        } else {
                            store.updateBreakPassPolicy(dailyLimit: count)
                        }
                    }
                    .font(.caption.bold())
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                    .background(limit == count ? Color.cadencePrimary.opacity(0.24) : Color.cadenceSurfaceVariant)
                    .cornerRadius(8)
                }
            }
            if limit > 0 {
                HStack(spacing: 6) {
                    ForEach([3, 5, 10], id: \.self) { m in
                        Button("\(m)m") {
                            if (strictActive || anyActiveLock) && m > mins {
                                openGuard()
                            } else {
                                store.updateBreakPassPolicy(durationMinutes: m)
                            }
                        }
                        .font(.caption.bold())
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background(mins == m ? Color.cadencePrimary.opacity(0.24) : Color.cadenceSurfaceVariant)
                        .cornerRadius(8)
                    }
                }
            }
        }
        .padding(14)
        .background(Color.cadenceSurface)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.cadenceOutline))
        .cornerRadius(14)
    }

    private var strictModeCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Toggle(isOn: Binding(
                get: { strictActive },
                set: { wantOn in
                    if wantOn {
                        store.updateStrictMode(enabled: true)
                    } else {
                        openGuard(strictUnlock: true)
                    }
                }
            )) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Strict Mode Friction Guard").font(.subheadline.bold())
                    Text("Locks rules & Partner PIN behind cooldown (5-min claim window or resets), Partner PIN, or 10-min phrase")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }
            .tint(Color.cadencePrimary)

            if strictActive {
                Text("Partner PIN: •••• (hidden while Strict Mode is active)")
                    .font(.caption.monospaced())
                    .foregroundColor(.secondary)
            } else {
                HStack {
                    Text("Partner PIN: \(store.state.guardConfig.partnerPin)")
                        .font(.subheadline.monospaced().bold())
                        .foregroundColor(Color.cadencePrimary)
                    Spacer()
                    Button("New PIN") { store.regeneratePartnerPin() }
                        .font(.caption)
                        .buttonStyle(.bordered)
                }
                TextField("Accountability partner name (optional)", text: $partnerNameDraft)
                    .textFieldStyle(.roundedBorder)
                    .onChange(of: partnerNameDraft) { val in
                        store.updateStrictMode(enabled: strictActive, partnerName: val)
                    }
            }

            Button("Test friction guard screen") {
                openGuard(strictUnlock: false)
            }
            .buttonStyle(.bordered)
            .frame(maxWidth: .infinity)
        }
        .padding(14)
        .background(Color.cadenceSurfaceVariant)
        .cornerRadius(14)
    }

    private var iosUninstallFrictionCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Block impulsive app deletion on iPhone").font(.subheadline.bold())
            Text("On iOS, built-in Screen Time gives true OS-level uninstall protection: go to Settings → Screen Time → Content & Privacy Restrictions → iTunes & App Store Purchases → Deleting Apps → Don't Allow (and have a friend set the 4-digit Screen Time passcode!).")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.cadenceSurface)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.cadenceOutline))
        .cornerRadius(14)
    }

    private func linkedHabitPickerSheet(rule: AppBlockRule) -> some View {
        let ruleLocked = store.isAppRuleActivelyLocked(rule.appKey)
        return NavigationStack {
            List {
                if ruleLocked {
                    Text("\(rule.appName) is currently locked — you can't swap it to a habit already completed today.")
                        .font(.caption)
                        .foregroundColor(Color.cadenceTertiary)
                }
                ForEach(store.state.habits) { h in
                    let alreadyDone = store.isCompleted(h.id)
                    let blockedSwap = ruleLocked && alreadyDone && h.id != rule.requiredHabitId
                    Button {
                        if !blockedSwap {
                            _ = store.setAppBlockHabit(appKey: rule.appKey, habitId: h.id)
                            habitPickerRule = nil
                        }
                    } label: {
                        HStack {
                            Text(blockedSwap ? "\(h.name) (already done)" : h.name)
                            Spacer()
                            if h.id == rule.requiredHabitId {
                                Image(systemName: "checkmark").foregroundColor(Color.cadencePrimary)
                            }
                        }
                    }
                    .disabled(blockedSwap)
                }
            }
            .navigationTitle("Unlock \(rule.appName) after")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { habitPickerRule = nil } }
            }
        }
    }
}

struct ShortcutsSetupGuideSheet: View {
    @EnvironmentObject var store: CadenceStore
    @Environment(\.dismiss) private var dismiss
    @State private var copiedApp: String? = nil

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Auto-block Instagram & TikTok on iPhone in 4 steps:")
                        .font(.headline)

                    stepRow(1, "Open Apple's built-in Shortcuts app and tap the Automation tab.")
                    stepRow(2, "Tap + → App → choose Instagram (or TikTok/YouTube) → select 'Is Opened' → pick 'Run Immediately' → Next.")
                    stepRow(3, "Tap 'New Blank Automation' → Add Action → search 'Open URLs'.")
                    stepRow(4, "Paste the Cadence URL below (e.g. cadence://block?app=instagram) and tap Done!")

                    Divider()
                    Text("Tap to copy an app's automation URL:").font(.subheadline.bold())

                    ForEach(store.state.appBlocks) { rule in
                        HStack {
                            VStack(alignment: .leading) {
                                Text(rule.appName).font(.subheadline.bold())
                                Text(rule.shortcutDeepLink).font(.caption.monospaced()).foregroundColor(Color.cadencePrimary)
                            }
                            Spacer()
                            Button(copiedApp == rule.appKey ? "Copied ✓" : "Copy") {
                                UIPasteboard.general.string = rule.shortcutDeepLink
                                copiedApp = rule.appKey
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(Color.cadencePrimary)
                        }
                        .padding(10)
                        .background(Color.cadenceSurface)
                        .cornerRadius(10)
                    }
                }
                .padding(16)
            }
            .background(Color.cadenceBg)
            .navigationTitle("iOS Shortcuts Blocker")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }

    private func stepRow(_ num: Int, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text("\(num)")
                .font(.caption.bold())
                .frame(width: 24, height: 24)
                .background(Color.cadencePrimary)
                .foregroundColor(.black)
                .clipShape(Circle())
            Text(text).font(.subheadline)
        }
    }
}
