import SwiftUI
import UIKit

struct TodayView: View {
    @EnvironmentObject var store: CadenceStore
    var onJumpToShield: () -> Void

    @State private var selectedDate = Date()
    @State private var selectedBucket: TimeBucket? = nil
    @State private var showAddSheet = false
    @State private var editingHabit: Habit? = nil
    @State private var detailHabit: Habit? = nil
    @State private var proofTargetHabit: Habit? = nil
    @State private var lockedActionHabit: Habit? = nil

    private var todayIso: String { CadenceDate.iso() }
    private var selectedDateIso: String { CadenceDate.iso(selectedDate) }
    private var isViewingToday: Bool { selectedDateIso == todayIso }

    private var scheduledForDay: [Habit] {
        store.state.habits.filter { !$0.isHidden && CadenceAnalytics.isScheduledOn(habit: $0, date: selectedDate) }
    }

    private var filteredHabits: [Habit] {
        guard let selectedBucket else { return scheduledForDay }
        return scheduledForDay.filter { $0.bucket == selectedBucket }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Color.cadenceBg.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 14) {
                        headerRow
                        sevenDayStrip
                        if !scheduledForDay.isEmpty { dailyProgressCard }
                        statStrip
                        if !store.state.habits.isEmpty { bucketFilterRow }

                        if filteredHabits.isEmpty {
                            emptyStateCard
                        } else {
                            ForEach(filteredHabits) { habit in
                                habitRowCard(habit)
                            }
                        }
                    }
                    .padding(16)
                }
            }
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        showAddSheet = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title3)
                            .foregroundColor(Color.cadencePrimary)
                    }
                }
            }
            .task(id: store.state.activeTimer?.habitId) {
                while store.state.activeTimer != nil && !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: 1_000_000_000)
                    store.syncRunningTimerTick()
                }
            }
            .sheet(isPresented: $showAddSheet) {
                HabitEditorSheet(existing: nil)
                    .environmentObject(store)
            }
            .sheet(item: $editingHabit) { h in
                HabitEditorSheet(existing: h)
                    .environmentObject(store)
            }
            .sheet(item: $detailHabit) { h in
                HabitDetailSheet(habit: h, dateIso: selectedDateIso) {
                    detailHabit = nil
                    if store.isHabitActivelyLocked(h.id) {
                        lockedActionHabit = h
                    } else {
                        editingHabit = h
                    }
                } onDelete: {
                    detailHabit = nil
                    attemptDelete(h)
                }
                .environmentObject(store)
            }
            .sheet(item: $proofTargetHabit) { h in
                NavigationStack {
                    ScrollView {
                        ProofVerificationView(
                            habit: h,
                            targetAppLabel: store.lockedAppNamesForHabit(h.id).joined(separator: ", "),
                            onVerified: { proofTargetHabit = nil },
                            onCancel: { proofTargetHabit = nil }
                        )
                        .padding(16)
                    }
                    .background(Color.cadenceBg)
                    .navigationTitle("Accountability proof")
                    .navigationBarTitleDisplayMode(.inline)
                }
                .environmentObject(store)
            }
            .alert(item: $lockedActionHabit) { h in
                let apps = store.lockedAppNamesForHabit(h.id).joined(separator: ", ")
                return Alert(
                    title: Text("Locked while \(apps.isEmpty ? "apps are" : "\(apps) is") blocked"),
                    message: Text("You can't delete or edit \"\(h.name)\" while it's actively locking \(apps.isEmpty ? "your apps" : apps). Prove it first — or use the Friction Guard to fix a setup typo."),
                    primaryButton: .default(Text("Prove I finished it")) {
                        proofTargetHabit = h
                    },
                    secondaryButton: .destructive(Text("Friction Guard")) {
                        store.guardIsStrictUnlock = false
                        store.showLockOverrideGuard = true
                    }
                )
            }
        }
    }

    private var headerRow: some View {
        let rank = RankSystem.tierForXp(store.state.xp)
        return HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 2) {
                Text(isViewingToday ? CadenceDate.shortDayLabel(selectedDate) : "Retroactive · \(CadenceDate.shortDayLabel(selectedDate))")
                    .font(.caption)
                    .foregroundColor(isViewingToday ? .secondary : Color.cadenceTertiary)
                Text(isViewingToday ? "Today" : "Log")
                    .font(.largeTitle.bold())
            }
            Spacer()
            if !isViewingToday {
                Button("Today") { selectedDate = Date() }
                    .font(.caption.bold())
            } else {
                Text("\(rank.name) · \(store.state.xp) XP")
                    .font(.caption.monospaced().bold())
                    .foregroundColor(rank.color)
            }
        }
    }

    private var sevenDayStrip: some View {
        HStack(spacing: 6) {
            ForEach((0...6).reversed(), id: \.self) { daysAgo in
                let d = CadenceDate.addingDays(-daysAgo)
                let iso = CadenceDate.iso(d)
                let selected = iso == selectedDateIso
                let dayDone = store.state.habits.filter { store.isCompleted($0.id, dateIso: iso) }.count
                Button {
                    selectedDate = d
                } label: {
                    VStack(spacing: 3) {
                        Text(CadenceDate.narrowWeekday(d)).font(.caption2)
                        Text("\(Calendar.current.component(.day, from: d))").font(.caption.monospaced().bold())
                        Circle()
                            .fill(dayDone > 0 ? (selected ? Color.black : Color.cadencePrimary) : Color.clear)
                            .frame(width: 5, height: 5)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(selected ? Color.cadencePrimary : Color.cadenceSurface)
                    .foregroundColor(selected ? .black : .primary)
                    .cornerRadius(10)
                }
            }
        }
    }

    private var dailyProgressCard: some View {
        let doneCount = scheduledForDay.filter { store.isCompleted($0.id, dateIso: selectedDateIso) }.count
        let remaining = scheduledForDay.count - doneCount
        let progress = Double(doneCount) / Double(max(1, scheduledForDay.count))
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(remaining == 0 ? "All done" : "\(remaining) left").font(.title3.bold())
                Spacer()
                Text("\(doneCount)/\(scheduledForDay.count)").font(.subheadline.monospaced()).foregroundColor(.secondary)
            }
            ProgressView(value: progress).tint(Color.cadencePrimary)
        }
        .padding(14)
        .background(Color.cadenceSurface)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.cadenceOutline))
        .cornerRadius(14)
    }

    private var statStrip: some View {
        let doneCount = scheduledForDay.filter { store.isCompleted($0.id, dateIso: selectedDateIso) }.count
        let score = CadenceAnalytics.compute30DayConsistency(state: store.state)
        let lockedCount = store.state.appBlocks.filter { $0.enabled && store.activeBlockReason(for: $0) != nil }.count
        let anyEnabled = store.state.appBlocks.contains { $0.enabled }
        return HStack(spacing: 10) {
            miniStat("Done", "\(doneCount)/\(scheduledForDay.count)", highlight: false)
            miniStat("30d Score", store.state.checkIns.isEmpty ? "—" : "\(score)%", highlight: !store.state.checkIns.isEmpty)
            Button(action: onJumpToShield) {
                miniStat("Shield", lockedCount > 0 ? "\(lockedCount) locked" : (anyEnabled ? "Open" : "Optional"), highlight: lockedCount > 0)
            }
            .foregroundColor(.primary)
        }
    }

    private func miniStat(_ label: String, _ value: String, highlight: Bool) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.caption2).foregroundColor(.secondary)
            Text(value).font(.subheadline.monospaced().bold())
                .foregroundColor(highlight ? Color.cadencePrimary : .primary)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.cadenceSurface)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.cadenceOutline))
        .cornerRadius(12)
    }

    private var bucketFilterRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                filterPill("All", selected: selectedBucket == nil) { selectedBucket = nil }
                ForEach([TimeBucket.morning, .afternoon, .evening]) { b in
                    filterPill(b.label, selected: selectedBucket == b) {
                        selectedBucket = (selectedBucket == b ? nil : b)
                    }
                }
            }
        }
    }

    private func filterPill(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .font(.caption.weight(.medium))
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(selected ? Color.cadencePrimary.opacity(0.24) : Color.cadenceSurface)
            .foregroundColor(selected ? Color.cadencePrimary : .primary)
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(selected ? Color.cadencePrimary : Color.cadenceOutline))
            .cornerRadius(18)
    }

    private var emptyStateCard: some View {
        VStack(spacing: 10) {
            Text(store.state.habits.isEmpty ? "Build your daily list" : "Nothing scheduled here")
                .font(.headline)
            Text("Create any custom habit — Yes/No, Count, Timer, Quit, or Daily Cap — or pick a starter pack.")
                .font(.caption)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
            Button {
                showAddSheet = true
            } label: {
                Label("Create habit", systemImage: "plus")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
            }
            .buttonStyle(.borderedProminent)
            .tint(Color.cadencePrimary)
        }
        .padding(20)
        .background(Color.cadenceSurface)
        .cornerRadius(16)
    }

    private func habitRowCard(_ habit: Habit) -> some View {
        let entry = store.state.checkIns[store.keyFor(habit.id, dateIso: selectedDateIso)]
        let isDone = entry?.status == .completed
        let isTiming = store.state.activeTimer?.habitId == habit.id && store.state.activeTimer?.dateIso == selectedDateIso
        let streak = CadenceAnalytics.computeHabitStreak(habit, state: store.state)
        let unlocksApps = isViewingToday && !isDone ? store.lockedAppNamesForHabit(habit.id) : []
        let needsProof = store.requiresProofToComplete(habit.id, dateIso: selectedDateIso)

        return HStack(spacing: 12) {
            if habit.type == .binary {
                Button {
                    if needsProof {
                        proofTargetHabit = habit
                    } else {
                        store.toggleBinaryHabit(habit.id, dateIso: selectedDateIso)
                    }
                } label: {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(isDone ? Color.cadencePrimary : Color.cadenceSurfaceVariant)
                        .frame(width: 36, height: 36)
                        .overlay {
                            if isDone { Image(systemName: "checkmark").foregroundColor(.black).bold() }
                        }
                }
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(habit.name)
                    .font(.subheadline.weight(.semibold))
                    .strikethrough(isDone && habit.type != .quitAbstain && habit.type != .quitCap)
                    .foregroundColor(isDone ? .secondary : .primary)
                    .lineLimit(2)

                HStack(spacing: 8) {
                    Label("\(streak)d", systemImage: "flame.fill").font(.caption2.monospaced()).foregroundColor(.secondary)
                    Text(habit.bucket.label).font(.caption2).foregroundColor(.secondary)
                }

                if habit.cloudSharedHabitId != nil {
                    Label("Shared with friends", systemImage: "person.2.fill")
                        .font(.caption2)
                        .foregroundColor(Color.cadencePrimary)
                }

                if !unlocksApps.isEmpty {
                    Label("Proof required · unlocks \(unlocksApps.joined(separator: ", "))", systemImage: "lock.fill")
                        .font(.caption2)
                        .foregroundColor(Color.cadenceTertiary)
                } else if isDone, let status = entry?.proofStatus, status != .none {
                    Label(status.label, systemImage: "checkmark.seal.fill")
                        .font(.caption2)
                        .foregroundColor(Color.cadencePrimary)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { detailHabit = habit }

            Spacer()

            habitTrailingControl(habit: habit, entry: entry, isDone: isDone, isTiming: isTiming, needsProof: needsProof)

            Menu {
                Button("Details & proof receipt") { detailHabit = habit }
                Button("Edit") {
                    if store.isHabitActivelyLocked(habit.id) {
                        lockedActionHabit = habit
                    } else {
                        editingHabit = habit
                    }
                }
                Button("Delete", role: .destructive) { attemptDelete(habit) }
            } label: {
                Image(systemName: "ellipsis")
                    .foregroundColor(.secondary)
                    .padding(6)
            }
        }
        .padding(14)
        .background(Color.cadenceSurface)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(isDone ? Color.cadencePrimary.opacity(0.6) : Color.cadenceOutline))
        .cornerRadius(14)
    }

    @ViewBuilder
    private func habitTrailingControl(habit: Habit, entry: CheckIn?, isDone: Bool, isTiming: Bool, needsProof: Bool) -> some View {
        let val = entry?.value ?? 0
        switch habit.type {
        case .binary:
            EmptyView()
        case .quantitative, .quitCap:
            HStack(spacing: 6) {
                Button { store.stepQuantitative(habit.id, delta: -1, dateIso: selectedDateIso) } label: {
                    Image(systemName: "minus.circle")
                }
                Text("\(val)/\(habit.target)").font(.caption.monospaced().bold())
                Button {
                    let wouldComplete = habit.type == .quantitative && (val + 1) >= habit.target
                    if wouldComplete && needsProof {
                        proofTargetHabit = habit
                    } else {
                        store.stepQuantitative(habit.id, delta: 1, dateIso: selectedDateIso)
                    }
                } label: {
                    Image(systemName: "plus.circle.fill").foregroundColor(Color.cadencePrimary)
                }
            }
        case .timed:
            let rem = max(0, habit.target * 60 - (entry?.elapsedSeconds ?? 0))
            HStack(spacing: 6) {
                Text(isDone ? "Done" : String(format: "%02d:%02d", rem / 60, rem % 60))
                    .font(.caption.monospaced())
                    .foregroundColor(isTiming || isDone ? Color.cadencePrimary : .primary)
                if !isDone {
                    Button {
                        store.toggleTimerSession(habit.id, dateIso: selectedDateIso)
                    } label: {
                        Image(systemName: isTiming ? "pause.circle.fill" : "play.circle.fill")
                            .font(.title3)
                            .foregroundColor(Color.cadencePrimary)
                    }
                    Button(needsProof ? "Prove" : "Done") {
                        if needsProof { proofTargetHabit = habit } else { store.toggleBinaryHabit(habit.id, dateIso: selectedDateIso) }
                    }
                    .font(.caption.bold())
                }
            }
        case .quitAbstain:
            HStack(spacing: 6) {
                Button(isDone ? "Clean ✓" : "Clean") {
                    if needsProof { proofTargetHabit = habit } else { store.toggleBinaryHabit(habit.id, dateIso: selectedDateIso) }
                }
                .font(.caption2.bold())
                .buttonStyle(.bordered)
                Button("Slip") { store.logQuitSlip(habit.id, dateIso: selectedDateIso) }
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
        }
    }

    private func attemptDelete(_ habit: Habit) {
        if store.isHabitActivelyLocked(habit.id) {
            lockedActionHabit = habit
        } else {
            store.deleteHabit(habit.id)
        }
    }
}

struct HabitEditorSheet: View {
    @EnvironmentObject var store: CadenceStore
    @Environment(\.dismiss) private var dismiss
    let existing: Habit?

    @State private var mode = 0
    @State private var name = ""
    @State private var type: GoalType = .binary
    @State private var target = 10
    @State private var unit = "min"
    @State private var bucket: TimeBucket = .morning
    @State private var schedule: ScheduleKind = .daily
    @State private var availableFriends: [CloudFriendItem] = []
    @State private var selectedFriendIds: Set<String> = []
    @State private var saving = false

    var body: some View {
        NavigationStack {
            Form {
                if existing == nil {
                    Picker("Mode", selection: $mode) {
                        Text("Custom").tag(0)
                        Text("Starter Packs").tag(1)
                    }
                    .pickerStyle(.segmented)
                }

                if mode == 1 && existing == nil {
                    ForEach(CadenceStore.starterPacks) { pack in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(pack.title).font(.headline)
                            Text(pack.subtitle).font(.caption).foregroundColor(.secondary)
                            Button("Add \(pack.habits.count) habits") {
                                store.applyStarterPack(pack.id)
                                dismiss()
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(Color.cadencePrimary)
                        }
                        .padding(.vertical, 4)
                    }
                } else {
                    Section("Habit") {
                        TextField("Habit name (max \(MAX_HABIT_NAME_LENGTH) chars)", text: $name)
                        Picker("Type", selection: $type) {
                            ForEach(GoalType.allCases) { g in Text(g.shortLabel).tag(g) }
                        }
                        if type == .quantitative || type == .timed || type == .quitCap {
                            Stepper("Target: \(target)", value: $target, in: 1...240)
                            TextField("Unit (e.g. min, pages, glasses)", text: $unit)
                        }
                        Picker("Time of day", selection: $bucket) {
                            ForEach(TimeBucket.allCases) { b in Text(b.label).tag(b) }
                        }
                        Picker("Schedule", selection: $schedule) {
                            ForEach(ScheduleKind.allCases) { s in Text(s.label).tag(s) }
                        }
                    }

                    if existing == nil && !availableFriends.isEmpty {
                        Section {
                            ForEach(availableFriends) { f in
                                let picked = selectedFriendIds.contains(f.userId)
                                Button {
                                    if picked { selectedFriendIds.remove(f.userId) } else { selectedFriendIds.insert(f.userId) }
                                } label: {
                                    HStack {
                                        VStack(alignment: .leading) {
                                            Text(f.displayName).foregroundColor(.primary)
                                            Text(f.username).font(.caption2).foregroundColor(.secondary)
                                        }
                                        Spacer()
                                        Image(systemName: picked ? "checkmark.circle.fill" : "circle")
                                            .foregroundColor(picked ? Color.cadencePrimary : .secondary)
                                    }
                                }
                            }
                        } header: {
                            Text("Do with friends (optional)")
                        } footer: {
                            Text("Pick friends to start this together — you can add more people anytime later in Friends → Shared. App blocking is not required.")
                        }
                    }
                }
            }
            .navigationTitle(existing == nil ? "Add habit" : "Edit habit")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                if mode == 0 {
                    ToolbarItem(placement: .confirmationAction) {
                        Button(saving ? "Saving..." : "Save") {
                            let clean = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(MAX_HABIT_NAME_LENGTH))
                            guard !clean.isEmpty else { return }
                            if var ex = existing {
                                ex.name = clean
                                ex.type = type
                                ex.target = type == .binary ? 1 : (type == .quitAbstain ? 0 : target)
                                ex.unit = unit
                                ex.bucket = bucket
                                ex.schedule = schedule
                                store.updateHabit(ex)
                                dismiss()
                            } else {
                                let created = store.addHabit(name: clean, type: type, target: target, unit: unit, bucket: bucket, schedule: schedule)
                                let friendIds = Array(selectedFriendIds)
                                let token = store.state.cloud.token
                                if !friendIds.isEmpty && !token.isEmpty {
                                    saving = true
                                    Task {
                                        if let res = try? await CadenceCloudApi.createSharedHabit(
                                            token: token,
                                            name: created.name,
                                            goalType: created.type.rawValue,
                                            target: created.target,
                                            unit: created.unit,
                                            bucket: created.bucket.rawValue,
                                            schedule: created.schedule.rawValue,
                                            friendUserIds: friendIds
                                        ), res.sharedHabitId > 0 {
                                            store.linkHabitToSharedCloud(habitId: created.id, sharedHabitId: res.sharedHabitId)
                                        }
                                        saving = false
                                        dismiss()
                                    }
                                } else {
                                    dismiss()
                                }
                            }
                        }
                        .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || saving)
                    }
                }
            }
            .task {
                if existing == nil && !store.state.cloud.token.isEmpty {
                    if let payload = try? await CadenceCloudApi.fetchFriends(token: store.state.cloud.token) {
                        availableFriends = payload.friends
                    }
                }
            }
            .onAppear {
                if let ex = existing {
                    name = ex.name
                    type = ex.type
                    target = ex.target
                    unit = ex.unit
                    bucket = ex.bucket
                    schedule = ex.schedule
                }
            }
        }
    }
}

