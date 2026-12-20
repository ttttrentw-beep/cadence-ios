import Foundation

// MARK: - Shared API DTOs (100% compatible with cadence-habits-api.netlify.app & Android v1.9)

struct UsernameCheckResponse: Codable {
    var valid: Bool = false
    var available: Bool = false
    var username: String? = nil
    var error: String? = nil
}

struct RegisterResponse: Codable {
    var userId: String = ""
    var username: String = ""
    var displayName: String = ""
    var token: String = ""
    var error: String? = nil
}

struct UpdateProfileResponse: Codable {
    var userId: String = ""
    var username: String = ""
    var displayName: String = ""
    var error: String? = nil
}

struct SyncResponse: Codable {
    var ok: Bool = false
    var totalXp: Int = 0
    var weeklyXp: Int = 0
    var globalRank: Int = 1
    var totalPlayers: Int = 1
    var error: String? = nil
}

struct CloudFriendItem: Codable, Identifiable {
    var friendshipId: Int = 0
    var userId: String = ""
    var username: String = ""
    var displayName: String = ""
    var totalXp: Int = 0
    var weeklyXp: Int = 0
    var topStreak: Int = 0
    var doneToday: Int = 0
    var sharedHabitName: String = ""
    var cheeredToday: Bool = false
    var nudgedToday: Bool = false
    var unreadChatCount: Int = 0

    var id: String { userId }
}

struct CloudFriendRequestItem: Codable, Identifiable {
    var requestId: Int = 0
    var userId: String = ""
    var username: String = ""
    var displayName: String = ""
    var totalXp: Int? = 0
    var sharedHabitName: String = ""

    var id: Int { requestId }
}

struct CloudReceivedInteraction: Codable, Identifiable {
    var fromUsername: String = ""
    var fromDisplayName: String = ""
    var kind: String = ""

    var id: String { "\(fromUsername)-\(kind)" }
}

struct CloudFriendActivityEvent: Codable, Identifiable {
    var username: String = ""
    var displayName: String = ""
    var kind: String = ""
    var appName: String = ""
    var habitName: String = ""
    var detail: String = ""

    var id: String { "\(username)-\(kind)-\(habitName)-\(detail)" }
}

struct CloudFriendsPayload: Codable {
    var friends: [CloudFriendItem] = []
    var incoming: [CloudFriendRequestItem] = []
    var outgoing: [CloudFriendRequestItem] = []
    var receivedToday: [CloudReceivedInteraction] = []
    var friendEvents: [CloudFriendActivityEvent] = []
    var pendingProofCount: Int = 0
    var pendingSharedInviteCount: Int? = 0
    var error: String? = nil
}

struct CloudSharedHabitMember: Codable, Identifiable {
    var userId: String = ""
    var username: String = ""
    var displayName: String = ""
    var status: String = "joined"
    var doneToday: Bool = false
    var streak: Int = 0
    var isMe: Bool = false

    var id: String { userId }
}

struct CloudSharedHabit: Codable, Identifiable {
    var id: Int = 0
    var name: String = ""
    var goalType: String = "BINARY"
    var target: Int = 1
    var unit: String = "done"
    var bucket: String = "ANYTIME"
    var schedule: String = "DAILY"
    var creatorId: String = ""
    var creatorUsername: String = ""
    var creatorDisplayName: String = ""
    var groupStreak: Int = 0
    var doneTodayCount: Int = 0
    var memberCount: Int = 1
    var myDoneToday: Bool = false
    var members: [CloudSharedHabitMember] = []
}

struct CloudSharedHabitInvite: Codable, Identifiable {
    var id: Int = 0
    var name: String = ""
    var goalType: String = "BINARY"
    var target: Int = 1
    var unit: String = "done"
    var bucket: String = "ANYTIME"
    var schedule: String = "DAILY"
    var invitedByUsername: String = ""
    var invitedByDisplayName: String = ""
    var memberCount: Int = 1
    var memberNames: [String] = []
}

