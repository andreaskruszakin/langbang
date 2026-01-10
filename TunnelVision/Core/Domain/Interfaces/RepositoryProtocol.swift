import Foundation

public protocol RepositoryProtocol {
    func insertComment(
        postId: UUID,
        userId: UUID,
        text: String,
        visionCaptureId: UUID?
    ) async throws -> CommentRow

    func fetchPost(id: UUID) async throws -> PostRow
    
    func fetchPosts(userId: UUID, captureId: UUID) async throws -> [PostRow]

    func fetchRecentLikes(ownerId: UUID, since: Date) async throws -> [ActivityLikeRow]
    func fetchRecentComments(ownerId: UUID, since: Date) async throws -> [ActivityCommentRow]
    func fetchRecentBoosts(ownerId: UUID, since: Date) async throws -> [ActivityBoostRow]

    func createLike(postId: UUID, userId: UUID) async throws -> DBLike
    
    func deleteLike(postId: UUID, userId: UUID) async throws

    func checkLikeExists(postId: UUID?, visionCaptureId: UUID?, userId: UUID) async throws -> Bool

    func insertLike(postId: UUID, userId: UUID, visionCaptureId: UUID?) async throws

    func deleteLike(postId: UUID?, visionCaptureId: UUID?, userId: UUID) async throws

    func fetchLikeInfo(postId: UUID?, visionCaptureId: UUID?, userId: UUID) async throws -> (count: Int, isLiked: Bool)

    func fetchLikes(postId: UUID, limit: Int) async throws -> [DBLike]

    func insertPost(
        userId: UUID,
        visionId: UUID,
        backURL: String,
        frontURL: String?,
        expiresAt: String?,
        visionCaptureId: UUID?
    ) async throws

    func fetchPosts(
        visionId: UUID?,
        userId: UUID?,
        userIds: [UUID]?,
        startAt: Date?,
        endAt: Date?,
        limit: Int,
        offset: Int
    ) async throws -> [PostRow]

    func deletePost(postId: UUID) async throws

    func uploadPostImage(path: String, data: Data, contentType: String, cacheControl: String) async throws
    func getPostImageURL(path: String) throws -> URL
    func deletePostImage(path: String) async throws

    func fetchPostLikers(postId: UUID?, visionCaptureId: UUID?, limit: Int) async throws -> [UserProfileRow]

    func fetchComments(
        postId: UUID,
        visionCaptureId: UUID?,
        beforeCreatedAtISO: String?,
        limit: Int
    ) async throws -> [CommentWithProfileRow]

    func countComments(
        postId: UUID,
        visionCaptureId: UUID?
    ) async throws -> Int

    func deleteComment(
        commentId: UUID,
        userId: UUID
    ) async throws

    func fetchUserProfile(id: UUID) async throws -> UserProfileRow
    func fetchUserProfiles(ids: [UUID]) async throws -> [UserProfileRow]
    func fetchFullProfiles(ids: [UUID]) async throws -> [UserProfileRow]

    func updateProfileDisplayName(userId: UUID, displayName: String) async throws
    func updateProfileUsername(userId: UUID, username: String) async throws
    func updateProfile(userId: UUID, username: String, displayName: String) async throws
    func updateProfileShowHabits(userId: UUID, show: Bool) async throws
    func insertProfile(userId: UUID, username: String, displayName: String) async throws
    func updateProfileImageUrl(userId: UUID, url: String) async throws
    func checkProfileExists(userId: UUID) async throws -> Bool
    func checkUsernameAvailable(username: String) async throws -> Bool

    func uploadProfileImage(path: String, data: Data, contentType: String, cacheControl: String) async throws
    func getProfileImageURL(path: String) async throws -> URL

    func startHabitOccurrence(habitId: UUID, dayKey: String, startAt: Date) async throws
    
    func fetchScheduleHabits(userId: UUID) async throws -> [ScheduleHabitRow]
    func fetchActiveTimerOccurrences(userId: UUID) async throws -> [TimerOccurrenceRow]
    func upsertHabitProgress(
        habitId: UUID,
        dayKey: String,
        value: Double,
        unit: String,
        completed: Bool
    ) async throws
    
