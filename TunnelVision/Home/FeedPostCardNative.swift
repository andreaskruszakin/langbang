import SwiftUI

@available(*, deprecated, message: "Replaced by VisionPostRow in Home feed")
struct NativeFeedPostCard: View {
    let post: SupabaseManager.PostModel
    var onUserTap: ((UUID) -> Void)? = nil

    @EnvironmentObject private var supabaseManager: SupabaseManager

    // Images
    @State private var backImage: UIImage?
    @State private var frontImage: UIImage?
    @State private var avatarImage: UIImage?

    // Header
    @State private var userName: String = ""
    @State private var timeAgo: String = ""
    @State private var caption: String = ""
    @State private var visionTitle: String = ""

    // Likes
    @State private var isLikedByUser: Bool = false
    @State private var likeCount: Int = 0

    // Comments preview
    @State private var c1User: String? = nil
    @State private var c1Text: String? = nil
    @State private var c2User: String? = nil
    @State private var c2Text: String? = nil
    @State private var hasComments: Bool = false

    // Navigation
    @State private var showComments: Bool = false

    // Gesture throttle
    @State private var likeTapLocked: Bool = false
    // Flame animation trigger
    @State private var flameEffectTick: Int = 0
    // Floating flames particles
    @State private var flameParticles: [FlameParticle] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Header
            Button(action: { onUserTap?(post.user_id) }) {
                HStack(spacing: 8) {
                if let avatarImage {
                    Image(uiImage: avatarImage)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 35, height: 35)
                        .clipShape(RoundedRectangle(cornerRadius: 999, style: .circular))
                } else {
                    Color.gray.opacity(0.3)
                        .overlay(Image(systemName: "person.fill").foregroundColor(.white))
                        .frame(width: 35, height: 35)
                        .clipShape(RoundedRectangle(cornerRadius: 999, style: .circular))
                }
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 4) {
                        Text(userName)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.white)
                            .fixedSize()
                        Text("•")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.gray)
                            .fixedSize()
                        Text(timeAgo)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.gray)
                            .fixedSize()
                    }
                    Text(caption.isEmpty ? visionTitle : caption)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.gray)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 2)
                }
                .padding(.vertical, 2)
                Spacer()
                }
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 16)

            // Photo area
            ZStack(alignment: .topLeading) {
                // Back image
                Group {
                    if let backImage {
                        Image(uiImage: backImage)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                    } else {
                        Color(red: 0.12, green: 0.12, blue: 0.12)
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(height: 529)
                .clipped()
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(Color(red: 0.07843, green: 0.07843, blue: 0.07843), lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: 16))

                // Front image PiP
                Group {
                    if let frontImage {
                        Image(uiImage: frontImage)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                    } else {
                        Color(red: 0.2, green: 0.2, blue: 0.2)
                    }
                }
                .frame(width: 123, height: 164)
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(Color(red: 0.07843, green: 0.07843, blue: 0.07843), lineWidth: 2)
                )
                .padding(12)

                // Bottom-right actions
                VStack(spacing: 24) {
                    Button(action: { showComments = true }) {
                        Image(systemName: "bubble.fill")
                            .font(.system(size: 25))
                            .foregroundStyle(.white)
                            .frame(width: 25, height: 25)
                    }
                    .buttonStyle(.plain)

                    Button(action: { toggleLike() }) {
                        Image(systemName: "flame.fill")
                            .font(.system(size: 25))
                            .foregroundStyle(isLikedByUser ? .orange : .white)
                            .frame(width: 25, height: 25)
                            .symbolEffect(
                                .bounce.byLayer.down,
                                options: .speed(2.0),
                                value: flameEffectTick
                            )
                    }
                    .buttonStyle(.plain)
                }
                .frame(width: 25, height: 74, alignment: .top)
                .offset(x: -12, y: -12)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)

                // Floating flames overlay
                ZStack(alignment: .topLeading) {
                    ForEach(flameParticles) { particle in
                        FlameParticleView(start: particle.origin,
                                          jitter: particle.jitter,
                                          rotation: particle.rotation,
                                          duration: particle.duration) {
                            // onComplete remove
                            if let idx = flameParticles.firstIndex(where: { $0.id == particle.id }) {
                                flameParticles.remove(at: idx)
                            }
                        }
                    }
                }
                .allowsHitTesting(false)

                // Double-tap capture with location
                DoubleTapCaptureView { point in
                    spawnFlames(at: point)
                    if !likeTapLocked {
                        likeTapLocked = true
                        toggleLike()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { likeTapLocked = false }
                    }
                }
                .background(Color.clear)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipped()
            }
            .frame(maxWidth: .infinity)
            .frame(height: 529)
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(Color(red: 0.07843, green: 0.07843, blue: 0.07843))
            )

            // View comments link
            Button(action: { showComments = true }) {
                HStack(spacing: 8) {
                    Image(systemName: "bubble")
                        .font(.system(size: 15))
                        .foregroundStyle(.gray)
                        .frame(width: 17, height: 15)
                    Text("View comments")
                        .font(.system(size: 14))
                        .foregroundStyle(.gray)
                }
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 16)

            // Top two comments
            VStack(alignment: .leading, spacing: 6) {
                if let u1 = c1User, let t1 = c1Text { commentRow(user: u1, text: t1) }
                if let u2 = c2User, let t2 = c2Text { commentRow(user: u2, text: t2) }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 4)
        }
        .background(
            NavigationLink(isActive: $showComments) {
                CommentView(postId: post.id ?? UUID())
            } label: { EmptyView() }.hidden()
        )
        .onAppear(perform: load)
    }

    private func commentRow(user: String, text: String) -> some View {
        HStack(spacing: 8) {
            Text(user)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.white)
                .fixedSize()
            Text(text)
                .font(.system(size: 14))
                .foregroundStyle(.white)
        }
    }

    private func load() {
        caption = post.caption ?? ""
        if let createdAt = post.created_at { timeAgo = Self.timeAgo(from: createdAt) } else { timeAgo = "1h" }

        Task { await loadUserName(userId: post.user_id) }
        Task { await loadVisionTitle(visionId: post.vision_id) }
        loadLikeInfo()
        loadComments()

        let backThumb = SupabaseImageURL.transformed(post.image_url_back, width: 900, quality: 65)
        ImageCache.shared.downloadAndCache(url: backThumb) { image in
            DispatchQueue.main.async { self.backImage = image }
        }
        let frontThumb = SupabaseImageURL.transformed(post.image_url_front, width: 200, quality: 60)
        ImageCache.shared.downloadAndCache(url: frontThumb) { image in
            DispatchQueue.main.async { self.frontImage = image }
        }
    }

    private func loadComments() {
        guard let postId = post.id else { return }
        supabaseManager.fetchCommentsForPost(postId: postId, limit: 2) { comments, _ in
            DispatchQueue.main.async {
                if let comments = comments, !comments.isEmpty {
                    hasComments = true
                    if let first = comments.first { c1User = first.username; c1Text = first.comment_text }
                    if comments.count > 1 { let s = comments[1]; c2User = s.username; c2Text = s.comment_text }
                } else {
                    hasComments = false
                    c1User = nil; c1Text = nil; c2User = nil; c2Text = nil
                }
            }
        }
    }

    private func loadLikeInfo() {
        guard let postId = post.id else { return }
        supabaseManager.fetchPostLikeInfo(postId: postId) { info, _ in
            DispatchQueue.main.async { if let info { likeCount = info.likeCount; isLikedByUser = info.isLikedByCurrentUser } }
        }
    }

    private func toggleLike() {
        guard let postId = post.id else { return }
        flameEffectTick &+= 1
        let target = !isLikedByUser
        isLikedByUser = target
        likeCount += target ? 1 : -1
        let action: (UUID, @escaping (Bool, String?) -> Void) -> Void = target ? supabaseManager.likePost : supabaseManager.unlikePost
        action(postId) { success, _ in
            if !success {
                DispatchQueue.main.async { self.isLikedByUser.toggle(); self.likeCount += self.isLikedByUser ? 1 : -1 }
            }
        }
    }

    private func spawnFlames(at point: CGPoint) {
        // Create 4 particles with random jitter around tap point
        let count = 4
        for _ in 0..<count {
            let dx = CGFloat.random(in: -40...40)
            let dy = CGFloat.random(in: -80...10)
            let rot = Angle.degrees(Double(Int.random(in: -40...40)))
            let duration = Double.random(in: 0.6...0.9)
            let particle = FlameParticle(id: UUID(), origin: point, jitter: CGSize(width: dx, height: dy), rotation: rot, duration: duration)
            flameParticles.append(particle)
        }
    }

    private func loadUserName(userId: UUID) async {
        do {
            let response = try await SupabaseManager.shared.client
                .from("user_profiles")
                .select("displayName, username, profile_image_url")
                .eq("id", value: userId.uuidString)
                .limit(1)
                .execute()
            if response.status == 200,
               let jsonArray = try? JSONSerialization.jsonObject(with: response.data) as? [[String: Any]],
               let first = jsonArray.first {
                let usernameRaw = (first["username"] as? String) ?? ""
                let display = (first["displayName"] as? String) ?? usernameRaw
                let avatarUrl = first["profile_image_url"] as? String
                await MainActor.run { self.userName = usernameRaw; self.caption = self.caption.isEmpty ? self.caption : self.caption }
                if let avatarUrl, !avatarUrl.isEmpty {
                    ImageCache.shared.downloadAndCache(url: avatarUrl) { image in
                        DispatchQueue.main.async { self.avatarImage = image }
                    }
                }
            }
        } catch { }
    }

    private func loadVisionTitle(visionId: UUID) async {
        do {
            let response = try await SupabaseManager.shared.client
                .from("habits")
                .select("action,title")
                .eq("id", value: visionId.uuidString)
                .limit(1)
                .execute()
            if response.status == 200,
               let arr = try? JSONSerialization.jsonObject(with: response.data) as? [[String: Any]],
               let first = arr.first {
                let action = first["action"] as? String
                let title = first["title"] as? String
                await MainActor.run { self.visionTitle = (action?.isEmpty == false ? action : title) ?? "" }
            }
        } catch { }
    }

    private static func timeAgo(from date: Date) -> String {
        let now = Date()
        let cal = Calendar.current
        let comps = cal.dateComponents([.month, .weekOfYear, .day, .hour, .minute], from: date, to: now)
        if let m = comps.month, m >= 1 { return "\(m)m" }
        if let w = comps.weekOfYear, w >= 1 { return "\(w)w" }
        if let d = comps.day, d >= 1 { return "\(d)d" }
        if let h = comps.hour, h >= 1 { return "\(h)h" }
        if let min = comps.minute, min >= 1 { return "\(min)m" }
        return "now"
    }
}

