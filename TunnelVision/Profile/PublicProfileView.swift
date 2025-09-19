import SwiftUI

struct PublicProfileView: View {
    let userId: UUID

    @EnvironmentObject private var supabaseManager: SupabaseManager

    // Profile header data
    @State private var displayName: String = ""
    @State private var username: String = ""
    @State private var profileImageUrl: String? = nil

    // Visions and posts
    @State private var visions: [Vision] = []
    @State private var posts: [UserPost] = []

    // Loading
    @State private var isLoading: Bool = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 0) {
                        // Compact header (avatar + username + badge)
                        VStack(spacing: 16) {
                            HStack(spacing: 16) {
                                // Avatar
                                ZStack {
                                    Circle().fill(Color.gray.opacity(0.25))
                                        .frame(width: 75, height: 75)
                                    if let urlStr = profileImageUrl, let url = URL(string: urlStr) {
                                        AsyncImage(url: url) { phase in
                                            switch phase {
                                            case .success(let image): image.resizable().scaledToFill()
                                            case .empty:
                                                Color.gray.opacity(0.3).overlay(Image(systemName: "person.fill").foregroundColor(.white))
                                            case .failure(_):
                                                Color.gray.opacity(0.3).overlay(Image(systemName: "person.fill").foregroundColor(.white))
                                            @unknown default:
                                                Color.gray.opacity(0.3).overlay(Image(systemName: "person.fill").foregroundColor(.white))
                                            }
                                        }
                                        .frame(width: 75, height: 75)
                                        .clipShape(Circle())
                                    } else {
                                        Color.gray.opacity(0.3)
                                            .overlay(Image(systemName: "person.fill").foregroundColor(.white))
                                            .frame(width: 75, height: 75)
                                            .clipShape(Circle())
                                    }
                                }

                                VStack(alignment: .leading, spacing: 6) {
                                    Text((username.isEmpty ? displayName : username))
                                        .font(.system(.title2, weight: .semibold))
                                        .foregroundColor(.white)

                                    // Badge (laurel + trophy + Top --%)
                                    HStack(alignment: .top, spacing: 4) {
                                        HStack(alignment: .top, spacing: 0) {
                                            Image(systemName: "laurel.leading")
                                                .font(.system(size: 10))
                                                .foregroundColor(Color(red: 0.9192, green: 0.6894, blue: 0.1814))
                                                .frame(width: 7, height: 14)
                                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .circular))
                                            Image(systemName: "trophy.fill")
                                                .font(.system(size: 10))
                                                .foregroundColor(Color(red: 0.9192, green: 0.6894, blue: 0.1814))
                                                .frame(width: 11, height: 14)
                                            Image(systemName: "laurel.trailing")
                                                .font(.system(size: 10))
                                                .foregroundColor(Color(red: 0.9192, green: 0.6894, blue: 0.1814))
                                                .frame(width: 7, height: 14)
                                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .circular))
                                        }
                                        .clipped()
                                        HStack(alignment: .top, spacing: 2) {
                                            Text("Top")
                                                .font(.system(.caption, weight: .semibold))
                                                .fixedSize()
                                                .foregroundColor(Color(red: 0.9192, green: 0.6894, blue: 0.1814))
                                            Text("--%")
                                                .font(.system(.caption, weight: .semibold))
                                                .fixedSize()
                                                .foregroundColor(Color(red: 0.9192, green: 0.6894, blue: 0.1814))
                                        }
                                    }
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .circular))
                                    .overlay {
                                        RoundedRectangle(cornerRadius: 8, style: .circular)
                                            .stroke(Color.gray.opacity(0.25))
                                    }
                                }
                                Spacer()
                            }
                            .padding(.horizontal, 16)
                        }
                        .padding(.bottom, 16)

                        // Visions chips (no "New vision" here)
                        if !visions.isEmpty {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Visions")
                                    .font(.system(size: 22, weight: .semibold))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 20)

                        FlowLayout(spacing: 8) {
                                    ForEach(visions, id: \.id) { v in
                                        HStack(alignment: .center, spacing: 8) {
                                            if let emoji = v.emoji, !emoji.isEmpty {
                                                Text(emoji)
                                                    .font(.system(size: 17))
                                            }
                                            Text(v.action)
                                                .foregroundColor(.white)
                                                .font(.system(size: 17))
                                                .lineLimit(1)
                                        }
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 8)
                                        .background(Color(red: 0.14618, green: 0.14662, blue: 0.15795))
                                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .circular))
                                    }
                                }
                                .padding(.horizontal, 20)
                            }
                            .padding(.bottom, 16)
                        }

                        // Note before posts grid
                        HStack(spacing: 6) {
                            Text("Unpinned posts delete in 30 days unless you pin them")
                                .font(.system(.caption, weight: .medium))
                                .fixedSize(horizontal: false, vertical: true)
                                .foregroundStyle(.gray)
                            Image(systemName: "pin.fill")
                                .rotationEffect(.degrees(40))
                                .font(.system(size: 11))
                                .foregroundStyle(.gray)
                                .frame(width: 16, height: 16)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, 20)
                        .padding(.bottom, 8)

                        // Posts grid
                        PublicPostsGridView(posts: posts)
                        .padding(.top, 12)
                        .padding(.bottom, 40)
                    }
                }

                // Removed old gradient/top bar
        }
        .navigationBarHidden(true)
        .preferredColorScheme(.dark)
        .onAppear(perform: load)
        .navigationDestination(for: UUID.self) { pid in
            CommentView(postId: pid)
        }
    }

    private func load() {
        if isLoading { return }
        isLoading = true
        Task { await fetchProfile(); await fetchVisions(); await fetchPosts(); isLoading = false }
    }

    private func fetchProfile() async {
        do {
            let response = try await supabaseManager.client
                .from("user_profiles")
                .select("username, displayName, profile_image_url")
                .eq("id", value: userId.uuidString)
                .limit(1)
                .execute()
            if let arr = try? JSONSerialization.jsonObject(with: response.data) as? [[String: Any]], let first = arr.first {
                let u = (first["username"] as? String) ?? ""
                let d = (first["displayName"] as? String) ?? ""
                let p = first["profile_image_url"] as? String
                await MainActor.run { self.username = u; self.displayName = d; self.profileImageUrl = p }
            }
        } catch { }
    }

    private func fetchVisions() async {
        do {
            let response = try await supabaseManager.client
                .from("visions")
                .select()
                .eq("user_id", value: userId.uuidString)
                .order("created_at", ascending: false)
                .execute()
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .custom { decoder in
                let container = try decoder.singleValueContainer()
                let dateString = try container.decode(String.self)
                let formatters: [Any] = [
                    { () -> DateFormatter in let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSSXXXXX"; f.locale = Locale(identifier: "en_US_POSIX"); f.timeZone = TimeZone(secondsFromGMT: 0); return f }(),
                    ISO8601DateFormatter(),
                    { () -> DateFormatter in let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd'T'HH:mm:ssXXXXX"; f.locale = Locale(identifier: "en_US_POSIX"); f.timeZone = TimeZone(secondsFromGMT: 0); return f }()
                ]
                for fm in formatters {
                    if let iso = fm as? ISO8601DateFormatter, let d = iso.date(from: dateString) { return d }
                    if let df = fm as? DateFormatter, let d = df.date(from: dateString) { return d }
                }
                return Date()
            }
            let models = try decoder.decode([VisionModel].self, from: response.data)
            let mapped: [Vision] = models.map { Vision(from: $0) }
            await MainActor.run { self.visions = mapped.sorted { $0.action < $1.action } }
        } catch {
            await MainActor.run { self.visions = [] }
        }
    }

    private func fetchPosts() async {
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            supabaseManager.fetchUserPosts(userId: userId) { models, _ in
                DispatchQueue.main.async {
                    if let models = models {
                        let mapped = models.map { UserPost(from: $0) }
                        self.posts = mapped.sorted { lhs, rhs in
                            if lhs.isPinned != rhs.isPinned { return lhs.isPinned && !rhs.isPinned }
                            return lhs.timestamp > rhs.timestamp
                        }
                    } else {
                        self.posts = []
                    }
                    cont.resume()
                }
            }
        }
    }
}

