import SwiftUI

struct ProofVerificationView: View {
    @EnvironmentObject var store: CadenceStore

    let habit: Habit
    let targetAppLabel: String
    var onVerified: () -> Void
    var onCancel: () -> Void

    @State private var activeMethod: ProofMethod = .aiPhoto
    @State private var allowOfflineFallback = false

    // Live camera state
    @State private var showCamera = false
    @State private var captured: CapturedProofPhoto? = nil
    @State private var proofNote = ""

    // AI Judge state
    @State private var aiChecking = false
    @State private var aiRejection: AiProofVerifyResponse? = nil
    @State private var aiError: String? = nil

    // Friend Vouch state
    @State private var cloudFriends: [CloudFriendItem] = []
    @State private var selectedFriendId: String? = nil
    @State private var loadingFriends = false
    @State private var sendingFriend = false
    @State private var friendMessage: String? = nil
    @State private var friendRejectedReason: String? = nil
    @State private var showPartnerPin = false
    @State private var partnerPinInput = ""
    @State private var partnerPinError: String? = nil

    // Offline receipt timer
    @State private var receiptCountdown = 10
    @State private var verifiedSummary: String? = nil

    private let minReceiptChars = 20

    private var existingTracker: PendingProofTracker? {
        store.state.pendingProofTrackers.first(where: { $0.habitId == habit.id })
    }

    private var configuredMethod: ProofMethod {
        store.state.guardConfig.unlockProofMethod
    }