    func fetchHabitOccurrences(habitId: UUID, fromDayKey: String, toDayKey: String) async throws -> [HabitOccurrenceRow]

    public func upsertHabitOccurrence(habitId: UUID, dayKey: String, startAt: Date?) async throws -> HabitOccurrenceRow

    public func updateHabitOccurrenceTimes(id: UUID, startAt: Date?, endAt: Date?) async throws -> HabitOccurrenceRow

    func deleteHabitOccurrence(id: UUID) async throws

    func fetchUserStats(userId: UUID) async throws -> UserStats?

    func updateUserStats(userId: UUID, stats: UserStats) async throws
    func fetchProfileLite(userId: UUID) async throws -> UserProfileRow?

    func fetchHabitsHeader(ids: Set<UUID>) async throws -> [HabitHeaderRow]
    func fetchHabitsByUser(userIds: [UUID]) async throws -> [HabitHeaderRow]
    func fetchHabits(userId: UUID) async throws -> [HabitRow]
    func fetchScheduleHabits(userId: UUID) async throws -> [ScheduleHabitRow]
    func fetchDBHabits(userId: UUID, limit: Int?) async throws -> [DBHabit]
    func countHabits(userId: UUID) async throws -> Int
    func countHabitsInVision(userId: UUID, visionGroupId: UUID) async throws -> Int
    func fetchHabitsInVision(userId: UUID, visionGroupId: UUID) async throws -> [DBHabit]
    func migrateHabitsToVision(userId: UUID, fromOldVisionId: UUID, toNewVisionId: UUID) async throws -> Int
    func countVisions(userId: UUID) async throws -> Int

    func fetchVisionPostsLite(userId: UUID, startAt: Date, endAt: Date) async throws -> [VisionPostLiteRow]

    func upsertVisionGroup(id: UUID?, userId: UUID, name: String, emoji: String) async throws -> UUID

    func replaceVisionGroupBlocks(visionGroupId: UUID, blocks: [(itemType: String, identifiers: [String])]) async throws

    func fetchVisionGroupBlocks(visionGroupId: UUID) async throws -> [VisionGroupBlockRow]

    func deleteVisionGroup(id: UUID) async throws

    func fetchWeeklyHabitProgress(userIds: [UUID], startKey: String, endKey: String) async throws -> [HabitProgressRow]
    func fetchHabitVisionGroups(userId: UUID) async throws -> [HabitVisionGroupRow]
    func fetchHabitVisionGroups(habitIds: [UUID]) async throws -> [HabitVisionGroupRow]

    func fetchLeaderboardProfiles(userIds: [UUID]) async throws -> [LeaderboardProfileRow]

    func fetchAcceptedFriends(userId: UUID) async throws -> [FriendshipRow]
    
    func fetchHabitStatuses(userIds: [UUID], dayKey: String) async throws -> [HabitStatusRow]
    
    func fetchHabitStatuses(
        userIds: [UUID],
        completed: Bool,
        startDate: String,
        endDate: String
    ) async throws -> [HabitStatusRow]

    func fetchBoostsByUsers(userIds: [UUID], dayKey: String) async throws -> [BoostFullRow]
    
    func fetchLikesByCaptures(captureIds: [UUID]) async throws -> [CaptureLikeSummaryRow]
    func fetchLikesByPosts(postIds: [UUID]) async throws -> [PostLikeSummaryRow]
    
    func updatePostCaptureId(postId: UUID, captureId: UUID) async throws
    
    func fetchVisionGroups(userId: UUID, limit: Int) async throws -> [DBVisionGroup]
    func fetchVisionGroups(userId: UUID, nameILike: String, limit: Int) async throws -> [DBVisionGroup]
    func fetchVisionGroups(userId: UUID, excludingId: UUID, limit: Int) async throws -> [DBVisionGroup]
    func insertVisionGroup(userId: UUID, name: String, emoji: String?) async throws -> DBVisionGroup
    func updateVisionGroup(id: UUID, name: String, emoji: String?) async throws -> DBVisionGroup
    