private struct PublicCoverView: View {
    let coverURL: URL?
    let name: String

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            // Background
            GeometryReader { geo in
                let safeTop = geo.safeAreaInsets.top
                Group {
                    if let coverURL {
                        AsyncImage(url: coverURL) { image in
                            image.resizable().scaledToFill()
                        } placeholder: { Color.black }
                    } else { Color.black }
                }
                .frame(width: geo.size.width, height: 420 + safeTop + 1)
                .offset(y: -(safeTop + 1))
                .clipped()
                .overlay(
                    Rectangle().fill(
                        LinearGradient(colors: [.black, .clear, .clear, .black], startPoint: .top, endPoint: .bottom)
                    )
                    .allowsHitTesting(false)
                )
            }
            .frame(height: 420)

            VStack(alignment: .leading, spacing: 12) {
                Text(name)
                    .font(.system(.title, weight: .semibold))
                    .foregroundColor(.white)
            }
            .padding(.leading, 16)
            .padding(.bottom, 24)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 420)
        .clipped()
        .ignoresSafeArea(edges: .top)
    }
}

// MARK: - Public posts grid (no context menus)
private struct PublicPostsGridView: View {
    let posts: [UserPost]

    private let columns: [GridItem] = [
        GridItem(.flexible(), spacing: 4),
        GridItem(.flexible(), spacing: 4),
        GridItem(.flexible(), spacing: 4)
    ]

