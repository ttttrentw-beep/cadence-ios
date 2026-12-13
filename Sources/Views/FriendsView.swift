import SwiftUI
import UIKit

struct FriendsView: View {
    @EnvironmentObject var store: CadenceStore

    @State private var section = 0
    @State private var cloudFriends: CloudFriendsPayload? = nil
    @State private var incomingProofs: [IncomingProofRequest] = []
    @State private var globalBoard: GlobalLeaderboardResponse? = nil
    @State private var loading = false
    @State private var cloudError: String? = nil

    @State private var showProfileSheet = false
    @State private var showAddFriendSheet = false
    @State private var activeChatFriend: CloudFriendItem? = nil
    @State private var rejectProofTarget: IncomingProofRequest? = nil
    @State private var rejectReason = ""

    private var isCloudConnected: Bool { !store.state.cloud.token.isEmpty }

    var body: some View {
        NavigationStack {
            ZStack {
                Color.cadenceBg.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 14) {
                        identityCard

                        if let err = cloudError {
                            Text(err).font(.caption).foregroundColor(Color.cadenceTertiary)
                        }

                        Picker("Section", selection: $section) {
                            Text("Friends & Chat").tag(0)
                            Text("Global League").tag(1)
                        }
                        .pickerStyle(.segmented)

                        if section == 0 {
                            friendsSection
                        } else {
                            globalSection
                        }
                    }
                    .padding(16)
                }
                .refreshable { await refreshCloud() }
            }
            .navigationTitle("Friends & Chat")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        Task { await refreshCloud() }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .disabled(loading)
                }
            }
            .task { await refreshCloud() }
            .sheet(isPresented: $showProfileSheet) {
                ClaimUsernameSheet { Task { await refreshCloud() } }
                    .environmentObject(store)
            }
            .sheet(isPresented: $showAddFriendSheet) {
                AddFriendSheet { Task { await refreshCloud() } }
                    .environmentObject(store)
            }
            .sheet(item: $activeChatFriend) { friend in
                FriendChatSheet(token: store.state.cloud.token, friend: friend) {
                    Task { await refreshCloud() }
                }
            }
            .alert("Reject proof & call BS?", isPresented: Binding(
                get: { rejectProofTarget != nil },
                set: { if !$0 { rejectProofTarget = nil } }
            )) {
                TextField("Reason (e.g. 'Go finish it first!')", text: $rejectReason)
                Button("Keep locked", role: .destructive) {
                    if let target = rejectProofTarget {
                        let reason = rejectReason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                            ? "Not convincing proof — go finish it first!"
                            : rejectReason
                        Task {
                            _ = try? await CadenceCloudApi.decideFriendProof(
                                token: store.state.cloud.token,
                                requestId: target.requestId,
                                approve: false,
                                reason: reason
                            )
                            rejectReason = ""
                            rejectProofTarget = nil
                            await refreshCloud()
                        }
                    }
                }
                Button("Cancel", role: .cancel) { rejectProofTarget = nil }
            } message: {
                Text("Their blocked app will stay locked until they send convincing proof.")
            }
        }
    }

    private var identityCard: some View {
        let tier = RankSystem.tierForXp(store.state.xp)
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(store.state.profile.username.isEmpty ? "Claim live @username" : "\(store.state.profile.displayName.isEmpty ? "You" : store.state.profile.displayName) · \(store.state.profile.username)")
                        .font(.subheadline.bold())
                    Text("\(tier.name) · \(store.state.weeklyXp) wk XP · \(store.state.xp) total XP")
                        .font(.caption.monospaced())
                        .foregroundColor(tier.color)
                }
                Spacer()
                Button { showProfileSheet = true } label: {
                    Image(systemName: "pencil.circle")
                        .font(.title3)
                        .foregroundColor(Color.cadencePrimary)
                }
            }

            if !isCloudConnected {
                Button {
                    showProfileSheet = true
                } label: {
                    Text("Claim active @username to connect with Android & iPhone")
                        .font(.caption.bold())
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                }
                .buttonStyle(.borderedProminent)
                .tint(Color.cadencePrimary)
            } else {
                Button {
                    showAddFriendSheet = true
                } label: {
                    Label("Add @friend (Android or iPhone)", systemImage: "person.badge.plus")
                        .font(.caption.bold())
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                }
                .buttonStyle(.borderedProminent)
                .tint(Color.cadencePrimary)
            }
        }
        .padding(14)
        .background(Color.cadenceSurface)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.cadenceOutline))
        .cornerRadius(14)
    }

    @ViewBuilder
    private var friendsSection: some View {
        if !incomingProofs.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Label("Vouch for a friend (\(incomingProofs.count))", systemImage: "checkmark.shield.fill")
                    .font(.subheadline.bold())
                    .foregroundColor(Color.cadenceTertiary)

                ForEach(incomingProofs) { req in
                    VStack(alignment: .leading, spacing: 8) {
                        Text("\(req.fromDisplayName) (\(req.fromUsername)) wants to unlock \(req.appName.isEmpty ? "an app" : req.appName)")
                            .font(.subheadline.bold())
                        Text("Habit: \(req.habitName)")
                            .font(.caption.bold())
                            .foregroundColor(Color.cadencePrimary)
                        if !req.note.isEmpty {
                            Text("\"\(req.note)\"").font(.caption).foregroundColor(.secondary)
                        }
                        if let img = ProofImageCompressor.decodeBase64(req.imageBase64) {
                            Image(uiImage: img)
                                .resizable()
                                .scaledToFill()
                                .frame(maxWidth: .infinity)
                                .frame(height: 170)
                                .clipped()
                                .cornerRadius(10)
                        }
                        HStack(spacing: 10) {
                            Button {
                                Task {
                                    _ = try? await CadenceCloudApi.decideFriendProof(
                                        token: store.state.cloud.token,
                                        requestId: req.requestId,
                                        approve: true,
                                        reason: "Verified!"
                                    )
                                    store.awardCloudCheerXp(friendName: req.fromDisplayName)
                                    await refreshCloud()
                                }
                            } label: {
                                Label("Approve", systemImage: "checkmark")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(Color.cadencePrimary)

                            Button {
                                rejectProofTarget = req
                            } label: {
                                Label("Call BS", systemImage: "xmark")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                    .padding(12)
                    .background(Color.cadenceSurfaceVariant)
                    .cornerRadius(12)
                }
            }
            .padding(14)
            .background(Color.cadenceSurface)
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.cadenceTertiary.opacity(0.75)))
            .cornerRadius(14)
        }

        let events = cloudFriends?.friendEvents ?? []
        if !events.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Text("Accountability feed today").font(.subheadline.bold())
                ForEach(events) { ev in
                    let text: String = {
                        switch ev.kind {
                        case "break_pass": return "· \(ev.displayName) (\(ev.username)) took a \(ev.appName) break pass before finishing \(ev.habitName)"
                        case "ai_verified": return "· \(ev.displayName) (\(ev.username)) AI-verified \(ev.habitName)"
                        case "friend_approved": return "· \(ev.displayName) (\(ev.username)) got friend-vouched for \(ev.habitName)"
                        case "friend_rejected": return "· \(ev.displayName) (\(ev.username)) had \(ev.habitName) proof rejected"
                        default: return "· \(ev.displayName): \(ev.habitName)"
                        }
                    }()
                    Text(text)
                        .font(.caption)
                        .foregroundColor((ev.kind == "break_pass" || ev.kind == "friend_rejected") ? Color.cadenceTertiary : .secondary)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.cadenceSurfaceVariant)
            .cornerRadius(14)
        }

        let incoming = cloudFriends?.incoming ?? []
        if !incoming.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text("Incoming friend requests (\(incoming.count))").font(.subheadline.bold())
                ForEach(incoming) { req in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(req.displayName).font(.subheadline.bold())
                            Text(req.username).font(.caption).foregroundColor(.secondary)
                        }
                        Spacer()
                        Button("Accept") {
                            Task {
                                _ = try? await CadenceCloudApi.respondFriendRequest(token: store.state.cloud.token, requestId: req.requestId, accept: true)
                                await refreshCloud()
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(Color.cadencePrimary)

                        Button("Decline") {
                            Task {
                                _ = try? await CadenceCloudApi.respondFriendRequest(token: store.state.cloud.token, requestId: req.requestId, accept: false)
                                await refreshCloud()
                            }
                        }
                        .buttonStyle(.bordered)
                    }
                }
            }
            .padding(14)
            .background(Color.cadenceSurface)
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.cadencePrimary.opacity(0.6)))
            .cornerRadius(14)
        }

        let friends = cloudFriends?.friends ?? []
        if friends.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Text(isCloudConnected ? "No friends added yet" : "Claim your @username to connect")
                    .font(.subheadline.bold())
                Text("Add friends on Android or iPhone by @username to chat, vouch for each other's habits, and compete on weekly XP.")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.cadenceSurface)
            .cornerRadius(14)
        } else {
            ForEach(friends) { friend in
                let tier = RankSystem.tierForXp(friend.totalXp)
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(friend.displayName).font(.subheadline.bold())
                            Text("\(friend.username) · \(tier.name) · \(friend.topStreak)d · \(friend.doneToday) done today")
                                .font(.caption2)
                                .foregroundColor(tier.color)
                        }
                        Spacer()
                        Text("\(friend.weeklyXp) XP")
                            .font(.subheadline.monospaced().bold())
                    }

                    HStack(spacing: 8) {
                        Button {
                            activeChatFriend = friend
                        } label: {
                            Label(friend.unreadChatCount > 0 ? "Chat (\(friend.unreadChatCount))" : "Chat", systemImage: "bubble.left.fill")
                                .font(.caption.bold())
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(Color.cadencePrimary)

                        if friend.doneToday > 0 {
                            Button(friend.cheeredToday ? "Cheered" : "Cheer") {
                                Task {
                                    _ = try? await CadenceCloudApi.interactFriend(token: store.state.cloud.token, friendUserId: friend.userId, kind: "cheer")
                                    store.awardCloudCheerXp(friendName: friend.displayName)
                                    await refreshCloud()
                                }
                            }
                            .font(.caption)
                            .buttonStyle(.bordered)
                            .disabled(friend.cheeredToday)
                        } else {
                            Button(friend.nudgedToday ? "Nudged" : "Nudge") {
                                Task {
                                    _ = try? await CadenceCloudApi.interactFriend(token: store.state.cloud.token, friendUserId: friend.userId, kind: "nudge")
                                    await refreshCloud()
                                }
                            }
                            .font(.caption)
                            .buttonStyle(.bordered)
                            .disabled(friend.nudgedToday)
                        }
                    }
                }
                .padding(14)
                .background(Color.cadenceSurface)
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.cadenceOutline))
                .cornerRadius(14)
            }
        }
    }

    private var globalSection: some View {
        let entries = globalBoard?.entries ?? []
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Live global leaderboard").font(.subheadline.bold())
                Spacer()
                Text("\(globalBoard?.totalPlayers ?? 0) players").font(.caption.monospaced()).foregroundColor(.secondary)
            }

            if entries.isEmpty {
                Text("No players on this week's board yet. Claim your @username to take #1!")
                    .font(.caption)
                    .foregroundColor(.secondary)
            } else {
                ForEach(entries.prefix(25)) { e in
                    let tier = RankSystem.tierForXp(e.totalXp)
                    HStack {
                        Text("#\(e.rank)")
                            .font(.caption.monospaced().bold())
                            .foregroundColor(e.rank <= 3 ? Color.cadencePrimary : .secondary)
                            .frame(width: 30, alignment: .leading)
                        VStack(alignment: .leading) {
                            Text(e.isMe ? "\(e.displayName) (You)" : e.displayName).font(.subheadline.weight(e.isMe ? .bold : .medium))
                            Text("\(e.username) · \(tier.name) · \(e.topStreak)d").font(.caption2).foregroundColor(tier.color)
                        }
                        Spacer()
                        Text("\(e.weeklyXp) XP").font(.caption.monospaced().bold())
                    }
                    .padding(8)
                    .background(e.isMe ? Color.cadencePrimary.opacity(0.16) : Color.clear)
                    .cornerRadius(8)
                }
            }
        }
        .padding(14)
        .background(Color.cadenceSurface)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.cadenceOutline))
        .cornerRadius(14)
    }

    private func refreshCloud() async {
        loading = true
        cloudError = nil
        let token = store.state.cloud.token
        if !token.isEmpty {
            store.scheduleCloudSync(immediate: true)
            do {
                cloudFriends = try await CadenceCloudApi.fetchFriends(token: token)
            } catch {
                cloudError = error.localizedDescription
            }
            if let proofs = try? await CadenceCloudApi.fetchProofRequests(token: token) {
                incomingProofs = proofs.incoming
            }
        }
        do {
            globalBoard = try await CadenceCloudApi.fetchGlobalLeaderboard(token: token.isEmpty ? nil : token)
        } catch {
            if cloudError == nil { cloudError = error.localizedDescription }
        }
        loading = false
    }
}