    func fetchVisionCapture(userId: UUID, visionGroupId: UUID, dayKey: String) async throws -> VisionCaptureRow?
    func upsertVisionCapture(userId: UUID, visionGroupId: UUID, dayKey: String) async throws -> VisionCaptureRow
    func fetchVisionCaptures(ids: [UUID]) async throws -> [VisionCaptureRow]
    
    func fetchCompletedDayKeys(userId: UUID, upToDayKey: String) async throws -> [String]
    func fetchHabitsDoneToday(userId: UUID) async throws -> Int
    
    func searchProfiles(query: String, limit: Int) async throws -> [UserProfileRow]
    func fetchFriendship(userId1: UUID, userId2: UUID) async throws -> DBFriend?
    func deleteFriendship(id: UUID) async throws
    func insertFriendRequest(requesterId: UUID, addresseeId: UUID, status: String) async throws
    func updateFriendshipStatus(id: UUID, status: String) async throws
    func updateFriendship(id: UUID, status: String, requesterId: UUID, addresseeId: UUID) async throws
    func createReport(reporterId: UUID, reportedUserId: UUID, reason: String, details: String?) async throws
    func fetchPendingFriendRequests(userId: UUID) async throws -> [DBFriend]

    func fetchHabitOccurrences(
        habitId: UUID,
        fromDayKey: String,
        toDayKey: String
    ) async throws -> [HabitOccurrenceRow]

    func upsertHabitOccurrence(
        habitId: UUID,
        dayKey: String,
        startAt: Date?
    ) async throws -> HabitOccurrenceRow

    func deleteHabitOccurrence(id: UUID) async throws

    public func fetchHabitBlockConfigs(habitId: UUID, active: Bool) async throws -> [HabitBlockConfigRow]

    public func deleteHabitBlockConfigs(for habitId: UUID) async throws
    public func insertHabitBlockConfigs(rows: [HabitBlockConfigRow]) async throws

    func fetchHabitOccurrencesForReconciliation(
        userId: UUID,
        todayKey: String
    ) async throws -> [HabitBlockingReconciliationRow]

    func fetchHabitFeedInProgress(
        userId: UUID,
        fromDayKey: String,
        toDayKey: String
    ) async throws -> [HabitFeedInProgressRow]

    func fetchHabitsLite(userId: UUID) async throws -> [HabitHeaderRow]

    func upsertHabitOccurrenceLite(habitId: UUID, dayKey: String) async throws -> UUID

    func fetchHabitOccurrenceId(habitId: UUID, dayKey: String) async throws -> UUID?

    func fetchHabitProgressList(occurrenceId: UUID) async throws -> [DBHabitProgress]

    func updateHabitProgress(id: UUID, value: Double, unit: String, completed: Bool, completedAt: String?) async throws -> DBHabitProgress

    func insertHabitProgress(occurrenceId: UUID, value: Double, unit: String, completed: Bool, completedAt: String?) async throws -> DBHabitProgress

    func deleteHabitProgress(occurrenceId: UUID) async throws

    func fetchHabitProgressId(occurrenceId: UUID) async throws -> UUID?

    func fetchHabitRecurrenceMeta(userId: UUID) async throws -> [HabitRecurrenceMetaRow]

    func fetchHabitRecurrenceDays(habitIds: [UUID]) async throws -> [HabitRecurrenceDayRow]

    func fetchHabitSettings(id: UUID) async throws -> HabitSettingsRow

    func updateHabitOccurrenceEndAt(id: UUID, endAt: String) async throws

    func callStartCAS(
        habitId: UUID,
        dayKey: String,
        startAt: String,
        ifMatch: Date
    ) async throws -> String

    func callProgressCAS(
        habitId: UUID,
        dayKey: String,
        value: Double,
        unit: String,
        completed: Bool,
        ifMatch: Date
    ) async throws -> String

    func callUncompleteCAS(
        habitId: UUID,
        dayKey: String,
        ifMatch: Date
    ) async throws -> String