    var body: some View {
        LazyVGrid(columns: columns, spacing: 4) {
            ForEach(posts) { post in
                NavigationLink(value: post.id) {
                    PublicPostTile(post: post)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 0)
        .padding(.bottom, 20)
    }
}

private struct PublicPostTile: View {
    let post: UserPost

    var body: some View {
        ZStack(alignment: .top) {}
            .frame(maxWidth: .infinity)
            .frame(height: 180, alignment: .top)
            .background(alignment: .topLeading) {
                ZStack(alignment: .topLeading) {
                    // Main image
                    if !post.backCameraImageUrl.isEmpty {
                        let thumb = SupabaseImageURL.transformed(post.backCameraImageUrl, width: 300, quality: 60)
                        AsyncImage(url: URL(string: thumb)) { phase in
                            switch phase {
                            case .success(let image): image.resizable().aspectRatio(contentMode: .fill)
                            case .failure(_): Color(red: 0.12, green: 0.12, blue: 0.12)
                            case .empty: ProgressView()
                            @unknown default: Color.black
                            }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .clipped()
                    } else {
                        Color(red: 0.12, green: 0.12, blue: 0.12)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .clipped()
                    }

                    // Small PiP
                    if !post.frontCameraImageUrl.isEmpty {
                        let thumb = SupabaseImageURL.transformed(post.frontCameraImageUrl, width: 120, quality: 60)
                        AsyncImage(url: URL(string: thumb)) { phase in
                            switch phase {
                            case .success(let image): image.resizable().aspectRatio(contentMode: .fill)
                            case .failure(_): Color(red: 0.2, green: 0.2, blue: 0.2)
                            case .empty: ProgressView()
                            @unknown default: Color(red: 0.2, green: 0.2, blue: 0.2)
                            }
                        }
                        .frame(width: 48, height: 64)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .circular))
                        .overlay { RoundedRectangle(cornerRadius: 8, style: .circular).stroke(Color(red: 0.07843, green: 0.07843, blue: 0.07843), lineWidth: 2) }
                        .zIndex(10)
                        .offset(x: 8, y: 8)
                    } else {
                        Color(red: 0.2, green: 0.2, blue: 0.2)
                            .frame(width: 48, height: 64)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .circular))
                            .overlay { RoundedRectangle(cornerRadius: 8, style: .circular).stroke(Color(red: 0.07843, green: 0.07843, blue: 0.07843), lineWidth: 2) }
                            .zIndex(10)
                            .offset(x: 8, y: 8)
                    }
                }
            }
            .overlay(alignment: .topTrailing) {
                if post.isPinned {
                    Image(systemName: "pin.fill")
                        .rotationEffect(.degrees(40))
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.black)
                        .frame(width: 20, height: 20)
                        .background(Color.white)
                        .clipShape(RoundedRectangle(cornerRadius: 64, style: .circular))
                        .zIndex(10)
                        .offset(x: -8, y: 8)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .circular))
    }
}

// Simple wrapping layout reused
private struct FlowLayout<Content: View>: View {
    let spacing: CGFloat
    let content: () -> Content

    init(spacing: CGFloat = 8, @ViewBuilder content: @escaping () -> Content) {
        self.spacing = spacing
        self.content = content
    }

    var body: some View {
        WrappingLayout(spacing: spacing) { content() }
    }
}

private struct WrappingLayout: Layout {
    var spacing: CGFloat = 8

    init(spacing: CGFloat = 8) { self.spacing = spacing }

    func makeCache(subviews: Subviews) -> () { () }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var currentX: CGFloat = 0
        var totalHeight: CGFloat = 0
        var lineHeight: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            let interitem = currentX > 0 ? spacing : 0
            if currentX > 0 && currentX + interitem + size.width > maxWidth {
                totalHeight += lineHeight + spacing
                currentX = 0
                lineHeight = 0
            }
            lineHeight = max(lineHeight, size.height)
            currentX += interitem + size.width
        }
        totalHeight += lineHeight
        let width = maxWidth.isFinite ? maxWidth : currentX
        return CGSize(width: width, height: totalHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout () ) {
        let maxWidth = bounds.width
        var currentX: CGFloat = 0
        var currentY: CGFloat = bounds.minY
        var lineHeight: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            let interitem = currentX > 0 ? spacing : 0
            if currentX > 0 && currentX + interitem + size.width > maxWidth {
                currentX = 0
                currentY += lineHeight + spacing
                lineHeight = 0
            }
            let origin = CGPoint(x: bounds.minX + currentX + interitem, y: currentY)
            subview.place(at: origin, proposal: ProposedViewSize(width: size.width, height: size.height))
            lineHeight = max(lineHeight, size.height)
            currentX += interitem + size.width
        }
    }
}

#Preview {
    PublicProfileView(userId: UUID())
        .environmentObject(SupabaseManager.shared)
}