struct HabitDetailSheet: View {
    @EnvironmentObject var store: CadenceStore
    @Environment(\.dismiss) private var dismiss
    let habit: Habit
    let dateIso: String
    var onEdit: () -> Void
    var onDelete: () -> Void

    @State private var note = ""

    private var entry: CheckIn? {
        store.state.checkIns[store.keyFor(habit.id, dateIso: dateIso)]
    }

    var body: some View {
        NavigationStack {
            Form {
                if let entry, entry.proofStatus != .none {
                    Section("Verified proof receipt") {
                        Label(entry.proofStatus.label, systemImage: "checkmark.seal.fill")
                            .foregroundColor(Color.cadencePrimary)
                        if let v = entry.proofVerdict { Text(v).font(.caption) }
                        if let url = store.proofPhotoURL(fileName: entry.proofPhotoFileName),
                           let data = try? Data(contentsOf: url),
                           let img = UIImage(data: data) {
                            Image(uiImage: img)
                                .resizable()
                                .scaledToFill()
                                .frame(height: 160)
                                .clipped()
                                .cornerRadius(10)
                        }
                    }
                }

                Section("Check-in note") {
                    TextField("What helped or got in the way?", text: $note)
                    Button("Save note") {
                        store.updateCheckInMeta(habit.id, dateIso: dateIso, mood: entry?.mood, note: note)
                        dismiss()
                    }
                }

                Section("Actions") {
                    Button("Edit habit", action: onEdit)
                    if store.state.freezeShields > 0 && entry?.status != .completed && entry?.status != .frozen {
                        Button("Use Freeze Shield (\(store.state.freezeShields) left)") {
                            _ = store.applyFreezeShield(habit.id, dateIso: dateIso)
                            dismiss()
                        }
                    }
                    Button("Delete habit", role: .destructive, action: onDelete)
                }
            }
            .navigationTitle(habit.name)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
            }
            .onAppear { note = entry?.note ?? "" }
        }
    }
}
