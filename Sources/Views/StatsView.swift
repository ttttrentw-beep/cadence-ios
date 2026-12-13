import SwiftUI

struct StatsView: View {
    @EnvironmentObject var store: CadenceStore
    @State private var showResetConfirm = false

    var body: some View {
        NavigationStack {
            ZStack {
                Color.cadenceBg.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 14) {
                        consistencyHero
                        screenTimeCard
                        heatmapCard
                        settingsCard
                    }
                    .padding(16)
                }
            }
            .navigationTitle("Stats")
            .alert("Reset all local data?", isPresented: $showResetConfirm) {
                Button("Reset everything", role: .destructive) { store.resetAllData() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Clears local habits, check-ins, and quiz setup so you can start fresh.")
            }
        }
    }

    private var consistencyHero: some View {
        let score = CadenceAnalytics.compute30DayConsistency(state: store.state)
        let tier = RankSystem.tierForXp(store.state.xp)
        let totalDone = store.state.checkIns.values.filter { $0.status == .completed }.count
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("30-day consistency").font(.subheadline.bold())
                Spacer()
                Text(tier.name).font(.caption.monospaced().bold()).foregroundColor(tier.color)
            }
            Text(store.state.checkIns.isEmpty ? "—" : "\(score)%")
                .font(.system(size: 40, weight: .bold, design: .monospaced))
                .foregroundColor(Color.cadencePrimary)
            Text("\(totalDone) verified check-ins · \(store.state.xp) total XP · \(store.state.freezeShields) Freeze Shields")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.cadenceSurface)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.cadenceOutline))
        .cornerRadius(14)
    }

    private var screenTimeCard: some View {
        let ob = store.state.onboarding
        let yearsOnPhone = CadenceAnalytics.lifeYearsOnPhone(age: ob.age, hoursPerDay: ob.actualHoursPerDay)
        let yearsSaved = CadenceAnalytics.lifeYearsSaved(age: ob.age, hoursPerDay: ob.actualHoursPerDay)
        return VStack(alignment: .leading, spacing: 8) {
            Text("Screen-time impact").font(.subheadline.bold())
            Text(String(format: "%.1f hrs/day → %.1f years of remaining life (goal: save %.1f years)", ob.actualHoursPerDay, yearsOnPhone, yearsSaved))
                .font(.caption)
                .foregroundColor(.secondary)
            Button("Replay screen-time quiz") {
                if store.hasAnyActiveAppLock() || store.state.guardConfig.strictModeEnabled {
                    store.guardIsStrictUnlock = store.state.guardConfig.strictModeEnabled
                    store.showLockOverrideGuard = true
                } else {
                    store.replayOnboarding()
                }
            }
            .buttonStyle(.bordered)
            .frame(maxWidth: .infinity)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.cadenceSurface)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.cadenceOutline))
        .cornerRadius(14)
    }

    private var heatmapCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Last 28 days").font(.subheadline.bold())
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7), spacing: 6) {
                ForEach((0..<28).reversed(), id: \.self) { daysAgo in
                    let d = CadenceDate.iso(CadenceDate.addingDays(-daysAgo))
                    let done = store.state.habits.filter { store.isCompleted($0.id, dateIso: d) }.count
                    let ratio = store.state.habits.isEmpty ? 0.0 : Double(done) / Double(store.state.habits.count)
                    RoundedRectangle(cornerRadius: 6)
                        .fill(ratio > 0 ? Color.cadencePrimary.opacity(max(0.3, ratio)) : Color.cadenceSurfaceVariant)
                        .frame(height: 24)
                }
            }
        }
        .padding(16)
        .background(Color.cadenceSurface)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.cadenceOutline))
        .cornerRadius(14)
    }

    private var settingsCard: some View {
        VStack(spacing: 12) {
            Toggle("Auto-use Freeze Shields (\(store.state.freezeShields) left)", isOn: Binding(
                get: { store.state.autoUseFreezeShield },
                set: { _ in store.toggleAutoFreezeShield() }
            ))
            .tint(Color.cadencePrimary)

            Toggle("Vacation mode", isOn: Binding(
                get: { store.state.vacationMode },
                set: { _ in store.toggleVacationMode() }
            ))
            .tint(Color.cadencePrimary)

            Divider()

            ShareLink(item: store.exportJsonBackup(), subject: Text("Cadence Backup (JSON)")) {
                Label("Export JSON backup", systemImage: "square.and.arrow.up")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)

            Button("Reset all local data", role: .destructive) {
                if store.hasAnyActiveAppLock() || store.state.guardConfig.strictModeEnabled {
                    store.guardIsStrictUnlock = store.state.guardConfig.strictModeEnabled
                    store.showLockOverrideGuard = true
                } else {
                    showResetConfirm = true
                }
            }
            .font(.caption)
        }
        .padding(16)
        .background(Color.cadenceSurface)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.cadenceOutline))
        .cornerRadius(14)
    }
}