struct CloudSharedHabitsResponse: Codable {
    var joined: [CloudSharedHabit] = []
    var invites: [CloudSharedHabitInvite] = []
    var error: String? = nil
}

struct CloudSharedHabitCreateResponse: Codable {
    var ok: Bool = false
    var sharedHabitId: Int = 0
    var name: String = ""
    var goalType: String = "BINARY"
    var target: Int = 1
    var unit: String = "done"
    var bucket: String = "ANYTIME"
    var schedule: String = "DAILY"
    var invitedCount: Int = 0
    var error: String? = nil
}

struct CloudSharedHabitInviteResponse: Codable {
    var ok: Bool = false
    var addedCount: Int = 0
    var message: String? = nil
    var error: String? = nil
}

struct CloudSharedHabitSpec: Codable {
    var id: Int = 0
    var name: String = ""
    var goalType: String = "BINARY"
    var target: Int = 1
    var unit: String = "done"
    var bucket: String = "ANYTIME"
    var schedule: String = "DAILY"
}

struct CloudSharedHabitRespondResponse: Codable {
    var ok: Bool = false
    var status: String = ""
    var habit: CloudSharedHabitSpec? = nil
    var error: String? = nil
}

struct FriendRequestActionResponse: Codable {
    var status: String? = ""
    var username: String? = ""
    var displayName: String? = ""
    var message: String? = ""
    var error: String? = nil
}

struct GlobalLeaderboardEntry: Codable, Identifiable {
    var rank: Int = 1
    var userId: String = ""
    var username: String = ""
    var displayName: String = ""
    var weeklyXp: Int = 0
    var totalXp: Int = 0
    var topStreak: Int = 0
    var doneToday: Int = 0
    var isMe: Bool = false

    var id: String { userId }
}

struct GlobalLeaderboardResponse: Codable {
    var weekIso: String = ""
    var totalPlayers: Int = 0
    var myRank: Int? = nil
    var entries: [GlobalLeaderboardEntry] = []
    var error: String? = nil
}

struct AiProofVerifyResponse: Codable {
    var ok: Bool = false
    var approved: Bool = false
    var confidence: Int = 0
    var verdict: String = ""
    var reason: String = ""
    var gatewayUnavailable: Bool? = false
    var error: String? = nil
}

struct FriendProofSubmitResponse: Codable {
    var ok: Bool = false
    var requestId: Int = 0
    var status: String = ""
    var reviewerUsername: String = ""
    var reviewerDisplayName: String = ""
    var error: String? = nil
}

struct IncomingProofRequest: Codable, Identifiable {
    var requestId: Int = 0
    var fromUserId: String = ""
    var fromUsername: String = ""
    var fromDisplayName: String = ""
    var habitId: String = ""
    var habitName: String = ""
    var appName: String = ""
    var note: String = ""
    var imageBase64: String = ""
    var status: String = "pending"
    var createdAt: String = ""

    var id: Int { requestId }
}

struct OutgoingProofRequest: Codable, Identifiable {
    var requestId: Int = 0
    var reviewerUserId: String = ""
    var reviewerUsername: String = ""
    var reviewerDisplayName: String = ""
    var habitId: String = ""
    var habitName: String = ""
    var appName: String = ""
    var note: String = ""
    var status: String = "pending"
    var reviewerNote: String = ""
    var createdAt: String = ""

    var id: Int { requestId }
}

struct CloudProofListResponse: Codable {
    var incoming: [IncomingProofRequest] = []
    var outgoing: [OutgoingProofRequest] = []
    var error: String? = nil
}

struct CloudChatMessage: Codable, Identifiable, Equatable {
    var id: Int
    var senderId: String
    var recipientId: String
    var body: String
    var isMe: Bool
    var createdAt: String
}

struct CloudChatMessagesResponse: Codable {
    var messages: [CloudChatMessage] = []
    var error: String? = nil
}

struct CloudChatSendResponse: Codable {
    var ok: Bool = false
    var message: CloudChatMessage? = nil
    var error: String? = nil
}

