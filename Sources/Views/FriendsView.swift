import SwiftUI
import UIKit

struct FriendsView: View {
    @EnvironmentObject var store: CadenceStore

    @State private var section = 0 // 0=Friends & Chat, 1=Shared Habits, 2=Global League
    @State private var cloudFriends: CloudFriendsPayload? = nil
    @State private var incomingProofs: [IncomingProofRequest] = []
    @State private var sharedHabits: [CloudSharedHabit] = []
    @State private var sharedInvites: [CloudSharedHabitInvite] = []
    @State private var globalBoard: GlobalLeaderboardResponse? = nil
    @State private var loading = false
    @State private var cloudError: String? = nil

    @State private var showProfileSheet = false
    @State private var showAddFriendSheet = false
    @State private var showCreateSharedSheet = false
    @State private var preselectedSharedFriendId: String? = nil
    @State private var inviteMoreTarget: CloudSharedHabit? = nil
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
                            Text("Friends").tag(0)
                            Text(sharedInvites.isEmpty ? "Shared (\(sharedHabits.count))" : "Shared (+\(sharedInvites.count))").tag(1)
                            Text("Global").tag(2)
                        }
                        .pickerStyle(.segmented)

                        if section == 0 {
                            friendsSection
                        } else if section == 1 {
                            sharedHabitsSection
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
            .sheet(isPresented: $showCreateSharedSheet) {
                CreateSharedHabitSheet(
                    acceptedFriends: cloudFriends?.friends ?? [],
                    preselectedFriendId: preselectedSharedFriendId
                ) {
                    section = 1
                    Task { await refreshCloud() }
                }
                .environmentObject(store)
            }
            .sheet(item: $inviteMoreTarget) { targetSh in
                InviteMoreSharedSheet(
                    sharedHabit: targetSh,
                    acceptedFriends: cloudFriends?.friends ?? []
                ) {
                    Task { await refreshCloud() }
                }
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
                            ? "Not convincing proof â€” go finish it first!"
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
                    Text(store.state.profile.username.isEmpty ? "Claim live @username" : "\(store.state.profile.displayName.isEmpty ? "You" : store.state.profile.displayName) Â· \(store.state.profile.username)")
                        .font(.subheadline.bold())
                    Text("\(tier.name) Â· \(store.state.weeklyXp) wk XP Â· \(store.state.xp) total XP")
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
                HStack(spacing: 8) {
                    Button {
                        showAddFriendSheet = true
                    } label: {
                        Label("Add @friend", systemImage: "person.badge.plus")
                            .font(.caption.bold())
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Color.cadencePrimary)

                    ShareLink(item: "Add me on Cadence (iPhone or Android) so we can start habits together! My username is \(store.state.profile.username)") {
                        Label("Share handle", systemImage: "square.and.arrow.up")
                            .font(.caption.bold())
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                    }
                    .buttonStyle(.bordered)
                }
            }
        }
        .padding(14)
        .background(Color.cadenceSurface)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.cadenceOutline))
        .cornerRadius(14)
    }

    @ViewBuilder
    private var friendsSection: some View {
        // 1. Live Friend Proof Vouch Inbox (Android <-> iPhone!)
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

        // 2. Accountability Feed Today
        let events = cloudFriends?.friendEvents ?? []
        if !events.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Text("Accountability feed today").font(.subheadline.bold())
                ForEach(events) { ev in
                    let text: String = {
                        switch ev.kind {
                        case "break_pass": return "Â· \(ev.displayName) (\(ev.username)) took a \(ev.appName) break pass before finishing \(ev.habitName)"
                        case "ai_verified": return "Â· \(ev.displayName) (\(ev.username)) AI-verified \(ev.habitName)"
                        case "friend_approved": return "Â· \(ev.displayName) (\(ev.username)) got friend-vouched for \(ev.habitName)"
                        case "friend_rejected": return "Â· \(ev.displayName) (\(ev.username)) had \(ev.habitName) proof rejected"
                        default: return "Â· \(ev.displayName): \(ev.habitName)"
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

        // 3. Incoming Shared Habit Invites (shown right on Friends tab too!)
        if !sharedInvites.isEmpty {
            sharedInvitesCard
        }

        // 4. Incoming Friend Requests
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

        // 4. Accepted Friends + Live Cross-Platform Chat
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
                            Text("\(friend.username) Â· \(tier.name) Â· \(friend.topStreak)d Â· \(friend.doneToday) done today")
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

                        Button {
                            preselectedSharedFriendId = friend.userId
                            showCreateSharedSheet = true
                        } label: {
                            Label("Habit", systemImage: "person.2.fill")
                                .font(.caption)
                        }
                        .buttonStyle(.bordered)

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

    @ViewBuilder
    private var sharedInvitesCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Shared habit invites (\(sharedInvites.count))", systemImage: "person.2.fill")
                .font(.subheadline.bold())
                .foregroundColor(Color.cadencePrimary)
            ForEach(sharedInvites) { inv in
                VStack(alignment: .leading, spacing: 8) {
                    Text(inv.name).font(.subheadline.bold())
                    let groupNote = inv.memberNames.isEmpty ? "" : " Â· with \(inv.memberNames.joined(separator: ", "))"
                    Text("Invited by \(inv.invitedByDisplayName) (\(inv.invitedByUsername))\(groupNote)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    HStack(spacing: 8) {
                        Button("Join & add to Today") {
                            Task {
                                if let res = try? await CadenceCloudApi.respondSharedHabit(
                                    token: store.state.cloud.token,
                                    sharedHabitId: inv.id,
                                    action: "join"
                                ) {
                                    let h = res.habit
                                    store.ensureLocalHabitForShared(
                                        sharedHabitId: inv.id,
                                        name: h?.name ?? inv.name,
                                        goalType: h?.goalType ?? inv.goalType,
                                        target: h?.target ?? inv.target,
                                        unit: h?.unit ?? inv.unit,
                                        bucket: h?.bucket ?? inv.bucket,
                                        schedule: h?.schedule ?? inv.schedule
                                    )
                                    section = 1
                                    await refreshCloud()
                                }
                            }
                        }
                        .font(.caption.bold())
                        .buttonStyle(.borderedProminent)
                        .tint(Color.cadencePrimary)

                        Button("Decline") {
                            Task {
                                _ = try? await CadenceCloudApi.respondSharedHabit(
                                    token: store.state.cloud.token,
                                    sharedHabitId: inv.id,
                                    action: "decline"
                                )
                                await refreshCloud()
                            }
                        }
                        .font(.caption)
                        .buttonStyle(.bordered)
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.cadenceSurfaceVariant)
                .cornerRadius(12)
            }
        }
        .padding(14)
        .background(Color.cadenceSurface)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.cadencePrimary.opacity(0.65)))
        .cornerRadius(14)
    }

    @ViewBuilder
    private var sharedHabitsSection: some View {
        if !isCloudConnected {
            Button {
                showProfileSheet = true
            } label: {
                Text("Claim @username to start shared habits")
                    .font(.caption.bold())
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
            }
            .buttonStyle(.borderedProminent)
            .tint(Color.cadencePrimary)
        } else {
            Button {
                preselectedSharedFriendId = nil
                showCreateSharedSheet = true
            } label: {
                Label("Create habit with friends", systemImage: "plus.circle.fill")
                    .font(.subheadline.bold())
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
            }
            .buttonStyle(.borderedProminent)
            .tint(Color.cadencePrimary)
        }

        if !sharedInvites.isEmpty {
            sharedInvitesCard
        }

        if sharedHabits.isEmpty && sharedInvites.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Text("Start a habit together").font(.subheadline.bold())
                Text("Create any habit to do with a friend on iPhone or Android â€” and add more people to the group anytime later. App blocking is never required.")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.cadenceSurface)
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.cadenceOutline))
            .cornerRadius(14)
        } else {
            ForEach(sharedHabits) { sh in
                sharedHabitCard(sh)
            }
        }
    }

    private func sharedHabitCard(_ sh: CloudSharedHabit) -> some View {
        let today = store.todayIso()
        let localLinked = store.state.habits.first(where: { $0.cloudSharedHabitId == sh.id })
        let localDone = localLinked != nil && store.isCompleted(localLinked!.id, dateIso: today)
        let myDone = sh.myDoneToday || localDone
        let needsProof = localLinked != nil && store.requiresProofToComplete(localLinked!.id, dateIso: today)

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(sh.name).font(.subheadline.bold())
                    HStack(spacing: 10) {
                        Label("\(sh.groupStreak)d group streak", systemImage: "flame.fill")
                            .font(.caption2.monospaced())
                            .foregroundColor(Color.cadencePrimary)
                        Text("\(sh.doneTodayCount)/\(sh.memberCount) today")
                            .font(.caption2.monospaced())
                            .foregroundColor(.secondary)
                    }
                }
                Spacer()
                if myDone {
                    Label("Done", systemImage: "checkmark.circle.fill")
                        .font(.caption.bold())
                        .foregroundColor(Color.cadencePrimary)
                } else {
                    Button(needsProof ? "Prove on Today" : "Check in") {
                        let h = localLinked ?? store.ensureLocalHabitForShared(
                            sharedHabitId: sh.id,
                            name: sh.name,
                            goalType: sh.goalType,
                            target: sh.target,
                            unit: sh.unit,
                            bucket: sh.bucket,
                            schedule: sh.schedule
                        )
                        if !needsProof {
                            store.toggleBinaryHabit(h.id, dateIso: today)
                            Task {
                                _ = try? await CadenceCloudApi.syncSharedHabitCheckIn(
                                    token: store.state.cloud.token,
                                    sharedHabitId: sh.id,
                                    dayIso: today,
                                    completed: true
                                )
                                await refreshCloud()
                            }
                        }
                    }
                    .font(.caption.bold())
                    .buttonStyle(.borderedProminent)
                    .tint(Color.cadencePrimary)
                    .disabled(needsProof)
                }
            }

            Divider()

            ForEach(sh.members) { m in
                let isPending = m.status != "joined"
                HStack {
                    Image(systemName: isPending ? "clock" : (m.doneToday ? "checkmark.circle.fill" : "circle"))
                        .foregroundColor(isPending ? .secondary : (m.doneToday ? Color.cadencePrimary : Color.cadenceTertiary))
                    VStack(alignment: .leading, spacing: 1) {
                        Text(m.isMe ? "\(m.displayName) (You)" : m.displayName)
                            .font(.caption.weight(m.isMe ? .bold : .medium))
                        Text(
                            isPending ? "\(m.username) Â· Invited (waiting)" :
                            m.doneToday ? "\(m.username) Â· Done today Â· \(m.streak)d" :
                            "\(m.username) Â· Not yet today Â· \(m.streak)d"
                        )
                        .font(.caption2)
                        .foregroundColor(.secondary)
                    }
                    Spacer()
                    if !m.isMe && !isPending {
                        Button(m.doneToday ? "Cheer" : "Nudge") {
                            Task {
                                let kind = m.doneToday ? "cheer" : "nudge"
                                _ = try? await CadenceCloudApi.interactFriend(token: store.state.cloud.token, friendUserId: m.userId, kind: kind)
                                if kind == "cheer" { store.awardCloudCheerXp(friendName: m.displayName) }
                                await refreshCloud()
                            }
                        }
                        .font(.caption2.bold())
                        .buttonStyle(.bordered)
                    }
                }
            }

            HStack {
                Button {
                    inviteMoreTarget = sh
                } label: {
                    Label("Add people", systemImage: "person.badge.plus")
                        .font(.caption.bold())
                }
                .buttonStyle(.bordered)

                Spacer()

                Button("Leave") {
                    Task {
                        _ = try? await CadenceCloudApi.respondSharedHabit(token: store.state.cloud.token, sharedHabitId: sh.id, action: "leave")
                        store.unlinkSharedHabit(sh.id)
                        await refreshCloud()
                    }
                }
                .font(.caption)
                .foregroundColor(.secondary)
            }
        }
        .padding(14)
        .background(Color.cadenceSurface)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(myDone ? Color.cadencePrimary.opacity(0.55) : Color.cadenceOutline))
        .cornerRadius(14)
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
                            Text("\(e.username) Â· \(tier.name) Â· \(e.topStreak)d").font(.caption2).foregroundColor(tier.color)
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
            if let sh = try? await CadenceCloudApi.fetchSharedHabits(token: token, dayIso: store.todayIso()) {
                sharedHabits = sh.joined
                sharedInvites = sh.invites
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
                    TextField("Username (3â€“20 chars)", text: $handle)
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

struct CreateSharedHabitSheet: View {
    @EnvironmentObject var store: CadenceStore
    @Environment(\.dismiss) private var dismiss
    let acceptedFriends: [CloudFriendItem]
    let preselectedFriendId: String?
    var onCreated: () -> Void

    @State private var createMode = 0 // 0=New habit, 1=Existing habit
    @State private var name = ""
    @State private var type: GoalType = .binary
    @State private var target = 10
    @State private var unit = "min"
    @State private var existingHabitId = ""
    @State private var selectedFriendIds: Set<String> = []
    @State private var saving = false
    @State private var errorMsg: String? = nil

    var body: some View {
        NavigationStack {
            Form {
                if !store.state.habits.isEmpty {
                    Picker("Source", selection: $createMode) {
                        Text("New habit").tag(0)
                        Text("Existing habit").tag(1)
                    }
                    .pickerStyle(.segmented)
                }

                if createMode == 0 || store.state.habits.isEmpty {
                    Section("Habit details") {
                        TextField("Habit name (e.g. Gym, Read 20 pages)", text: $name)
                        Picker("Type", selection: $type) {
                            ForEach(GoalType.allCases) { g in Text(g.shortLabel).tag(g) }
                        }
                        if type == .quantitative || type == .timed || type == .quitCap {
                            Stepper("Target: \(target)", value: $target, in: 1...240)
                            TextField("Unit (e.g. min, pages)", text: $unit)
                        }
                    }
                } else {
                    Section("Pick one of your habits") {
                        ForEach(store.state.habits) { h in
                            Button {
                                existingHabitId = h.id
                            } label: {
                                HStack {
                                    Text(h.name).foregroundColor(.primary)
                                    Spacer()
                                    if existingHabitId == h.id {
                                        Image(systemName: "checkmark").foregroundColor(Color.cadencePrimary)
                                    }
                                }
                            }
                        }
                    }
                }

                Section {
                    if acceptedFriends.isEmpty {
                        Text("No accepted friends yet â€” you can still create this shared habit now and tap \"Add people\" once friends accept your request!")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    } else {
                        ForEach(acceptedFriends) { f in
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
                    }
                } header: {
                    Text("Invite friends (iPhone or Android)")
                } footer: {
                    Text("You can always add more people to this shared habit after creating it. App blocking is never required.")
                }

                if let err = errorMsg {
                    Section {
                        Text(err).font(.caption).foregroundColor(.red)
                    }
                }
            }
            .navigationTitle("Create shared habit")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(saving ? "Creating..." : "Create") {
                        Task { await create() }
                    }
                    .disabled(saving || ((createMode == 0 || store.state.habits.isEmpty) ? name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty : existingHabitId.isEmpty))
                }
            }
            .onAppear {
                if let pre = preselectedFriendId { selectedFriendIds.insert(pre) }
                if existingHabitId.isEmpty {
                    existingHabitId = store.state.habits.first(where: { $0.cloudSharedHabitId == nil })?.id ?? store.state.habits.first?.id ?? ""
                }
            }
        }
    }

    private func create() async {
        saving = true
        errorMsg = nil
        let isNew = createMode == 0 || store.state.habits.isEmpty
        let chosenExisting = store.state.habits.first(where: { $0.id == existingHabitId })
        let finalName = isNew ? String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(MAX_HABIT_NAME_LENGTH)) : (chosenExisting?.name ?? "")
        let finalType = isNew ? type : (chosenExisting?.type ?? .binary)
        let finalTarget = isNew ? (type == .binary ? 1 : (type == .quitAbstain ? 0 : target)) : (chosenExisting?.target ?? 1)
        let finalUnit = isNew ? (unit.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "done" : unit) : (chosenExisting?.unit ?? "done")
        let finalBucket = isNew ? TimeBucket.anytime : (chosenExisting?.bucket ?? .anytime)
        let finalSchedule = isNew ? ScheduleKind.daily : (chosenExisting?.schedule ?? .daily)

        do {
            let res = try await CadenceCloudApi.createSharedHabit(
                token: store.state.cloud.token,
                name: finalName,
                goalType: finalType.rawValue,
                target: finalTarget,
                unit: finalUnit,
                bucket: finalBucket.rawValue,
                schedule: finalSchedule.rawValue,
                friendUserIds: Array(selectedFriendIds)
            )
            if isNew {
                store.addHabit(
                    name: finalName,
                    type: finalType,
                    target: finalTarget,
                    unit: finalUnit,
                    bucket: finalBucket,
                    schedule: finalSchedule,
                    cloudSharedHabitId: res.sharedHabitId
                )
            } else if let ex = chosenExisting {
                store.linkHabitToSharedCloud(habitId: ex.id, sharedHabitId: res.sharedHabitId)
            }
            onCreated()
            dismiss()
        } catch {
            errorMsg = error.localizedDescription
        }
        saving = false
    }
}

