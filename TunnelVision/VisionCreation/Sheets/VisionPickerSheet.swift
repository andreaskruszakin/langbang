import SwiftUI

struct VisionPickerSheet: View {
    @Binding var selection: String?
    @State private var name: String = ""
    @State private var emoji: String = "⛰️"
    @State private var showSwitchMenu: Bool = false
    @State private var showAppPicker: Bool = false
    @Binding var blockedApps: [String]
    @Environment(\.dismiss) private var dismiss

    private let existingVisions: [(String,String)] = [
        ("🔥", "Bad Apps"),
        ("🛑", "Block List"),
        ("🏯", "Focused Castle"),
        ("🪄", "To Avoid"),
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 32) {
                    // Title row (emoji + name + switch)
                    HStack(spacing: 8) {
                        Text(emoji)
                            .font(.system(.title))
                            .onTapGesture { /* future: open emoji picker */ }
                        TextField("Vision name", text: $name)
                            .font(.system(.title, weight: .medium))
                            .foregroundStyle(.white)
                            .padding(.horizontal)
                            .frame(height: 40)
                        Menu {
                            ForEach(existingVisions, id: \.1) { item in
                                Button("\(item.0) \(item.1)") { selection = item.1 }
                            }
                            Divider()
                            Button("+ New Vision") { selection = name.isEmpty ? "New Vision" : name }
                        } label: {
                            Text("Switch \u{F188}") // chevron down alt
                                .font(.system(.subheadline, weight: .medium))
                                .padding(8)
                                .background(Color.white.opacity(0.15))
                                .clipShape(Capsule())
                        }
                    }

                    // Select Apps card
                    VStack(alignment: .leading, spacing: 12) {
                        Button {
                            showAppPicker = true
                        } label: {
                            HStack(spacing: 24) {
                                Image(systemName: "apps.iphone")
                                    .font(.system(size: 22))
                                    .foregroundStyle(.white)
                                    .frame(width: 22, height: 22)
                                Text("Select Apps")
                                    .font(.system(.title3))
                                    .foregroundStyle(.primary)
                                Spacer()
                            }
                            .padding(.vertical, 16)
                        }
                        .buttonStyle(.plain)
                        .padding(.horizontal, 16)
                        .frame(maxWidth: .infinity)
                        .background(Color.white.opacity(0.08))
                        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))

                        Text("Selected apps will be blocked during your habit")
                            .font(.body)
                            .foregroundStyle(.gray)
                    }

                    // Save button
                    Button("Save") {
                        selection = name.isEmpty ? selection : name
                        dismiss()
                    }
                    .font(.headline)
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(Color.white)
                    .clipShape(Capsule())
                }
                .padding(.horizontal, 16)
                .padding(.top, 32)
            }
            .navigationTitle("List")
            .navigationBarTitleDisplayMode(.inline)
        }
        .sheet(isPresented: $showAppPicker) {
            AppsPickerView(selected: $blockedApps)
                .presentationDetents([.large])
        }
    }
}

private struct AppsPickerView: View {
    @Binding var selected: [String]
    @Environment(\.dismiss) private var dismiss
    private let allApps: [String] = ["Instagram", "TikTok", "YouTube", "Twitter", "Reddit"]

    var body: some View {
        NavigationStack {
            List {
                ForEach(allApps, id: \.self) { app in
                    HStack {
                        Text(app)
                        Spacer()
                        if selected.contains(app) { Image(systemName: "checkmark").foregroundStyle(.blue) }
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        if let idx = selected.firstIndex(of: app) { selected.remove(at: idx) } else { selected.append(app) }
                    }
                }
            }
            .navigationTitle("Apps")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
}


