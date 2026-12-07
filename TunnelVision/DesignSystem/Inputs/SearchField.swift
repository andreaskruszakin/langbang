import SwiftUI

/// A styled search field with magnifying glass icon.
///
/// Usage:
/// ```swift
/// SearchField(text: $searchText, placeholder: "Search friends...")
/// ```
public struct SearchField: View {
    @Binding public var text: String
    public var placeholder: String = "Search..."
    public var onSubmit: (() -> Void)? = nil
    
    public init(
        text: Binding<String>,
        placeholder: String = "Search...",
        onSubmit: (() -> Void)? = nil
    ) {
        self._text = text
        self.placeholder = placeholder
        self.onSubmit = onSubmit
    }
    
    public var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(InputTokens.placeholderColor)
                .font(.system(size: 16))
            
            TextField(
                placeholder,
                text: $text,
                prompt: Text(placeholder).foregroundStyle(InputTokens.placeholderColor)
            )
            .foregroundStyle(.white)
            .autocorrectionDisabled(true)
            .textInputAutocapitalization(.never)
            .submitLabel(.search)
            .onSubmit {
                onSubmit?()
            }
            
            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(InputTokens.placeholderColor)
                        .font(.system(size: 16))
                }
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 12)
        .frame(height: InputTokens.searchHeight)
        .background(InputTokens.searchBackground)
        .clipShape(RoundedRectangle(cornerRadius: InputTokens.searchCornerRadius, style: .continuous))
    }
}

// MARK: - Preview

#Preview("Search Field") {
    ZStack {
        AppBackground()
        VStack(spacing: 16) {
            SearchField(text: .constant(""), placeholder: "Search friends...")
            SearchField(text: .constant("John"), placeholder: "Search...")
        }
        .padding()
    }
}