struct ApiBasicResponse: Codable {
    var ok: Bool? = false
    var error: String? = nil
}

enum CloudError: LocalizedError {
    case message(String, Int)

    var errorDescription: String? {
        switch self {
        case .message(let msg, _): return msg
        }
    }

    var statusCode: Int {
        switch self {
        case .message(_, let code): return code
        }
    }
}

/// Shared HTTPS client connecting iOS directly to the same Netlify + Postgres backend as Android.
enum CadenceCloudApi {
    static let baseURL = "https://cadence-habits-api.netlify.app"

    private static let reserved: Set<String> = [
        "admin", "administrator", "root", "system", "support", "cadence",
        "moderator", "staff", "null", "undefined", "select", "drop",
        "delete", "insert", "update", "script", "api", "health", "leaderboard",
    ]

    static func validateUsernameLocal(_ raw: String) -> String? {
        let clean = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "^@+", with: "", options: .regularExpression)
            .lowercased()
        if clean.count < 3 || clean.count > 20 {
            return "Username must be 3 to 20 characters."
        }
        let pattern = "^[a-z0-9][a-z0-9_.]{2,19}$"
        if clean.range(of: pattern, options: .regularExpression) == nil {
            return "Only lowercase letters, numbers, _ and . allowed (start with letter/number)."
        }
        if clean.contains("..") || clean.hasSuffix(".") || clean.hasSuffix("_") {
            return "Cannot contain consecutive dots or end with punctuation."
        }
        if reserved.contains(clean) {
            return "That username is reserved."
        }
        return nil
    }

    static func cleanHandle(_ raw: String) -> String {
        raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "^@+", with: "", options: .regularExpression)
            .lowercased()
    }

    static func checkUsername(_ raw: String) async throws -> UsernameCheckResponse {
        if let err = validateUsernameLocal(raw) {
            return UsernameCheckResponse(valid: false, available: false, error: err)
        }
        let clean = cleanHandle(raw)
        let q = clean.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? clean
        return try await request("GET", path: "/api/username-check?u=\(q)", body: nil, token: nil)
    }

    static func register(
        username: String,
        displayName: String,
        totalXp: Int,
        weeklyXp: Int,
        topStreak: Int,
        doneToday: Int
    ) async throws -> RegisterResponse {
        if let err = validateUsernameLocal(username) {
            throw CloudError.message(err, 400)
        }
        let body: [String: Any] = [
            "username": cleanHandle(username),
            "displayName": String(displayName.trimmingCharacters(in: .whitespacesAndNewlines).prefix(28)),
            "totalXp": max(0, totalXp),
            "weeklyXp": max(0, weeklyXp),
            "topStreak": max(0, topStreak),
            "doneToday": max(0, doneToday),
        ]
        return try await request("POST", path: "/api/auth/register", body: body, token: nil)
    }

    static func updateProfile(token: String, username: String, displayName: String) async throws -> UpdateProfileResponse {
        if let err = validateUsernameLocal(username) {
            throw CloudError.message(err, 400)
        }
        let body: [String: Any] = [
            "username": cleanHandle(username),
            "displayName": String(displayName.trimmingCharacters(in: .whitespacesAndNewlines).prefix(28)),
        ]
        return try await request("POST", path: "/api/profile/username", body: body, token: token)
    }

    static func syncStats(
        token: String,
        totalXp: Int,
        weeklyXp: Int,
        topStreak: Int,
        doneToday: Int,
        consistencyScore: Int
    ) async throws -> SyncResponse {
        let body: [String: Any] = [
            "totalXp": max(0, totalXp),
            "weeklyXp": max(0, weeklyXp),
            "topStreak": max(0, topStreak),
            "doneToday": max(0, doneToday),
            "consistencyScore": max(0, min(100, consistencyScore)),
        ]
        return try await request("POST", path: "/api/sync", body: body, token: token)
    }

    static func fetchFriends(token: String) async throws -> CloudFriendsPayload {
        try await request("GET", path: "/api/friends", body: nil, token: token)
    }

    static func sendFriendRequest(token: String, username: String, sharedHabitName: String = "") async throws -> FriendRequestActionResponse {
        if let err = validateUsernameLocal(username) {
            throw CloudError.message(err, 400)
        }
        let body: [String: Any] = [
            "username": cleanHandle(username),
            "sharedHabitName": String(sharedHabitName.trimmingCharacters(in: .whitespacesAndNewlines).prefix(40)),
        ]
        return try await request("POST", path: "/api/friends/request", body: body, token: token)
    }

    static func respondFriendRequest(token: String, requestId: Int, accept: Bool) async throws -> ApiBasicResponse {
        let body: [String: Any] = ["requestId": requestId, "action": accept ? "accept" : "decline"]
        return try await request("POST", path: "/api/friends/respond", body: body, token: token)
    }

    static func removeFriendship(token: String, friendshipId: Int) async throws -> ApiBasicResponse {
        try await request("POST", path: "/api/friends/remove", body: ["friendshipId": friendshipId], token: token)
    }

    static func interactFriend(token: String, friendUserId: String, kind: String) async throws -> ApiBasicResponse {
        try await request("POST", path: "/api/friends/interact", body: ["friendUserId": friendUserId, "kind": kind], token: token)
    }

    static func fetchGlobalLeaderboard(token: String?) async throws -> GlobalLeaderboardResponse {
        try await request("GET", path: "/api/leaderboard/global", body: nil, token: token)
    }

    static func verifyPhotoProof(
        token: String?,
        habitName: String,
        habitTarget: String,
        appName: String,
        note: String,
        imageBase64: String
    ) async throws -> AiProofVerifyResponse {
        let body: [String: Any] = [
            "habitName": String(habitName.prefix(50)),
            "habitTarget": String(habitTarget.prefix(30)),
            "appName": String(appName.prefix(40)),
            "note": String(note.prefix(180)),
            "imageBase64": imageBase64,
            "mimeType": "image/jpeg",
        ]
        return try await request("POST", path: "/api/proof/verify", body: body, token: token, timeout: 30)
    }

    static func submitFriendProof(
        token: String,
        reviewerUserId: String,
        habitId: String,
        habitName: String,
        appName: String,
        note: String,
        imageBase64: String
    ) async throws -> FriendProofSubmitResponse {
        let body: [String: Any] = [
            "reviewerUserId": reviewerUserId,
            "habitId": habitId,
            "habitName": String(habitName.prefix(50)),
            "appName": String(appName.prefix(40)),
            "note": String(note.prefix(180)),
            "imageBase64": imageBase64,
        ]
        return try await request("POST", path: "/api/proof/submit", body: body, token: token, timeout: 18)
    }

    static func fetchProofRequests(token: String) async throws -> CloudProofListResponse {
        try await request("GET", path: "/api/proof/list", body: nil, token: token, timeout: 14)
    }

    static func decideFriendProof(token: String, requestId: Int, approve: Bool, reason: String = "") async throws -> ApiBasicResponse {
        let body: [String: Any] = [
            "requestId": requestId,
            "action": approve ? "approve" : "reject",
            "reason": String(reason.prefix(120)),
        ]
        return try await request("POST", path: "/api/proof/decide", body: body, token: token)
    }

    static func sendAccountabilityPing(token: String, kind: String, appName: String, habitName: String, detail: String = "") async throws -> ApiBasicResponse {
        let body: [String: Any] = [
            "kind": kind,
            "appName": String(appName.prefix(40)),
            "habitName": String(habitName.prefix(50)),
            "detail": String(detail.prefix(140)),
        ]
        return try await request("POST", path: "/api/accountability/ping", body: body, token: token)
    }

    static func fetchChatMessages(token: String, friendUserId: String, sinceId: Int = 0) async throws -> CloudChatMessagesResponse {
        let q = friendUserId.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? friendUserId
        return try await request("GET", path: "/api/chat/messages?friendUserId=\(q)&sinceId=\(sinceId)", body: nil, token: token)
    }

    static func sendChatMessage(token: String, friendUserId: String, body: String) async throws -> CloudChatSendResponse {
        let clean = String(body.trimmingCharacters(in: .whitespacesAndNewlines).prefix(400))
        if clean.isEmpty {
            throw CloudError.message("Message cannot be empty.", 400)
        }
        return try await request("POST", path: "/api/chat/send", body: ["friendUserId": friendUserId, "body": clean], token: token)
    }

    static func fetchSharedHabits(token: String, dayIso: String) async throws -> CloudSharedHabitsResponse {
        let q = dayIso.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? dayIso
        return try await request("GET", path: "/api/shared-habits?dayIso=\(q)", body: nil, token: token)
    }

    static func createSharedHabit(
        token: String,
        name: String,
        goalType: String,
        target: Int,
        unit: String,
        bucket: String,
        schedule: String,
        friendUserIds: [String]
    ) async throws -> CloudSharedHabitCreateResponse {
        let clean = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(MAX_HABIT_NAME_LENGTH))
        if clean.isEmpty {
            throw CloudError.message("Habit name is required.", 400)
        }
        let body: [String: Any] = [
            "name": clean,
            "goalType": goalType,
            "target": max(0, min(1000, target)),
            "unit": String(unit.trimmingCharacters(in: .whitespacesAndNewlines).prefix(16)),
            "bucket": bucket,
            "schedule": schedule,
            "friendUserIds": Array(Set(friendUserIds)).prefix(20).map { $0 },
        ]
        return try await request("POST", path: "/api/shared-habits/create", body: body, token: token)
    }

    static func inviteToSharedHabit(
        token: String,
        sharedHabitId: Int,
        friendUserIds: [String] = [],
        username: String = ""
    ) async throws -> CloudSharedHabitInviteResponse {
        let body: [String: Any] = [
            "sharedHabitId": sharedHabitId,
            "friendUserIds": Array(Set(friendUserIds)).prefix(20).map { $0 },
            "username": cleanHandle(username),
        ]
        return try await request("POST", path: "/api/shared-habits/invite", body: body, token: token)
    }

    static func respondSharedHabit(
        token: String,
        sharedHabitId: Int,
        action: String
    ) async throws -> CloudSharedHabitRespondResponse {
        let body: [String: Any] = [
            "sharedHabitId": sharedHabitId,
            "action": action,
        ]
        return try await request("POST", path: "/api/shared-habits/respond", body: body, token: token)
    }

    static func syncSharedHabitCheckIn(
        token: String,
        sharedHabitId: Int,
        dayIso: String,
        completed: Bool
    ) async throws -> ApiBasicResponse {
        let body: [String: Any] = [
            "sharedHabitId": sharedHabitId,
            "dayIso": String(dayIso.prefix(12)),
            "completed": completed,
        ]
        return try await request("POST", path: "/api/shared-habits/checkin", body: body, token: token)
    }

    private static func request<T: Decodable>(
        _ method: String,
        path: String,
        body: [String: Any]?,
        token: String?,
        timeout: TimeInterval = 10
    ) async throws -> T {
        guard let url = URL(string: "\(baseURL)\(path)") else {
            throw CloudError.message("Invalid API URL", 0)
        }
        var req = URLRequest(url: url, timeoutInterval: timeout)
        req.httpMethod = method
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        if let token, !token.isEmpty {
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        if let body {
            req.setValue("application/json; charset=utf-8", forHTTPHeaderField: "Content-Type")
            req.httpBody = try JSONSerialization.data(withJSONObject: body)
        }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: req)
        } catch {
            throw CloudError.message("No internet connection — using offline mode.", 0)
        }

        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
        if (200...299).contains(code) {
            return try JSONDecoder().decode(T.self, from: data)
        } else {
            let parsedErr = (try? JSONDecoder().decode(ApiBasicResponse.self, from: data))?.error
            throw CloudError.message(parsedErr ?? "Server error (\(code))", code)
        }
    }
}