struct FriendChatSheet: View {
    @Environment(\.dismiss) private var dismiss
    let token: String
    let friend: CloudFriendItem
    var onClose: () -> Void

    @State private var messages: [CloudChatMessage] = []
    @State private var draft = ""
    @State private var loading = true
    @State private var sending = false
    @State private var errorMsg: String? = nil

    private let quickPrompts = ["Did you finish your habit?", "Let's lock in!", "Approving your proof now"]

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 8) {
                            if loading {
                                ProgressView().padding(.top, 40)
                            } else if messages.isEmpty {
                                Text("No messages yet. Hold \(friend.displayName) accountable!")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                    .padding(.top, 40)
                            } else {
                                ForEach(messages) { msg in
                                    HStack {
                                        if msg.isMe { Spacer(minLength: 50) }
                                        Text(msg.body)
                                            .font(.subheadline)
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 8)
                                            .background(msg.isMe ? Color.cadencePrimary : Color.cadenceSurfaceVariant)
                                            .foregroundColor(msg.isMe ? .black : .primary)
                                            .cornerRadius(14)
                                        if !msg.isMe { Spacer(minLength: 50) }
                                    }
                                    .id(msg.id)
                                }
                            }
                        }
                        .padding(14)
                    }
                    .onChange(of: messages.count) { _ in
                        if let last = messages.last {
                            withAnimation { proxy.scrollTo(last.id, anchor: .bottom) }
                        }
                    }
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(quickPrompts, id: \.self) { p in
                            Button(p) {
                                Task { await sendMessage(p) }
                            }
                            .font(.caption2)
                            .buttonStyle(.bordered)
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                }

                if let err = errorMsg {
                    Text(err).font(.caption2).foregroundColor(.red).padding(.horizontal)
                }

                HStack(spacing: 8) {
                    TextField("Message \(friend.displayName)...", text: $draft)
                        .textFieldStyle(.roundedBorder)
                    Button {
                        let text = draft
                        Task { await sendMessage(text) }
                    } label: {
                        Image(systemName: "paperplane.fill")
                            .padding(10)
                            .background(Color.cadencePrimary)
                            .foregroundColor(.black)
                            .clipShape(Circle())
                    }
                    .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || sending)
                }
                .padding(12)
                .background(Color.cadenceSurface)
            }
            .background(Color.cadenceBg)
            .navigationTitle(friend.displayName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") {
                        onClose()
                        dismiss()
                    }
                }
            }
            .task {
                while !Task.isCancelled {
                    await fetchMessages()
                    try? await Task.sleep(nanoseconds: 4_000_000_000)
                }
            }
        }
    }

    private func fetchMessages() async {
        do {
            let res = try await CadenceCloudApi.fetchChatMessages(token: token, friendUserId: friend.userId)
            messages = res.messages
            errorMsg = nil
        } catch {
            errorMsg = error.localizedDescription
        }
        loading = false
    }

    private func sendMessage(_ text: String) async {
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty, !sending else { return }
        sending = true
        errorMsg = nil
        do {
            let res = try await CadenceCloudApi.sendChatMessage(token: token, friendUserId: friend.userId, body: clean)
            draft = ""
            if let m = res.message {
                if !messages.contains(where: { $0.id == m.id }) {
                    messages.append(m)
                }
            } else {
                await fetchMessages()
            }
        } catch {
            errorMsg = error.localizedDescription
        }
        sending = false
    }
}

