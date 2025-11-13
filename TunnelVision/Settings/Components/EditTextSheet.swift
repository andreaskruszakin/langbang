import SwiftUI

// MARK: - Reusable edit text sheet
struct EditTextSheet: View {
    let title: String
    let placeholder: String
    @Binding var text: String
    let onDone: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text(title).font(.title2).bold()
                Spacer()
                Button("Done", action: onDone)
            }
            TextField(placeholder, text: $text)
                .textFieldStyle(.roundedBorder)
                .autocorrectionDisabled(placeholder.lowercased() == "username")
                .textInputAutocapitalization(placeholder.lowercased() == "username" ? .never : .words)
            Spacer()
        }
        .padding()
        .presentationDetents([.medium])
    }
}

#Preview {
    EditTextSheet(title: "Edit Name", placeholder: "Name", text: .constant("John")) {}
}