struct InviteMoreSharedSheet: View {
    @EnvironmentObject var store: CadenceStore
    @Environment(\.dismiss) private var dismiss
    let sharedHabit: CloudSharedHabit
    let acceptedFriends: [CloudFriendItem]
    var onInvited: () -> Void

    @State private var selectedIds: Set<String> = []
    @State private var handleInput = ""
    @State private var inviting = false
    @State private var msg: String? = nil

    private var eligibleFriends: [CloudFriendItem] {
        let existing = Set(sharedHabit.members.map { $0.userId })
        return acceptedFriends.filter { !existing.contains($0.userId) }
    }

    var body: some View {
        NavigationStack {
            Form {
                if !eligibleFriends.isEmpty {
                    Section("Tap accepted friends to add") {
                        ForEach(eligibleFriends) { f in
                            let picked = selectedIds.contains(f.userId)
                            Button {
                                if picked { selectedIds.remove(f.userId) } else { selectedIds.insert(f.userId) }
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
                    }
                } else {
                    Section {
                        Text("All your current accepted friends are already in this habit! Add a new friend first via \"Add @friend\" or type an accepted friend's @username below.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }

                Section("Or invite by @username") {
                    TextField("Accepted friend's @username", text: $handleInput)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    if let msg {
                        Text(msg).font(.caption).foregroundColor(Color.cadenceTertiary)
                    }
                }
            }
            .navigationTitle("Add to \(sharedHabit.name)")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(inviting ? "Inviting..." : "Invite") {
                        Task { await invite() }
                    }
                    .disabled(inviting || (selectedIds.isEmpty && handleInput.trimmingCharacters(in: .whitespacesAndNewlines).count < 3))
                }
            }
        }
    }

    private func invite() async {
        inviting = true
        msg = nil
        do {
            _ = try await CadenceCloudApi.inviteToSharedHabit(
                token: store.state.cloud.token,
                sharedHabitId: sharedHabit.id,
                friendUserIds: Array(selectedIds),
                username: handleInput
            )
            onInvited()
            dismiss()
        } catch {
            msg = error.localizedDescription
        }
        inviting = false
    }
}