// MARK: - Floating flame particles
private struct FlameParticle: Identifiable {
    let id: UUID
    let origin: CGPoint
    let jitter: CGSize
    let rotation: Angle
    let duration: Double
}

private struct FlameParticleView: View {
    let start: CGPoint
    let jitter: CGSize
    let rotation: Angle
    let duration: Double
    var onComplete: () -> Void

    @State private var appear: Bool = false
    @State private var rise: CGFloat = 0
    @State private var alpha: Double = 1.0

    var body: some View {
        Text("🔥")
            .font(.system(size: 28))
            .fixedSize()
            .rotationEffect(rotation)
            .scaleEffect(appear ? 1.0 : 0.0)
            .opacity(alpha)
            .position(x: start.x + jitter.width, y: start.y + jitter.height + rise)
            .onAppear {
                withAnimation(.spring(response: 0.22, dampingFraction: 0.75)) { appear = true }
                withAnimation(.easeOut(duration: duration)) { rise = -80 }
                withAnimation(.easeOut(duration: duration).delay(duration * 0.3)) { alpha = 0 }
                DispatchQueue.main.asyncAfter(deadline: .now() + duration) { onComplete() }
            }
    }
}

// MARK: - Double tap capture (with location)
private struct DoubleTapCaptureView: UIViewRepresentable {
    var onDoubleTap: (CGPoint) -> Void

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .clear
        let recognizer = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleDoubleTap(_:)))
        recognizer.numberOfTapsRequired = 2
        view.addGestureRecognizer(recognizer)
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(onDoubleTap: onDoubleTap) }

    final class Coordinator: NSObject {
        let onDoubleTap: (CGPoint) -> Void
        init(onDoubleTap: @escaping (CGPoint) -> Void) { self.onDoubleTap = onDoubleTap }
        @objc func handleDoubleTap(_ sender: UITapGestureRecognizer) {
            let point = sender.location(in: sender.view)
            onDoubleTap(point)
        }
    }
}

#Preview {
    let samplePost = SupabaseManager.PostModel(
        id: UUID(),
        user_id: UUID(),
        vision_id: UUID(),
        image_url_back: "https://picsum.photos/900/1200",
        image_url_front: "https://picsum.photos/200/300",
        caption: "Achieving my dream physique",
        created_at: Date().addingTimeInterval(-3600)
    )
    return NativeFeedPostCard(post: samplePost)
        .environmentObject(SupabaseManager.shared)
        .background(Color.black)
}
