// Publish to Xcode to use.
//
import SwiftUI
import UIKit

private struct ViewMinYPreferenceKey: PreferenceKey {
	static var defaultValue: CGFloat = 0
	static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

struct CommentView: View {
	@Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var supabaseManager: SupabaseManager
	@State private var windowSize: CGSize = .zero
	@State private var commentText: String = ""
	private let headerHeight: CGFloat = 88.0
	// Reduced to tighten gap under top bar
	// If you adjust top bar padding, keep this in sync
	private let _unused_for_diff: CGFloat = 0
	@State private var keyboardHeight: CGFloat = 0
    let postId: UUID
    @State private var comments: [SupabaseManager.CommentModel] = []
    @State private var commentCount: Int = 0
    @State private var scrollMinY: CGFloat = 0
	// Nav/header data from backend
	@State private var navUsername: String = ""
	@State private var navProfileImageUrl: String? = nil
	@State private var navCreatedAt: Date? = nil
	@State private var navVisionTitle: String? = nil
	// Post images
	@State private var postBackURL: String? = nil
	@State private var postFrontURL: String? = nil
	// Respects
	@State private var likers: [SupabaseManager.UserSearchResult] = []

	var body: some View {
		ZStack {
			// Pinned blurred background at the top (non-scrolling, behind content)
			ZStack {}
				.frame(maxWidth: .infinity, maxHeight: .infinity)
				.background(alignment: .top) {
					ZStack(alignment: .top) {
						VStack(alignment: .leading, spacing: 0.0) {
                            let t1 = SupabaseImageURL.transformed(postBackURL ?? "", width: 600, quality: 70, resize: "cover", format: "webp")
                            AsyncImage(url: URL(string: t1)) { image in
								image.resizable()
									.aspectRatio(contentMode: .fill)
							} placeholder: {
								ProgressView()
							}
							.frame(maxWidth: .infinity, alignment: .leading)
                            .frame(height: 220.0, alignment: .top)
							.blur(radius: 6.0)
							.clipped()
						}
						.padding(.bottom, 16.0)
						.frame(maxWidth: .infinity, alignment: .leading)
						.frame(height: 220.0, alignment: .top)
                        .opacity((scrollMinY < -20 || keyboardHeight > 0) ? 0.0 : 0.8)
						.overlay(alignment: .top) {
							ZStack(alignment: .top) {
								ZStack {}
									.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
									.background(
										.linearGradient(colors: [
											.clear,
											.black
										], startPoint: .top, endPoint: .bottom),
										ignoresSafeAreaEdges: []
									)
									.clipped()
									.zIndex(0.0)
							}
						}
					}
				}
				.ignoresSafeArea(.all, edges: .top)
				.zIndex(-1)
			ScrollView {
				VStack(spacing: 0.0) { // scroll content
					// Hero post with small overlay image
					VStack(spacing: 0.0) {
						ZStack(alignment: .topLeading) {
							// Main photo
                            let t2 = SupabaseImageURL.transformed(postBackURL ?? "", width: 117, quality: 65, resize: "cover", format: "webp")
                            AsyncImage(url: URL(string: t2)) { img in
								img.resizable().aspectRatio(contentMode: .fill)
							} placeholder: { Color.black.opacity(0.2) }
                                .frame(maxHeight: .infinity, alignment: .top)
							.frame(width: 117)
							.clipped()
							.clipShape(RoundedRectangle(cornerRadius: 8.0, style: .continuous))

							// PiP photo
                            let t3 = SupabaseImageURL.transformed(postFrontURL ?? "", width: 120, quality: 65, resize: "cover", format: "webp")
                            AsyncImage(url: URL(string: t3)) { img in
								img.resizable().aspectRatio(contentMode: .fill)
							} placeholder: { Color.black.opacity(0.2) }
                                .frame(width: 35.0, height: 47.0)
							.clipShape(RoundedRectangle(cornerRadius: 6.0, style: .continuous))
							.overlay(
								RoundedRectangle(cornerRadius: 6.0, style: .continuous)
									.stroke(Color.black.opacity(0.7), lineWidth: 1)
							)
							.padding(.top, 4)
							.padding(.leading, 4)
						}
					}
					.frame(maxWidth: .infinity)
					.padding(.horizontal, 16.0)
					.frame(height: 140.0, alignment: .bottom)

					// Fade from header (blurred) into black content
					ZStack {}
						.frame(maxWidth: .infinity, alignment: .top)
						.frame(height: 40.0)
						.background(
							.linearGradient(colors: [
								.clear,
								.black
							], startPoint: .top, endPoint: .bottom)
						)
						.clipped()

					VStack(spacing: 32.0) {
						// Respects section
						VStack(alignment: .leading, spacing: 16.0) {
							HStack(alignment: .top, spacing: 4.0) {
								Text("Respects")
									.font(.system(.title2, weight: .semibold))
									.foregroundStyle(.primary)
								Text("\(likers.count)")
									.font(.system(.subheadline, weight: .semibold))
									.foregroundStyle(.secondary)
							}
							.padding(.horizontal, 16.0)
							.clipped()

							ScrollView(.horizontal, showsIndicators: false) {
								HStack(alignment: .top, spacing: 16.0) {
									ForEach(likers, id: \.id) { user in
										RespectItemView(avatarURL: user.profile_image_url, username: user.username)
									}
								}
							}
							.frame(maxWidth: .infinity)
							.ignoresSafeArea(edges: .vertical)
						}
						// no outer horizontal padding so the avatars go edge-to-edge
						.frame(maxWidth: .infinity, alignment: .leading)

						// Divider
						ZStack {}
							.frame(maxWidth: .infinity, alignment: .top)
							.frame(height: 1.0, alignment: .top)
							.background(.quaternary)
							.clipped()
							.padding(.top, 32.0)

						// Comments section
						VStack(alignment: .leading, spacing: 24.0) {
							HStack(alignment: .top, spacing: 4.0) {
								Text("Comments")
									.font(.system(.title2, weight: .semibold))
									.foregroundStyle(.primary)
								Text("\(commentCount)")
									.font(.system(.subheadline, weight: .semibold))
									.foregroundStyle(.secondary)
									.frame(width: 9.0, alignment: .leading)
							}
							.clipped()

                            ForEach(comments, id: \.id) { cm in
                                CommentRowView(username: cm.username ?? "", text: cm.comment_text)
                            }
						}
						.padding(.horizontal, 16.0)
						.frame(maxWidth: .infinity, alignment: .leading)
						.clipped()
					}
					.frame(maxWidth: .infinity, alignment: .leading)
					.padding(.top, -1.0)
					.background(Color.black)

					// Track scroll to control top bar background
					GeometryReader { proxy in
						Color.clear.preference(key: ViewMinYPreferenceKey.self, value: proxy.frame(in: .named("comments_scroll")).minY)
					}
				}
				.padding(.top, headerHeight)
				.frame(maxWidth: .infinity, minHeight: 717.6582)
				.padding(.bottom, 80.0)
				.padding(.bottom, keyboardHeight + 72.0)
			}
			.frame(maxWidth: .infinity, maxHeight: .infinity)
			.background(Color.clear)
			.coordinateSpace(name: "comments_scroll")
			.onPreferenceChange(ViewMinYPreferenceKey.self) { value in
				scrollMinY = value
			}


			// Top bar overlay
			ZStack {}
				.frame(maxWidth: .infinity, maxHeight: .infinity)
				.overlay(alignment: .top) {
					ZStack(alignment: .top) {
						HStack(spacing: 0.0) {
							HStack(spacing: 8.0) {
								Button(action: { dismiss() }) {
									Image(systemName: "chevron.left")
										.font(.system(size: 32.0))
                                        .imageScale(.small)
                                        .foregroundStyle(.white)
									.frame(width: 44.0, height: 44.0)
								}
								HStack(spacing: 8.0) {
                                    if let urlStr = navProfileImageUrl {
                                        let t4 = SupabaseImageURL.transformed(urlStr, width: 70, quality: 75, resize: "cover", format: "webp")
                                        AsyncImage(url: URL(string: t4)) { image in
                                            image.resizable().aspectRatio(contentMode: .fill)
                                        } placeholder: {
                                            Color.gray.opacity(0.3)
                                                .overlay(Image(systemName: "person.fill").foregroundColor(.white))
                                        }
                                        .frame(width: 35.0, height: 35.0)
                                        .clipShape(RoundedRectangle(cornerRadius: 999.0, style: .circular))
                                    } else {
                                        Color.gray.opacity(0.3)
                                            .overlay(Image(systemName: "person.fill").foregroundColor(.white))
                                            .frame(width: 35.0, height: 35.0)
                                            .clipShape(RoundedRectangle(cornerRadius: 999.0, style: .circular))
                                    }

									VStack(alignment: .leading, spacing: 0.0) {
										HStack(alignment: .top, spacing: 4.0) {
											Text(navUsername.isEmpty ? "" : navUsername)
											.font(.custom("SFProText-Medium", size: 12.0))
											.foregroundStyle(.white)
										Text("•")
										.font(.custom("SFProText-Medium", size: 12.0))
											.foregroundStyle(Color(red: 0.8, green: 0.8, blue: 0.8))
										Text(timeAgoString(from: navCreatedAt))
										.font(.custom("SFProText-Medium", size: 12.0))
											.foregroundStyle(Color(red: 0.8, green: 0.8, blue: 0.8))
										}
										HStack(spacing: 8.0) {
											Text(navVisionTitle ?? "")
												.font(.custom("SFProText-Medium", size: 12.0))
												.foregroundStyle(Color(red: 0.8, green: 0.8, blue: 0.8))
										}
									}
									.padding(.vertical, 2.0)
								}
							}
							.clipped()
							Spacer()
							VStack(spacing: 8.0) { EmptyView() }
								.frame(height: 5.0)
								.clipped()
						}
						.padding([.bottom, .horizontal], 4.0)
						.frame(maxWidth: .infinity)
						.background(
							LinearGradient(colors: [.black.opacity(0.7), .clear], startPoint: .top, endPoint: .bottom)
								.opacity(scrollMinY < -20 ? 1 : 0)
						)
						.zIndex(10.0)
					}
				}
				.overlay(alignment: .bottom) {
					// Bottom input bar
					ZStack(alignment: .bottom) {
						VStack(alignment: .leading, spacing: 0.0) {
							Divider()
							HStack(spacing: 8.0) {
								TextField("Add a comment...", text: $commentText)
									.textFieldStyle(.plain)
									.padding(.horizontal, 16)
									.padding(.vertical, 10)
									.background(Color.clear)
									.foregroundStyle(.white)

								Button(action: { sendComment() }) {
									Image("planebutton")
										.resizable()
										.renderingMode(.original)
										.aspectRatio(contentMode: .fit)
										.frame(width: 13, height: 14)
										.padding(10)
								}
								.frame(width: 38.0, height: 38.0)
								.background(Color(red: 0.33725, green: 0.33726, blue: 0.34669))
								.clipShape(Circle())
								.padding(.trailing, 8)
							}
							.padding(.vertical, 7.0)
							.frame(maxWidth: .infinity, alignment: .leading)
						}
						.frame(maxWidth: .infinity, alignment: .leading)
						.background(Color.black)
						.zIndex(10.0)
					}
				}
				.padding(.bottom, keyboardHeight)
				.padding(.bottom, keyboardHeight > 0 ? 0 : 16.0)
		}
		.toolbar(.hidden, for: .navigationBar)
		.toolbar(.hidden, for: .tabBar)
		.ignoresSafeArea(edges: .bottom)
		.preferredColorScheme(.dark)
		.background(Color.black)
		.onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillChangeFrameNotification)) { note in
			guard let userInfo = (note as Notification).userInfo,
				  let value = userInfo[UIResponder.keyboardFrameEndUserInfoKey] as? NSValue else { return }
			let endFrame = value.cgRectValue
			let screenHeight = UIScreen.main.bounds.height
			let overlap = max(0, screenHeight - endFrame.origin.y)
			withAnimation(.easeOut(duration: 0.25)) { keyboardHeight = overlap }
		}
        .onAppear {
            supabaseManager.startCommentsStream(postId: postId) { newComment in
                DispatchQueue.main.async {
                    // Prepend newest, keep simple for now
                    self.comments.insert(newComment, at: 0)
                    self.commentCount += 1
                }
            }
            // Initial load
            supabaseManager.fetchCommentsForPost(postId: postId, limit: 50) { items, _ in
                DispatchQueue.main.async {
                    self.comments = items ?? []
                    self.commentCount = self.comments.count
                }
            }
            supabaseManager.fetchCommentCount(postId: postId) { count, _ in
                DispatchQueue.main.async { self.commentCount = count }
            }
            // Likers
            supabaseManager.fetchPostLikers(postId: postId, limit: 30) { users, _ in
                DispatchQueue.main.async { self.likers = users ?? [] }
            }
            // Load navbar header (user, vision, createdAt)
            Task { await loadPostHeader() }
        }
        .onDisappear { supabaseManager.stopCommentsStream() }
		.onAppear { NotificationCenter.default.post(name: NSNotification.Name("HideTabBar"), object: nil) }
		.onDisappear { NotificationCenter.default.post(name: NSNotification.Name("ShowTabBar"), object: nil) }
	}

	private func lineSpacing(_ spacing: Double, isPercent: Bool = false, font: UIFont) -> Double {
		let lineHeight = font.lineHeight
		let pointSize = font.pointSize
		if isPercent {
			return pointSize * spacing - lineHeight
		} else {
			return spacing - lineHeight
		}
	}

	private func updateWindowSize() {
		guard
			let window = UIApplication.shared.connectedScenes
				.compactMap({ $0 as? UIWindowScene })
				.first(where: { $0.activationState == .foregroundActive })?
				.windows.first
		else { return }
		windowSize = window.frame.size
	}

    private func sendComment() {
        let text = commentText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        supabaseManager.addComment(postId: postId, commentText: text) { success, _ in
            if success {
                DispatchQueue.main.async { commentText = "" }
            }
        }
    }

    private func loadPostHeader() async {
        do {
            let res = try await supabaseManager.client.from("posts")
                .select("user_id,vision_id,caption,created_at,image_url_back,image_url_front")
                .eq("id", value: postId.uuidString)
                .single()
                .execute()
            if let obj = try? JSONSerialization.jsonObject(with: res.data) as? [String: Any] {
                let userIdStr = obj["user_id"] as? String
                let visionIdStr = obj["vision_id"] as? String
                let caption = (obj["caption"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
                let createdAtStr = obj["created_at"] as? String
                let createdAt = createdAtStr.flatMap(parseISO8601)
                let back = obj["image_url_back"] as? String
                let front = obj["image_url_front"] as? String
                await MainActor.run {
                    self.navCreatedAt = createdAt
                    self.postBackURL = back
                    self.postFrontURL = front
                }

                if let vid = visionIdStr {
                    let vres = try await supabaseManager.client.from("habits")
                        .select("action")
                        .eq("id", value: vid)
                        .limit(1)
                        .execute()
                    var visionAction: String?
                    if let arr = try? JSONSerialization.jsonObject(with: vres.data) as? [[String: Any]], let first = arr.first {
                        visionAction = first["action"] as? String
                    }
                    await MainActor.run { self.navVisionTitle = (caption?.isEmpty == false ? caption : visionAction)?.capitalized }
                }

                if let uid = userIdStr {
                    let ures = try await supabaseManager.client.from("user_profiles")
                        .select("displayName,username,profile_image_url")
                        .eq("id", value: uid)
                        .limit(1)
                        .execute()
                    if let arr = try? JSONSerialization.jsonObject(with: ures.data) as? [[String: Any]], let first = arr.first {
                        let displayName = first["displayName"] as? String
                        let username = first["username"] as? String
                        let avatar = first["profile_image_url"] as? String
                        await MainActor.run {
                            self.navUsername = displayName ?? username ?? ""
                            self.navProfileImageUrl = avatar
                        }
                    }
                }
            }
        } catch {
            print("❌ loadPostHeader error: \(error)")
        }
    }

    private func parseISO8601(_ s: String) -> Date? {
        let iso = ISO8601DateFormatter()
        if let d = iso.date(from: s) { return d }
        let fmts = [
            "yyyy-MM-dd'T'HH:mm:ss.SSSSSS'Z'",
            "yyyy-MM-dd'T'HH:mm:ss'Z'",
            "yyyy-MM-dd'T'HH:mm:ss.SSSSSS"
        ]
        for f in fmts {
            let df = DateFormatter()
            df.dateFormat = f
            df.timeZone = .init(secondsFromGMT: 0)
            if let d = df.date(from: s) { return d }
        }
        return nil
    }

    private func timeAgoString(from date: Date?) -> String {
        guard let date else { return "" }
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: date, relativeTo: Date())
    }
}