    func updateHabitProgress(id: UUID, payload: [String: AnyCodable]) async throws

    func insertHabitProgress(
        occurrenceId: UUID,
        value: Double,
        unit: String,
        completed: Bool,
        isSkipped: Bool,
        completedAt: String?
    ) async throws

    func fetchHabitTrackGoal(habitId: UUID) async throws -> HabitTrackGoalRow?

    func fetchHabitSchedule(habitId: UUID) async throws -> HabitScheduleRow?
    func fetchHabitReminder(habitId: UUID) async throws -> HabitReminderRow?
    func fetchAllCompletedHabits(userId: UUID) async throws -> [HabitCompletionRow]
    func fetchVisionGroups(userId: UUID, orderDescending: Bool) async throws -> [DBVisionGroup]
    func fetchPublicHabits(userId: UUID) async throws -> [PublicHabitRow]
    func fetchHabitSchedules(habitIds: [String]) async throws -> [DBHabitSchedule]
    func fetchHabitTimers(habitIds: [String]) async throws -> [DBHabitTimer]
    func fetchHabitTrackGoals(habitIds: [String]) async throws -> [DBHabitTrackGoal]
    func fetchHabitRecurrences(habitIds: [String]) async throws -> [DBHabitRecurrence]
    func fetchHabitRecurrenceDays(habitIds: [String]) async throws -> [DBHabitRecurrenceDay]
    func fetchHabit(id: UUID) async throws -> HabitRow?
    func fetchDBHabit(id: UUID) async throws -> DBHabit?
    func insertHabit(payload: [String: AnyCodable]) async throws -> DBHabit
    func updateHabit(id: UUID, payload: [String: AnyCodable]) async throws -> DBHabit
    func deleteHabit(id: UUID) async throws
    func upsertHabitSchedule(habitId: UUID, fromTime: String, toTime: String) async throws
    func upsertHabitTimer(habitId: UUID, seconds: Int) async throws
    func upsertHabitTrackGoal(habitId: UUID, goalValue: Int, goalUnit: String) async throws
    func upsertHabitRecurrence(habitId: UUID, frequency: String) async throws
    func replaceHabitRecurrenceDays(habitId: UUID, dows: [Int16]) async throws
    func upsertHabitReminder(habitId: UUID, atTime: String, enabled: Bool) async throws
    func deleteHabitReminder(habitId: UUID) async throws
    func deleteAuxiliaryRows(habitId: UUID, type: String) async throws
    func fetchHabitRecurrence(habitId: UUID) async throws -> HabitRecurrenceRow?
    func fetchHabitRecurrenceDays(habitId: UUID) async throws -> [HabitRecurrenceDayRow]
    func countHabitCompletions(habitId: UUID) async throws -> Int
    func fetchHabitTimer(habitId: UUID) async throws -> HabitTimerRow?
    func fetchPercentileRank(userId: UUID) async throws -> Int?

    func queryInProgressRows(userId: UUID, fromDayKey: String, toDayKey: String) async throws -> [OccurrenceRow]
    func ensureOccurrence(habitId: UUID, dayKey: String) async throws -> UUID
    func fetchHabitsAsFallback(userId: UUID) async throws -> [HabitRow]
    func upsertHabitProgressParams(params: UpsertProgParams) async throws

    
}

public struct CaptureLikeSummaryRow: Codable {
    public let vision_capture_id: UUID
    public let user_id: UUID
}

public struct PostLikeSummaryRow: Codable {
    public let post_id: UUID
    public let user_id: UUID
}

public struct VisionCaptureRow: Codable {
    public let id: UUID
    public let user_id: UUID
    public let vision_group_id: UUID
    public let day_key: String
    public let created_at: Date?
    
    public init(id: UUID, user_id: UUID, vision_group_id: UUID, day_key: String, created_at: Date?) {
        self.id = id
        self.user_id = user_id
        self.vision_group_id = vision_group_id
        self.day_key = day_key
        self.created_at = created_at
    }
}
