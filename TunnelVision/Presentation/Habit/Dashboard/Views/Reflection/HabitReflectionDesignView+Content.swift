import SwiftUI

extension HabitReflectionDesignView {
    // MARK: - Content

    var content: some View {
        VStack(alignment: .leading, spacing: 22) {
            if let timestampText = vm.timestampText, vm.layout != .compose {
                Text(timestampText)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.white.opacity(0.35))
                    .tracking(1.8)
                    .textCase(.uppercase)
                    .padding(.top, 4)
            }

            if vm.layout == .edit {
                titleEditor(placeholder: "Reflection title")
                draftEditor(font: .title2, minHeight: 180)
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    Text(vm.habitName.isEmpty ? "GOAL" : vm.habitName)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(DSColors.textTertiary)

                    titleEditor(placeholder: vm.question)
                }
                .padding(.top, vm.layout == .compose ? 2 : 0)

                if vm.layout == .compose {
                    draftEditor(font: .title3, minHeight: 72)

                    messagesSection
                } else {
                    messagesSection

                    draftEditor(font: .title3, minHeight: 72)
                }
            }
        }
    }

    // MARK: - Conversation

    var messagesSection: some View {
        VStack(alignment: .leading, spacing: 22) {
            ForEach(vm.messages) { message in
                if message.role == .coach, message.id == vm.lastInsertedCoachMessageID {
                    AITextRevealView(
                        message.text,
                        font: messageFont(for: message),
                        color: coachColor,
                        wordDelay: 0.035
                    )
                    .lineSpacing(6)
                    .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text(message.text)
                        .font(messageFont(for: message))
                        .foregroundStyle(message.role == .coach ? coachColor : DSColors.textPrimary)
                        .lineSpacing(6)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if vm.isThinking {
                ThinkingDotsView(color: coachColor)
            }

            if vm.layout != .edit, let aiUnavailableMessage = vm.aiUnavailableMessage {
                Text(aiUnavailableMessage)
                    .font(.body.weight(.regular))
                    .foregroundStyle(DSColors.textTertiary)
                    .lineSpacing(4)
                    .padding(.top, 2)
            }

            if let saveErrorMessage = vm.saveErrorMessage, !saveErrorMessage.isEmpty {
                Text(saveErrorMessage)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(DSColors.error)
                    .lineSpacing(2)
                    .padding(.top, 2)
            }
        }
    }

    // MARK: - Editors

    func titleEditor(placeholder: String) -> some View {
        ZStack(alignment: .topLeading) {
            if vm.headline.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text(placeholder)
                    .font(headlineFont.weight(.regular))
                    .foregroundStyle(DSColors.textTertiary)
                    .padding(.top, 8)
                    .padding(.leading, 5)
            }

            TextEditor(
                text: Binding(
                    get: { vm.headline },
                    set: { vm.headline = $0 }
                )
            )
            .font(headlineFont)
            .foregroundStyle(DSColors.textPrimary)
            .textEditorStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(Color.clear)
            .frame(minHeight: 56, maxHeight: 160)
            .textInputAutocapitalization(.sentences)
            .autocorrectionDisabled(false)
        }
    }

    // MARK: - Styling

    private var headlineFont: Font {
        .title.weight(.medium)
    }

    func draftEditor(font: Font, minHeight: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            if vm.draftText.isEmpty {
                Text(vm.inputPlaceholder)
                    .font(font.weight(.regular))
                    .foregroundStyle(DSColors.textTertiary)
                    .padding(.top, 12)
                    .padding(.leading, 5)
            }

            TextEditor(
                text: Binding(
                    get: { vm.draftText },
                    set: { vm.draftText = $0 }
                )
            )
            .font(font.weight(.regular))
            .foregroundStyle(DSColors.textPrimary)
            .textEditorStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(Color.clear)
            .frame(minHeight: minHeight)
            .textInputAutocapitalization(.sentences)
            .focused(draftFocusBinding, equals: HabitReflectionDesignView.InputFocusField.draft)
        }
    }

    // MARK: - Message Appearance

    func messageFont(for message: HabitReflectionDesignMessage) -> Font {
        message.role == .coach ? .title3.weight(.medium) : .title3.weight(.regular)
    }

    var coachColor: Color {
        Color(red: 0.78, green: 0.64, blue: 0.92)
    }

    // MARK: - Background

    var backgroundLayer: some View {
        ZStack {
            AppBackground()
            LinearGradient(
                colors: [
                    DSColors.background,
                    Color.black.opacity(0.96),
                    Color.black.opacity(0.98)
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            Circle()
                .fill(Color.white.opacity(0.06))
                .frame(width: 420, height: 420)
                .blur(radius: 140)
                .offset(x: -160, y: 420)

            Circle()
                .fill(coachColor.opacity(0.17))
                .frame(width: 350, height: 350)
                .blur(radius: 130)
                .offset(x: 170, y: -260)
        }
        .ignoresSafeArea()
    }
}
