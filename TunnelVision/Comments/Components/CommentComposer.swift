import SwiftUI

struct CommentComposer: View {
    @Binding var text: String
    var onSend: (String) -> Void
    var onMentionQuery: (String) -> Void
    var mentionResults: [SupabaseManager.UserSearchResult]

    @State private var showMentions: Bool = false

    var body: some View {
        VStack(spacing: 0) {
            Group {
                if #available(iOS 26.0, *) {
                    GlassEffectContainer(spacing: 8) {
                        composerRow
                    }
                } else {
                    composerRow
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 7)

            if showMentions && !mentionResults.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(mentionResults, id: \.id) { user in
                            Button {
                                insertMention(user.username)
                            } label: {
                                HStack(spacing: 6) {
                                    avatar(url: user.profile_image_url)
                                        .frame(width: 24, height: 24)
                                    Text("@" + user.username)
                                        .font(.footnote)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(.ultraThinMaterial, in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 6)
                }
                .transition(.opacity)
            }
        }
    }

    private func send() {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        onSend(trimmed)
        text = ""
        showMentions = false
    }

    private func handleTextChange(_ t: String) {
        // Find last token starting with @
        guard let token = t.split(whereSeparator: { $0 == " " || $0 == "\n" }).last, token.first == "@" else {
            showMentions = false; return
        }
        let query = String(token.dropFirst())
        if query.count >= 1 { showMentions = true; onMentionQuery(query) } else { showMentions = false }
    }

    private func insertMention(_ username: String) {
        // Replace the last @token with @username
        var parts = text.split(separator: " ", omittingEmptySubsequences: false)
        if let last = parts.last, last.first == "@" { parts.removeLast(); parts.append(Substring("@" + username)) }
        text = parts.joined(separator: " ") + " "
        showMentions = false
    }

    private func avatar(url: String?) -> some View {
        Group {
            if let url, let u = URL(string: SupabaseImageURL.transformed(url, width: 48, quality: 75, resize: "cover")) {
                AsyncImage(url: u) { img in img.resizable().aspectRatio(contentMode: .fill) } placeholder: { Color.gray.opacity(0.3) }
            } else { Color.gray.opacity(0.3).overlay(Image(systemName: "person.fill").foregroundColor(.white)) }
        }
        .clipShape(Circle())
    }
}

// MARK: - Extracted row
private extension CommentComposer {
    @ViewBuilder var composerRow: some View {
        HStack(alignment: .top, spacing: 8) {
            // Capsule input (text field)
            HStack(alignment: .center, spacing: 8) {
                TextField(
                    "Add a comment…",
                    text: $text,
                    onCommit: send
                )
                .textInputAutocapitalization(.sentences)
                .autocorrectionDisabled(false)
                .submitLabel(.return)
                .foregroundStyle(Color.white)
                .onChange(of: text) { _, newValue in handleTextChange(newValue) }
                .frame(height: 44)
            }
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            // Background: iOS 26 uses glass effect (.regular.interactive), earlier uses blurred material
            .modifier(CapsuleBackgroundGlassOrBlur())

            // Send button (circle)
            Button(action: send) {
                let hasText = !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                Image(systemName: "arrow.up")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(hasText ? Color.white : Color(red: 0.38823, green: 0.38824, blue: 0.40113))
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            .modifier(SendCircleGlass(hasText: !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty))
        }
    }
}

// A small helper to keep the main view clean and handle availability.
private struct CapsuleBackgroundGlassOrBlur: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content
                .glassEffect(.regular.interactive(), in: Capsule())
        } else {
            content
                .background(.ultraThinMaterial, in: Capsule())
        }
    }
}

// Send button styling: exact 44x44 with glass tint when active, subtle when empty
private struct SendCircleGlass: ViewModifier {
    let hasText: Bool
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            let tint: Color = hasText ? Color.blue : Color.black.opacity(0.35)
            return AnyView(
                content
                    .glassEffect(.regular.tint(tint).interactive(), in: Circle())
            )
        } else {
            return AnyView(
                content
                    .background(.ultraThinMaterial, in: Circle())
            )
        }
    }
}

#Preview {
    @Previewable @State var t = "@dav"
    return CommentComposer(text: $t, onSend: { _ in }, onMentionQuery: { _ in }, mentionResults: [])
}
