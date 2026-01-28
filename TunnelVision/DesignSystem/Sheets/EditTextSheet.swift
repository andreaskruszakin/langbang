import SwiftUI

// MARK: - Reusable edit text sheet
public struct EditTextSheet: View {
    public let title: String
    public let placeholder: String
    @Binding public var text: String
    public let onDone: () -> Void
    
    public init(title: String, placeholder: String, text: Binding<String>, onDone: @escaping () -> Void) {
        self.title = title
        self.placeholder = placeholder
        self._text = text
        self.onDone = onDone
    }

    public var body: some View {
        SheetContainer {
            SheetHeader(title: title, onClose: onDone, closeButtonTitle: "Done")
                .padding(.bottom, 16)
            
            TextField(placeholder, text: $text)
                .textFieldStyle(.roundedBorder)
                .autocorrectionDisabled(placeholder.lowercased() == "username")
                .textInputAutocapitalization(placeholder.lowercased() == "username" ? .never : .words)
            
            Spacer()
        }
        .presentationDetents([.medium])
    }
}

#Preview {
    EditTextSheet(title: "Edit Name", placeholder: "Name", text: .constant("John")) {}
}