struct ClaimUsernameSheet: View {
    @EnvironmentObject var store: CadenceStore
    @Environment(\.dismiss) private var dismiss
    var onSaved: () -> Void

    @State private var displayName = ""
    @State private var handle = ""
    @State private var statusMsg: String? = nil
    @State private var saving = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Live cross-platform @username") {
                    TextField("Display name", text: $displayName)
                    TextField("Username (3–20 chars)", text: $handle)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    if let msg = statusMsg {
                        Text(msg).font(.caption).foregroundColor(Color.cadenceTertiary)
                    }
                }
            }
            .navigationTitle("Claim @username")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { Task { await save() } }.disabled(saving)
                }
            }
            .onAppear {
                displayName = store.state.profile.displayName
                handle = store.state.profile.username.replacingOccurrences(of: "@", with: "")
            }
        }
    }

    private func save() async {
        saving = true
        statusMsg = nil
        do {
            if store.state.cloud.token.isEmpty {
                let res = try await CadenceCloudApi.register(
                    username: handle,
                    displayName: displayName.isEmpty ? CadenceCloudApi.cleanHandle(handle) : displayName,
                    totalXp: store.state.xp,
                    weeklyXp: store.state.weeklyXp,
                    topStreak: 0,
                    doneToday: 0
                )
                store.saveCloudAccount(userId: res.userId, token: res.token, username: res.username, displayName: res.displayName)
            } else {
                let res = try await CadenceCloudApi.updateProfile(token: store.state.cloud.token, username: handle, displayName: displayName)
                store.saveCloudAccount(userId: store.state.cloud.userId, token: store.state.cloud.token, username: res.username, displayName: res.displayName)
            }
            onSaved()
            dismiss()
        } catch {
            statusMsg = error.localizedDescription
        }
        saving = false
    }
}

struct AddFriendSheet: View {
    @EnvironmentObject var store: CadenceStore
    @Environment(\.dismiss) private var dismiss
    var onAdded: () -> Void

    @State private var handle = ""
    @State private var msg: String? = nil
    @State private var sending = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Add friend on Android or iPhone") {
                    TextField("Friend's exact @username", text: $handle)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    if let msg {
                        Text(msg).font(.caption).foregroundColor(Color.cadenceTertiary)
                    }
                }
            }
            .navigationTitle("Add @friend")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Send request") { Task { await send() } }.disabled(sending)
                }
            }
        }
    }

    private func send() async {
        sending = true
        msg = nil
        do {
            let res = try await CadenceCloudApi.sendFriendRequest(token: store.state.cloud.token, username: handle)
            msg = res.message ?? "Friend request sent!"
            onAdded()
            try? await Task.sleep(nanoseconds: 600_000_000)
            dismiss()
        } catch {
            msg = error.localizedDescription
        }
        sending = false
    }
}
