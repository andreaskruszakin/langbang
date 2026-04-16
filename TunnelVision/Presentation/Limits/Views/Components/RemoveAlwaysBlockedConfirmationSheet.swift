import SwiftUI

/// Confirmation sheet presented before removing an always-blocked app or an app limit.
/// Offers a soft "pause until midnight" option and a hard "delete permanently" option,
/// matching the pattern used by accountability-style screen time apps.
struct RemoveLimitConfirmationSheet: View {
    let title: String                   // "Remove this limit?" / "Remove this block?"
    let subtitle: String                // "Your friends will be notified."
    let pauseTitle: String              // "Pause until tomorrow"
    let pauseSubtitle: String           // "Limit comes back at midnight"
    let deleteTitle: String             // "Delete permanently"
    let onPause: () -> Void             // fired when user taps pause
    let onDelete: () -> Void            // fired when user taps delete
    let onFinish: () -> Void            // fired after either action so the parent sheet can dismiss
    @Environment(\.dismiss) private var dismiss

    // MARK: - State

    @State private var contentHeight: CGFloat = 420         // sheet height driver

    // MARK: - Body

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            cancelButton                                    // top-left Cancel pill

            VStack(spacing: 16) {                           // centered stack: emoji + title + subtitle
                Text("😬")                                  // tension emoji
                    .font(.system(size: 64))                // emoji size
                    .padding(.top, 16)

                Text(title)                                 // sheet title
                    .font(.title2.weight(.bold))            // title font
                    .foregroundStyle(.white)                // title color
                    .multilineTextAlignment(.center)

                Text(subtitle)                              // subtitle
                    .font(.subheadline)                     // subtitle font
                    .foregroundStyle(DSColors.textSecondary)  // subtitle color
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)                     // center horizontally
            .padding(.top, 8)
            .padding(.bottom, 28)

            VStack(spacing: 14) {                           // action buttons column
                pauseButton        // orange "Pause until tomorrow"
                deleteButton       // red "Delete permanently"
            }
        }
        .padding(.horizontal, 20)                           // outer horizontal padding
        .padding(.bottom, 20)                               // outer bottom padding
        .limitsCompactSheet(contentHeight: $contentHeight, minHeight: 420, maxHeight: 520)  // sheet detent range
    }

    // MARK: - Cancel  (top-left pill)

    private var cancelButton: some View {
        HStack {
            Button("Cancel") {                              // cancel action
                dismiss()
            }
            .font(.subheadline.weight(.semibold))           // cancel font
            .foregroundStyle(.white)                        // cancel color
            .padding(.horizontal, 16)                       // cancel pill horizontal padding
            .padding(.vertical, 10)                         // cancel pill vertical padding
            .background(Color.white.opacity(0.08), in: Capsule())  // cancel pill background
            .overlay { Capsule().stroke(Color.white.opacity(0.12), lineWidth: 1) }  // cancel pill border

            Spacer()
        }
        .padding(.top, 14)                                  // cancel top inset
    }

    // MARK: - Pause Until Tomorrow  (orange primary pill)

    private var pauseButton: some View {
        Button {
            onPause()
            dismiss()
            onFinish()
        } label: {
            VStack(spacing: 2) {                            // title over subtitle
                Text(pauseTitle)                            // pause title
                    .font(.headline.weight(.semibold))      // title font
                    .foregroundStyle(.white)                // title color

                Text(pauseSubtitle)                         // pause subtitle
                    .font(.footnote)                        // subtitle font
                    .foregroundStyle(.white.opacity(0.85))  // subtitle color
            }
            .frame(maxWidth: .infinity)                     // full width
            .padding(.vertical, 14)                         // vertical padding
            .background(Color.orange, in: Capsule())        // orange background
        }
        .buttonStyle(.plain)
    }

    // MARK: - Delete Permanently  (red tertiary link)

    private var deleteButton: some View {
        Button {
            onDelete()
            dismiss()
            onFinish()
        } label: {
            Text(deleteTitle)                               // delete label
                .font(.subheadline.weight(.semibold))       // delete font
                .foregroundStyle(.red)                      // delete color
                .padding(.vertical, 8)                      // vertical tap padding
                .frame(maxWidth: .infinity)                 // centered
        }
        .buttonStyle(.plain)
    }
}

#Preview("Remove Limit Confirmation") {
    RemoveLimitConfirmationSheet(
        title: "Remove this limit?",
        subtitle: "Your friends will be notified.",
        pauseTitle: "Pause until tomorrow",
        pauseSubtitle: "Limit comes back at midnight",
        deleteTitle: "Delete permanently",
        onPause: {},
        onDelete: {},
        onFinish: {}
    )
    .preferredColorScheme(.dark)
}