    private var selectableMethods: [ProofMethod] {
        var list: [ProofMethod] = []
        if configuredMethod == .photoReceipt || allowOfflineFallback {
            list.append(.photoReceipt)
        }
        if configuredMethod.strictRank <= ProofMethod.aiPhoto.strictRank {
            list.append(.aiPhoto)
        }
        list.append(.friendApproval)
        return list
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let summary = verifiedSummary {
                HStack(spacing: 10) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.title)
                        .foregroundColor(Color.cadencePrimary)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Proof accepted!")
                            .font(.headline)
                            .foregroundColor(Color.cadencePrimary)
                        Text(summary)
                            .font(.caption)
                    }
                }
                Button {
                    onVerified()
                } label: {
                    Text(targetAppLabel.isEmpty ? "Done" : "Unlock \(targetAppLabel)")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .fontWeight(.semibold)
                }
                .buttonStyle(.borderedProminent)
                .tint(Color.cadencePrimary)
            } else {
                HStack(spacing: 8) {
                    Image(systemName: activeMethod == .aiPhoto ? "sparkles" : (activeMethod == .friendApproval ? "person.2.fill" : "camera.fill"))
                        .foregroundColor(Color.cadencePrimary)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Prove \"\(habit.name)\"")
                            .font(.headline)
                        Text("No honor-system checkboxes — real proof unlocks \(targetAppLabel.isEmpty ? "your app" : targetAppLabel).")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                }

                if selectableMethods.count > 1 {
                    Picker("Proof Mode", selection: $activeMethod) {
                        ForEach(selectableMethods) { m in
                            Text(m.shortLabel).tag(m)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                if activeMethod == .friendApproval, let tracker = existingTracker {
                    waitingFriendCard(tracker)
                } else {
                    cameraCaptureSection

                    TextField(
                        activeMethod == .photoReceipt
                            ? "What specifically did you finish? (\(proofNote.trimmingCharacters(in: .whitespacesAndNewlines).count)/\(minReceiptChars))"
                            : "Optional context (e.g. 'Ran 2 miles' or 'Page 45')",
                        text: $proofNote
                    )
                    .textFieldStyle(.roundedBorder)

                    switch activeMethod {
                    case .aiPhoto: aiJudgeControls
                    case .friendApproval: friendVouchControls
                    case .photoReceipt: receiptControls
                    }
                }

                Button("Back — I haven't done it yet") {
                    onCancel()
                }
                .buttonStyle(.bordered)
                .frame(maxWidth: .infinity)
            }
        }
        .padding(16)
        .background(Color.cadenceSurfaceVariant)
        .cornerRadius(16)
        .onAppear {
            activeMethod = configuredMethod
        }
        .task(id: activeMethod) {
            if activeMethod == .friendApproval {
                await loadCloudFriends()
            }
        }
        .task(id: existingTracker?.requestId) {
            guard existingTracker != nil else { return }
            while existingTracker != nil && verifiedSummary == nil && !Task.isCancelled {
                await pollFriendDecision()
                try? await Task.sleep(nanoseconds: 5_000_000_000)
            }
        }
        .task(id: "\(activeMethod.rawValue)-\(captured != nil)-\(proofNote.trimmingCharacters(in: .whitespacesAndNewlines).count >= minReceiptChars)") {
            guard activeMethod == .photoReceipt,
                  captured != nil,
                  proofNote.trimmingCharacters(in: .whitespacesAndNewlines).count >= minReceiptChars else { return }
            receiptCountdown = 10
            while receiptCountdown > 0 && !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                receiptCountdown -= 1
            }
        }
        .sheet(isPresented: $showCamera) {
            LiveCameraPicker(
                onCaptured: { img in
                    showCamera = false
                    aiRejection = nil
                    aiError = nil
                    friendRejectedReason = nil
                    captured = ProofImageCompressor.compress(img)
                },
                onCancel: { showCamera = false }
            )
            .ignoresSafeArea()
        }
    }

    @ViewBuilder
    private var cameraCaptureSection: some View {
        if let cap = captured {
            Image(uiImage: cap.image)
                .resizable()
                .scaledToFill()
                .frame(maxWidth: .infinity)
                .frame(height: 175)
                .clipped()
                .cornerRadius(12)

            Button {
                showCamera = true
            } label: {
                Label("Retake live photo", systemImage: "camera")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
        } else {
            Button {
                showCamera = true
            } label: {
                Label("Take live proof photo", systemImage: "camera.fill")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .fontWeight(.semibold)
            }
            .buttonStyle(.borderedProminent)
            .tint(Color.cadencePrimary)

            Text("Opens iPhone camera directly (photo library disabled so old photos can't be reused).")
                .font(.caption2)
                .foregroundColor(.secondary)
        }
    }

    @ViewBuilder
    private var aiJudgeControls: some View {
        if let rej = aiRejection, !rej.approved {
            VStack(alignment: .leading, spacing: 4) {
                Label("Rejected · \(rej.verdict)", systemImage: "exclamationmark.triangle.fill")
                    .font(.caption.bold())
                    .foregroundColor(.red)
                Text(rej.reason)
                    .font(.caption)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.red.opacity(0.16))
            .cornerRadius(10)
        }

        if let err = aiError {
            Text(err).font(.caption).foregroundColor(.red)
            if allowOfflineFallback {
                Button("Switch to offline Photo + Receipt") {
                    activeMethod = .photoReceipt
                }
                .buttonStyle(.bordered)
                .frame(maxWidth: .infinity)
            }
        }

        Button {
            Task { await verifyWithAi() }
        } label: {
            if aiChecking {
                HStack(spacing: 8) {
                    ProgressView()
                    Text("AI Judge inspecting photo...")
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
            } else {
                Label("Verify with AI Judge", systemImage: "sparkles")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .fontWeight(.semibold)
            }
        }
        .buttonStyle(.borderedProminent)
        .tint(Color.cadencePrimary)
        .disabled(captured == nil || aiChecking)
    }

    @ViewBuilder
    private var friendVouchControls: some View {
        if let rej = friendRejectedReason {
            Text(rej)
                .font(.caption)
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.red.opacity(0.16))
                .cornerRadius(10)
        }

        if store.state.cloud.token.isEmpty {
            Text("Claim your @username in the Friends tab and add a friend (Android or iPhone) for live Friend Vouch — or use Partner PIN below.")
                .font(.caption)
                .foregroundColor(.secondary)
        } else if loadingFriends {
            Text("Loading friends...").font(.caption).foregroundColor(.secondary)
        } else if cloudFriends.isEmpty {
            Text("No accepted friends yet. Add a friend by @username in the Friends tab, or use Partner PIN below.")
                .font(.caption)
                .foregroundColor(.secondary)
        } else {
            Text("Send live photo to:").font(.caption.bold())
            ForEach(cloudFriends.prefix(5)) { f in
                Button {
                    selectedFriendId = f.userId
                } label: {
                    HStack {
                        Text("\(f.displayName) (\(f.username))").font(.caption)
                        Spacer()
                        if selectedFriendId == f.userId {
                            Image(systemName: "checkmark.circle.fill").foregroundColor(Color.cadencePrimary)
                        }
                    }
                    .padding(8)
                    .background(Color.cadenceSurface)
                    .cornerRadius(8)
                }
                .foregroundColor(.primary)
            }

            Button {
                Task { await sendToFriend() }
            } label: {
                if sendingFriend {
                    ProgressView().frame(maxWidth: .infinity).padding(.vertical, 8)
                } else {
                    Text("Send photo to friend for approval")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .fontWeight(.semibold)
                }
            }
            .buttonStyle(.borderedProminent)
            .tint(Color.cadencePrimary)
            .disabled(captured == nil || selectedFriendId == nil || sendingFriend)
        }

        if let msg = friendMessage {
            Text(msg).font(.caption).foregroundColor(.red)
        }

        Button(showPartnerPin ? "Hide Partner PIN" : "Friend right next to you? Enter Partner PIN") {
            showPartnerPin.toggle()
        }
        .font(.caption)
        .frame(maxWidth: .infinity)

        if showPartnerPin {
            TextField("4-digit Partner PIN", text: $partnerPinInput)
                .keyboardType(.numberPad)
                .textFieldStyle(.roundedBorder)
            if let err = partnerPinError {
                Text(err).font(.caption).foregroundColor(.red)
            }
            Button("Approve with Partner PIN") {
                if partnerPinInput == store.state.guardConfig.partnerPin {
                    let who = store.state.guardConfig.partnerName.isEmpty ? "Partner" : store.state.guardConfig.partnerName
                    let fileName = captured.flatMap { store.saveProofPhotoData($0.jpegData) }
                    store.completeHabitWithProof(
                        habitId: habit.id,
                        proofStatus: .partnerPinVerified,
                        photoFileName: fileName,
                        verdict: "Approved via Partner PIN",
                        verifiedBy: who,
                        note: proofNote
                    )
                    verifiedSummary = "\(who) verified your habit via Partner PIN (+15 bonus XP)!"
                } else {
                    partnerPinError = "Incorrect Partner PIN."
                }
            }
            .buttonStyle(.bordered)
            .frame(maxWidth: .infinity)
        }
    }

    private func waitingFriendCard(_ tracker: PendingProofTracker) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Waiting for \(tracker.reviewerUsername)", systemImage: "hourglass")
                .font(.subheadline.bold())
                .foregroundColor(Color.cadencePrimary)
            Text("\(targetAppLabel.isEmpty ? "This app" : targetAppLabel) stays locked until \(tracker.reviewerUsername) taps Approve on Android or iPhone. Checking every 5s.")
                .font(.caption)
                .foregroundColor(.secondary)
            if let msg = friendMessage {
                Text(msg).font(.caption2.monospaced()).foregroundColor(Color.cadencePrimary)
            }
            HStack {
                Button("Check now") {
                    Task { await pollFriendDecision() }
                }
                .buttonStyle(.borderedProminent)
                .tint(Color.cadencePrimary)

                Button("Cancel") {
                    store.removePendingProofTracker(habitId: habit.id)
                }
                .buttonStyle(.bordered)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.cadenceSurface)
        .cornerRadius(12)
    }

    private var receiptControls: some View {
        let trimmedLen = proofNote.trimmingCharacters(in: .whitespacesAndNewlines).count
        let ready = captured != nil && trimmedLen >= minReceiptChars
        return Button {
            guard let cap = captured else { return }
            let fileName = store.saveProofPhotoData(cap.jpegData)
            store.completeHabitWithProof(
                habitId: habit.id,
                proofStatus: .photoReceipt,
                photoFileName: fileName,
                verdict: "Live photo receipt saved",
                verifiedBy: "Self receipt",
                note: proofNote
            )
            verifiedSummary = "Photo receipt saved for \(habit.name)."
        } label: {
            Text(
                captured == nil ? "Take live photo first" :
                trimmedLen < minReceiptChars ? "Write \(minReceiptChars - trimmedLen) more chars of proof" :
                receiptCountdown > 0 ? "Review your receipt (\(receiptCountdown))..." :
                "Save receipt & unlock \(targetAppLabel.isEmpty ? "app" : targetAppLabel)"
            )
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .fontWeight(.semibold)
        }
        .buttonStyle(.borderedProminent)
        .tint(Color.cadencePrimary)
        .disabled(!ready || receiptCountdown > 0)
    }

    private func verifyWithAi() async {
        guard let cap = captured else { return }
        aiChecking = true
        aiError = nil
        aiRejection = nil
        do {
            let res = try await CadenceCloudApi.verifyPhotoProof(
                token: store.state.cloud.token.isEmpty ? nil : store.state.cloud.token,
                habitName: habit.name,
                habitTarget: "\(habit.target) \(habit.unit)",
                appName: targetAppLabel,
                note: proofNote,
                imageBase64: cap.base64
            )
            if res.approved {
                let fileName = store.saveProofPhotoData(cap.jpegData)
                store.completeHabitWithProof(
                    habitId: habit.id,
                    proofStatus: .aiVerified,
                    photoFileName: fileName,
                    verdict: "\(res.verdict) (\(res.confidence)%)",
                    verifiedBy: "AI Photo Judge",
                    note: proofNote.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? res.reason : proofNote
                )
                verifiedSummary = "\(res.verdict) — \(res.reason) (+15 bonus XP)"
            } else {
                aiRejection = res
            }
        } catch let err as CloudError {
            aiError = err.errorDescription
            if err.statusCode == 0 || err.statusCode == 503 {
                allowOfflineFallback = true
            }
        } catch {
            aiError = error.localizedDescription
            allowOfflineFallback = true
        }
        aiChecking = false
    }

    private func loadCloudFriends() async {
        guard !store.state.cloud.token.isEmpty else { return }
        loadingFriends = true
        if let payload = try? await CadenceCloudApi.fetchFriends(token: store.state.cloud.token) {
            cloudFriends = payload.friends
            if selectedFriendId == nil { selectedFriendId = payload.friends.first?.userId }
        }
        loadingFriends = false
    }

    private func sendToFriend() async {
        guard let cap = captured,
              let reviewerId = selectedFriendId,
              let compactB64 = ProofImageCompressor.compressForFriendVouch(cap.image) else { return }
        sendingFriend = true
        friendMessage = nil
        do {
            let res = try await CadenceCloudApi.submitFriendProof(
                token: store.state.cloud.token,
                reviewerUserId: reviewerId,
                habitId: habit.id,
                habitName: habit.name,
                appName: targetAppLabel,
                note: proofNote,
                imageBase64: compactB64
            )
            let fileName = store.saveProofPhotoData(cap.jpegData) ?? ""
            store.savePendingProofTracker(PendingProofTracker(
                requestId: res.requestId,
                habitId: habit.id,
                reviewerUserId: reviewerId,
                reviewerUsername: res.reviewerUsername,
                photoFileName: fileName,
                submittedAtMs: store.nowMs()
            ))
        } catch {
            friendMessage = error.localizedDescription
        }
        sendingFriend = false
    }

    private func pollFriendDecision() async {
        guard let tracker = existingTracker, !store.state.cloud.token.isEmpty else { return }
        do {
            let res = try await CadenceCloudApi.fetchProofRequests(token: store.state.cloud.token)
            let match = res.outgoing.first(where: { $0.requestId == tracker.requestId })
                ?? res.outgoing.first(where: { $0.habitId == habit.id })
            switch match?.status {
            case "approved":
                let reviewer = (match?.reviewerUsername.isEmpty == false ? match!.reviewerUsername : tracker.reviewerUsername)
                store.completeHabitWithProof(
                    habitId: habit.id,
                    proofStatus: .friendVerified,
                    photoFileName: tracker.photoFileName.isEmpty ? nil : tracker.photoFileName,
                    verdict: "Approved by \(reviewer)",
                    verifiedBy: reviewer,
                    note: match?.note
                )
                verifiedSummary = "\(reviewer) vouched for your proof (+20 bonus XP)!"
            case "rejected":
                let reviewer = (match?.reviewerUsername.isEmpty == false ? match!.reviewerUsername : tracker.reviewerUsername)
                let reason = (match?.reviewerNote.isEmpty == false ? match!.reviewerNote : "Friend rejected this proof — retake it.")
                store.removePendingProofTracker(habitId: habit.id)
                friendRejectedReason = "\(reviewer) called BS: \"\(reason)\""
            default:
                friendMessage = "Still waiting on \(tracker.reviewerUsername)..."
            }
        } catch {
            friendMessage = error.localizedDescription
        }
    }
}