private struct RespectItemView: View {
    let avatarURL: String?
    let username: String
    var body: some View {
        VStack(spacing: 4.0) {
            VStack(spacing: 8.0) {
                if let urlStr = avatarURL {
                    let t5 = SupabaseImageURL.transformed(urlStr, width: 71, quality: 75, resize: "cover", format: "webp")
                    AsyncImage(url: URL(string: t5)) { image in
                        image.resizable().aspectRatio(contentMode: .fill)
                    } placeholder: {
                        Color.gray.opacity(0.3)
                            .overlay(Image(systemName: "person.fill").foregroundColor(.white))
                    }
                    .frame(width: 71.0, height: 71.0)
                    .clipShape(RoundedRectangle(cornerRadius: 999.0, style: .circular))
                } else {
                    Color.gray.opacity(0.3)
                        .overlay(Image(systemName: "person.fill").foregroundColor(.white))
                        .frame(width: 71.0, height: 71.0)
                        .clipShape(RoundedRectangle(cornerRadius: 999.0, style: .circular))
                }
            }
            .overlay(alignment: .bottomTrailing) {
                Text("🔥")
                    .font(.system(size: 23.0))
                    .frame(width: 27.0, alignment: .leading)
                    .zIndex(10.0)
            }
            Text(username)
                .lineLimit(1)
                .font(.custom("SFProText-Medium", size: 12.0))
                .foregroundStyle(.white)
        }
        .frame(width: 71.0)
        .clipped()
    }
}

private struct CommentRowView: View {
	let username: String
	let text: String

    var body: some View {
		HStack(alignment: .top, spacing: 8.0) {
            Color.gray.opacity(0.3)
                .overlay(Image(systemName: "person.fill").foregroundColor(.white))
                .frame(width: 34.0, height: 34.0)
                .clipShape(RoundedRectangle(cornerRadius: 999.0, style: .circular))

			VStack(alignment: .leading, spacing: 2.0) {
				Text(username)
					.font(.system(.footnote, weight: .semibold))
					.foregroundStyle(.white)
				Text(text)
					.font(.custom("SFProText-Regular", size: 14.0))
					.foregroundStyle(.white)
				Text("Reply")
					.font(.system(.footnote))
					.foregroundStyle(Color(red: 0.93684, green: 0.93846, blue: 0.9751, opacity: 0.6))
			}
		}
		.clipped()
    }
}

#Preview {
	NavigationStack { CommentView(postId: UUID()) }
		.environmentObject(SupabaseManager.shared)
}
