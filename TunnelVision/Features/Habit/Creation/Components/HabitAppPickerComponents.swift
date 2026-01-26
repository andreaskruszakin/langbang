import SwiftUI
import FamilyControls
import ManagedSettings

// MARK: - Header Section

/// Header displaying title and subtitle for the blocked apps sheet.
struct BlockedAppsHeader: View {
    let habitName: String
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Blocked Apps")
                .font(.title.weight(.bold))
                .foregroundStyle(.white)
            
            Text("These apps will remain blocked during your \(habitName) habits")
                .font(.subheadline)
                .foregroundStyle(.gray)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Apps Section Header

/// Section header showing app count and Add/Remove button.
struct BlockedAppsSectionHeader: View {
    let selectedCount: Int
    let maxApps: Int
    let onAddRemove: () -> Void
    
    var body: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Image(systemName: "apps.iphone")
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(.white)
                    
                    Text("Apps")
                        .font(.body.weight(.medium))
                        .foregroundStyle(.white)
                }
                
                Text("\(selectedCount)/\(maxApps) apps")
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(.gray)
            }
            
            Spacer()
            
            addRemoveButton
                .padding(.top, 4)
        }
    }
    
    @ViewBuilder
    private var addRemoveButton: some View {
        if #available(iOS 26.0, *) {
            Button(action: onAddRemove) {
                Text("ADD / REMOVE")
                    .font(.caption.weight(.bold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
            }
            .buttonStyle(.glassProminent)
            .tint(.blue)
            .foregroundStyle(.white)
        } else {
            Button(action: onAddRemove) {
                Text("ADD / REMOVE")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(Color.blue)
                    .clipShape(Capsule())
            }
        }
    }
}

// MARK: - Selected Apps List

/// List of selected apps and categories with icons.
struct SelectedAppsList: View {
    let selection: FamilyActivitySelection
    
    var body: some View {
        VStack(spacing: 0) {
            let apps = Array(selection.applicationTokens)
            let categories = Array(selection.categoryTokens)
            
            ForEach(Array(apps.enumerated()), id: \.offset) { index, token in
                AppTokenRow(token: token)
                
                if index < apps.count - 1 || !categories.isEmpty {
                    listDivider
                }
            }
            
            ForEach(Array(categories.enumerated()), id: \.offset) { index, token in
                CategoryTokenRow(token: token)
                
                if index < categories.count - 1 {
                    listDivider
                }
            }
        }
        .background(Color.white.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
    
    private var listDivider: some View {
        Divider()
            .background(Color.gray.opacity(0.3))
            .padding(.horizontal, 16)
    }
}

// MARK: - Token Rows

/// Row displaying an app token with icon and name.
struct AppTokenRow: View {
    let token: ApplicationToken
    
    var body: some View {
        HStack(spacing: 14) {
            Label(token)
                .labelStyle(.iconOnly)
                .font(.largeTitle)
                .frame(width: 44, height: 44)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            
            Label(token)
                .labelStyle(.titleOnly)
                .font(.title3.weight(.medium))
                .foregroundStyle(.white)
            
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
}

/// Row displaying a category token with icon and name.
struct CategoryTokenRow: View {
    let token: ActivityCategoryToken
    
    var body: some View {
        HStack(spacing: 14) {
            Label(token)
                .labelStyle(.iconOnly)
                .font(.largeTitle)
                .frame(width: 44, height: 44)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            
            Label(token)
                .labelStyle(.titleOnly)
                .font(.title3.weight(.medium))
                .foregroundStyle(.white)
            
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
}

// MARK: - Add Apps Card

/// Placeholder card for adding apps when none are selected.
struct AddAppsPlaceholderCard: View {
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 12) {
                Image(systemName: "plus.circle.fill")
                    .font(.title2)
                    .foregroundStyle(.gray.opacity(0.5))
                
                Text("Add apps to block")
                    .font(.body.weight(.medium))
                    .foregroundStyle(.gray.opacity(0.5))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 32)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(style: StrokeStyle(lineWidth: 2, dash: [8, 6]))
                    .foregroundStyle(.gray.opacity(0.3))
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Authorization Views

/// View shown when Screen Time authorization is required.
struct ScreenTimeAuthRequiredView: View {
    let onRequestAuth: () -> Void
    
    var body: some View {
        VStack(spacing: 24) {
            Image(systemName: "lock.shield")
                .font(.system(size: 60))
                .foregroundStyle(.secondary)
            
            Text("Screen Time Permission Required")
                .font(.headline)
            
            Text("To block distracting apps while you focus, TunnelVision needs access to Screen Time.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            
            PrimaryButton(
                title: "Enable Screen Time",
                tintColor: .white,
                foregroundColor: .black,
                action: onRequestAuth
            )
            .padding(.horizontal, 40)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// View shown when Screen Time authorization was denied.
struct ScreenTimeAuthDeniedView: View {
    @Environment(\.appDependencies) private var dependencies
    let errorMessage: String
    
    var body: some View {
        VStack(spacing: 24) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 60))
                .foregroundStyle(.orange)
            
            Text("Permission Denied")
                .font(.headline)
            
            Text(errorMessage)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            
            PrimaryButton(
                title: "Open Settings",
                tintColor: .blue,
                action: {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        dependencies.urlOpener.open(url)
                    }
                }
            )
            .padding(.horizontal, 40)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Previews

#Preview("Header") {
    BlockedAppsHeader(habitName: "Morning Run")
        .padding()
        .background(Color.black)
}

#Preview("Section Header") {
    BlockedAppsSectionHeader(selectedCount: 3, maxApps: 50, onAddRemove: {})
        .padding()
        .background(Color.black)
}

#Preview("Add Placeholder") {
    AddAppsPlaceholderCard(onTap: {})
        .padding()
        .background(Color.black)
}
