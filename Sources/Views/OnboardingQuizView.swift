import SwiftUI

struct OnboardingQuizView: View {
    @EnvironmentObject var store: CadenceStore

    @State private var step = 0 // 0=Guess, 1=Real Screen Time, 2=Shock Reveal, 3=Habits & Apps, 4=Live @username
    @State private var age: Double = 22
    @State private var guessedHours: Double = 3.0
    @State private var actualHours: Double = 5.2
    @State private var selectedStarterIds: Set<String> = ["h-workout", "h-read"]
    @State private var customHabits: [Habit] = []
    @State private var newHabitName = ""
    @State private var selectedAppKeys: Set<String> = []

    // Step 4: Live @username
    @State private var displayName = ""
    @State private var usernameInput = ""
    @State private var usernameStatus: String? = nil
    @State private var usernameAvailable = false
    @State private var registering = false
    @State private var registerError: String? = nil

    var body: some View {
        NavigationStack {
            ZStack {
                Color.cadenceBg.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 20) {
                        HStack {
                            ProgressView(value: Double(step + 1), total: 5.0)
                                .tint(Color.cadencePrimary)
                            Button("Skip") {
                                store.skipOnboarding()
                            }
                            .font(.caption)
                            .foregroundColor(.secondary)
                        }

                        switch step {
                        case 0: guessStep
                        case 1: actualScreenTimeStep
                        case 2: shockRevealStep
                        case 3: habitsAndAppsStep
                        default: usernameStep
                        }
                    }
                    .padding(20)
                }
            }
        }
    }

    private var guessStep: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Quick reality check")
                .font(.caption.bold())
                .foregroundColor(Color.cadencePrimary)
            Text("How many hours a day do you think you spend on your phone?")
                .font(.title2.bold())
            VStack(spacing: 10) {
                Text(String(format: "%.1f hrs / day", guessedHours))
                    .font(.system(size: 38, weight: .bold, design: .monospaced))
                    .foregroundColor(Color.cadencePrimary)
                Slider(value: $guessedHours, in: 0.5...12.0, step: 0.5)
                    .tint(Color.cadencePrimary)
            }
            .padding()
            .background(Color.cadenceSurface)
            .cornerRadius(16)

            VStack(alignment: .leading, spacing: 8) {
                Text("Your age: \(Int(age))")
                    .font(.subheadline.bold())
                Slider(value: $age, in: 13...70, step: 1)
                    .tint(Color.cadencePrimary)
            }
            .padding()
            .background(Color.cadenceSurface)
            .cornerRadius(16)

            Button {
                withAnimation { step = 1 }
            } label: {
                Text("Continue")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .fontWeight(.semibold)
            }
            .buttonStyle(.borderedProminent)
            .tint(Color.cadencePrimary)
        }
    }

    private var actualScreenTimeStep: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Check iPhone Screen Time")
                .font(.caption.bold())
                .foregroundColor(Color.cadenceTertiary)
            Text("Check Settings → Screen Time and enter your real daily average")
                .font(.title2.bold())
            Text("Apple keeps Screen Time private from third-party sideloaded apps, so peek at your real 7-day average in iPhone Settings and dial it in honestly:")
                .font(.subheadline)
                .foregroundColor(.secondary)

            VStack(spacing: 10) {
                Text(String(format: "%.1f hrs / day actual", actualHours))
                    .font(.system(size: 34, weight: .bold, design: .monospaced))
                    .foregroundColor(Color.cadenceTertiary)
                Slider(value: $actualHours, in: 0.5...14.0, step: 0.5)
                    .tint(Color.cadenceTertiary)
            }
            .padding()
            .background(Color.cadenceSurface)
            .cornerRadius(16)

            Button {
                withAnimation { step = 2 }
            } label: {
                Text("See my real phone impact")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .fontWeight(.semibold)
            }
            .buttonStyle(.borderedProminent)
            .tint(Color.cadencePrimary)
        }
    }

    private var shockRevealStep: some View {
        let yearsOnPhone = CadenceAnalytics.lifeYearsOnPhone(age: Int(age), hoursPerDay: actualHours)
        let yearsSaved = CadenceAnalytics.lifeYearsSaved(age: Int(age), hoursPerDay: actualHours)
        let diff = actualHours - guessedHours

        return VStack(spacing: 18) {
            Text("YOUR REAL PHONE COST")
                .font(.caption.bold())
                .foregroundColor(Color.cadenceTertiary)

            Text(String(format: "%.1f years", yearsOnPhone))
                .font(.system(size: 48, weight: .heavy, design: .monospaced))
                .foregroundColor(Color.cadenceTertiary)

            Text("of your remaining life spent staring at your phone")
                .font(.headline)
                .multilineTextAlignment(.center)

            HStack(spacing: 12) {
                VStack(spacing: 4) {
                    Text("You guessed").font(.caption).foregroundColor(.secondary)
                    Text(String(format: "%.1fh/d", guessedHours)).font(.title3.monospaced().bold())
                }
                .frame(maxWidth: .infinity)
                .padding()
                .background(Color.cadenceSurface)
                .cornerRadius(14)

                VStack(spacing: 4) {
                    Text("Actual").font(.caption).foregroundColor(.secondary)
                    Text(String(format: "%.1fh/d", actualHours))
                        .font(.title3.monospaced().bold())
                        .foregroundColor(diff > 0 ? Color.cadenceTertiary : Color.cadencePrimary)
                }
                .frame(maxWidth: .infinity)
                .padding()
                .background(Color.cadenceSurface)
                .cornerRadius(14)
            }

            VStack(spacing: 6) {
                Text("Cadence can help you save")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                Text(String(format: "%.1f years of your life", yearsSaved))
                    .font(.title2.bold())
                    .foregroundColor(Color.cadencePrimary)
                Text("by building daily streaks solo or with friends — and optionally pausing distracting apps until your habit is proved.")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding()
            .frame(maxWidth: .infinity)
            .background(Color.cadenceSurfaceVariant)
            .cornerRadius(16)

            Button {
                withAnimation { step = 3 }
            } label: {
                Text("Build my habits")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .fontWeight(.semibold)
            }
            .buttonStyle(.borderedProminent)
            .tint(Color.cadencePrimary)
        }
    }

    private var habitsAndAppsStep: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Pick or create your first habits")
                .font(.title2.bold())
            Text("Add any custom habit you want, pick starters below, or skip for now.")
                .font(.caption)
                .foregroundColor(.secondary)

            HStack {
                TextField("Create your own habit...", text: $newHabitName)
                    .textFieldStyle(.roundedBorder)
                Button("Add") {
                    let clean = String(newHabitName.trimmingCharacters(in: .whitespacesAndNewlines).prefix(MAX_HABIT_NAME_LENGTH))
                    guard !clean.isEmpty else { return }
                    customHabits.insert(Habit(id: "custom-\(UUID().uuidString.prefix(8))", name: clean), at: 0)
                    newHabitName = ""
                }
                .buttonStyle(.borderedProminent)
                .tint(Color.cadencePrimary)
                .disabled(newHabitName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }

            ForEach(customHabits) { h in
                HStack {
                    Image(systemName: "checkmark.circle.fill").foregroundColor(Color.cadencePrimary)
                    Text(h.name).font(.subheadline.weight(.medium))
                    Spacer()
                    Button {
                        customHabits.removeAll(where: { $0.id == h.id })
                    } label: {
                        Image(systemName: "xmark.circle").foregroundColor(.secondary)
                    }
                }
                .padding(10)
                .background(Color.cadenceSurface)
                .cornerRadius(10)
            }

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                ForEach(CadenceStore.starterCatalog) { h in
                    let selected = selectedStarterIds.contains(h.id)
                    Button {
                        if selected { selectedStarterIds.remove(h.id) } else { selectedStarterIds.insert(h.id) }
                    } label: {
                        HStack {
                            Text(h.name)
                                .font(.caption.weight(.medium))
                                .lineLimit(1)
                            Spacer()
                            if selected { Image(systemName: "checkmark").font(.caption2) }
                        }
                        .padding(10)
                        .frame(maxWidth: .infinity)
                        .background(selected ? Color.cadencePrimary.opacity(0.22) : Color.cadenceSurface)
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(selected ? Color.cadencePrimary : Color.cadenceOutline))
                        .cornerRadius(10)
                    }
                    .foregroundColor(.primary)
                }
            }

            Text("Block apps? (Optional)")
                .font(.headline)
                .padding(.top, 6)
            Text("Not required — leave empty if you just want to track habits solo or with friends.")
                .font(.caption)
                .foregroundColor(.secondary)

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                ForEach(store.state.appBlocks) { rule in
                    let on = selectedAppKeys.contains(rule.appKey)
                    Button {
                        if on { selectedAppKeys.remove(rule.appKey) } else { selectedAppKeys.insert(rule.appKey) }
                    } label: {
                        Text(rule.appName)
                            .font(.caption.bold())
                            .padding(.vertical, 10)
                            .frame(maxWidth: .infinity)
                            .background(on ? Color.cadenceTertiary.opacity(0.24) : Color.cadenceSurface)
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(on ? Color.cadenceTertiary : Color.cadenceOutline))
                            .cornerRadius(10)
                    }
                    .foregroundColor(.primary)
                }
            }

            Button {
                withAnimation { step = 4 }
            } label: {
                Text("Next: Claim @username")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .fontWeight(.semibold)
            }
            .buttonStyle(.borderedProminent)
            .tint(Color.cadencePrimary)

            Button("Skip habits — choose later") {
                selectedStarterIds = []
                customHabits = []
                withAnimation { step = 4 }
            }
            .font(.subheadline)
            .foregroundColor(.secondary)
            .frame(maxWidth: .infinity)
        }
    }

    private var usernameStep: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Final step")
                .font(.caption.bold())
                .foregroundColor(Color.cadencePrimary)
            Text("Claim your live @username")
                .font(.title2.bold())
            Text("Connects directly with friends on both Android and iPhone for live Friend Vouch, chat, and global XP ranks.")
                .font(.caption)
                .foregroundColor(.secondary)

            TextField("Display name (e.g. Trent)", text: $displayName)
                .textFieldStyle(.roundedBorder)

            TextField("Username (letters, numbers, _ .)", text: $usernameInput)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .textFieldStyle(.roundedBorder)
                .onChange(of: usernameInput) { newVal in
                    Task { await checkHandle(newVal) }
                }

            if let status = usernameStatus {
                Text(status)
                    .font(.caption)
                    .foregroundColor(usernameAvailable ? Color.cadencePrimary : Color.cadenceTertiary)
            }
            if let err = registerError {
                Text(err)
                    .font(.caption)
                    .foregroundColor(.red)
            }

            Button {
                Task { await finishWithCloudAccount() }
            } label: {
                if registering {
                    ProgressView().frame(maxWidth: .infinity).padding(.vertical, 10)
                } else {
                    Text("Claim @username & start")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .fontWeight(.semibold)
                }
            }
            .buttonStyle(.borderedProminent)
            .tint(Color.cadencePrimary)
            .disabled(!usernameAvailable || registering)

            Button("Skip username for now") {
                finishLocalOnly()
            }
            .font(.subheadline)
            .foregroundColor(.secondary)
            .frame(maxWidth: .infinity)
        }
    }

    private func checkHandle(_ raw: String) async {
        registerError = nil
        let clean = CadenceCloudApi.cleanHandle(raw)
        if clean.isEmpty {
            usernameStatus = nil
            usernameAvailable = false
            return
        }
        if let localErr = CadenceCloudApi.validateUsernameLocal(clean) {
            usernameStatus = localErr
            usernameAvailable = false
            return
        }
        usernameStatus = "Checking @\(clean)..."
        usernameAvailable = false
        try? await Task.sleep(nanoseconds: 350_000_000)
        guard CadenceCloudApi.cleanHandle(usernameInput) == clean else { return }
        do {
            let res = try await CadenceCloudApi.checkUsername(clean)
            if res.valid && res.available {
                usernameStatus = "@\(clean) is available!"
                usernameAvailable = true
            } else {
                usernameStatus = res.error ?? "@\(clean) is already taken."
                usernameAvailable = false
            }
        } catch {
            usernameStatus = error.localizedDescription
            usernameAvailable = false
        }
    }

    private func finishWithCloudAccount() async {
        registering = true
        registerError = nil
        do {
            let res = try await CadenceCloudApi.register(
                username: usernameInput,
                displayName: displayName.isEmpty ? CadenceCloudApi.cleanHandle(usernameInput) : displayName,
                totalXp: 0,
                weeklyXp: 0,
                topStreak: 0,
                doneToday: 0
            )
            store.saveCloudAccount(userId: res.userId, token: res.token, username: res.username, displayName: res.displayName)
            finishLocalOnly()
        } catch {
            registerError = error.localizedDescription
        }
        registering = false
    }

    private func finishLocalOnly() {
        store.completeOnboarding(
            age: Int(age),
            guessedHours: guessedHours,
            actualHours: actualHours,
            selectedStarterIds: selectedStarterIds,
            customHabits: customHabits,
            skipHabits: selectedStarterIds.isEmpty && customHabits.isEmpty,
            selectedAppKeys: selectedAppKeys
        )
    }
}
