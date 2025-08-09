import SwiftUI
import UserNotifications

struct NotificationSettingsView: View {
    @Environment(\.presentationMode) var presentationMode
    
    // Notification preferences state
    @State private var pushNotificationsEnabled = true
    @State private var goalRemindersEnabled = true
    @State private var dailyCheckInsEnabled = true
    @State private var weeklyProgressEnabled = false
    @State private var achievementNotificationsEnabled = true
    @State private var motivationalQuotesEnabled = false
    
    // Timing preferences
    @State private var reminderTime = Date()
    @State private var showTimePicker = false
    
    // Permission status
    @State private var notificationPermissionStatus: UNAuthorizationStatus = .notDetermined
    
    var body: some View {
        ZStack {
            // Background
            Color.black.ignoresSafeArea()
            
            VStack(spacing: 0) {
                // Header
                HStack {
                    Button(action: {
                        presentationMode.wrappedValue.dismiss()
                    }) {
                        Image(systemName: "chevron.left")
                            .font(.title2)
                            .foregroundColor(.white)
                            .padding()
                    }
                    
                    Spacer()
                    
                    Text("Notifications")
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundColor(.white)
                    
                    Spacer()
                    
                    // Empty space to balance the header
                    Image(systemName: "chevron.left")
                        .font(.title2)
                        .foregroundColor(.clear)
                        .padding()
                }
                
                ScrollView {
                    VStack(spacing: 24) {
                        // Permission status section
                        if notificationPermissionStatus == .denied {
                            PermissionBannerView()
                        }
                        
                        // Main toggle section
                        NotificationSectionView(title: "PUSH NOTIFICATIONS") {
                            NotificationToggleRow(
                                iconName: "app.badge",
                                title: "Push Notifications",
                                subtitle: "Allow TunnelVision to send notifications",
                                isEnabled: $pushNotificationsEnabled,
                                isPrimary: true
                            )
                        }
                        
                        // Goal & Progress section
                        NotificationSectionView(title: "GOALS & PROGRESS") {
                            VStack(spacing: 1) {
                                NotificationToggleRow(
                                    iconName: "target",
                                    title: "Goal Reminders",
                                    subtitle: "Daily reminders to work on your goals",
                                    isEnabled: $goalRemindersEnabled
                                )
                                
                                Divider()
                                    .background(Color.gray.opacity(0.3))
                                    .padding(.horizontal, 20)
                                
                                NotificationToggleRow(
                                    iconName: "checkmark.circle",
                                    title: "Daily Check-ins",
                                    subtitle: "Reminders to log your daily progress",
                                    isEnabled: $dailyCheckInsEnabled
                                )
                                
                                Divider()
                                    .background(Color.gray.opacity(0.3))
                                    .padding(.horizontal, 20)
                                
                                NotificationToggleRow(
                                    iconName: "chart.line.uptrend.xyaxis",
                                    title: "Weekly Progress",
                                    subtitle: "Summary of your weekly achievements",
                                    isEnabled: $weeklyProgressEnabled
                                )
                            }
                        }
                        
                        // Motivation section
                        NotificationSectionView(title: "MOTIVATION") {
                            VStack(spacing: 1) {
                                NotificationToggleRow(
                                    iconName: "trophy",
                                    title: "Achievements",
                                    subtitle: "Celebrate when you reach milestones",
                                    isEnabled: $achievementNotificationsEnabled
                                )
                                
                                Divider()
                                    .background(Color.gray.opacity(0.3))
                                    .padding(.horizontal, 20)
                                
                                NotificationToggleRow(
                                    iconName: "quote.bubble",
                                    title: "Motivational Quotes",
                                    subtitle: "Daily inspiration to keep you going",
                                    isEnabled: $motivationalQuotesEnabled
                                )
                            }
                        }
                        
                        // Timing section
                        if goalRemindersEnabled || dailyCheckInsEnabled {
                            NotificationSectionView(title: "TIMING") {
                                Button(action: {
                                    showTimePicker.toggle()
                                }) {
                                    HStack {
                                        Image(systemName: "clock")
                                            .font(.system(size: 22))
                                            .foregroundColor(.white)
                                            .frame(width: 36)
                                        
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text("Reminder Time")
                                                .font(.system(size: 18))
                                                .foregroundColor(.white)
                                            
                                            Text(reminderTime, style: .time)
                                                .font(.system(size: 14))
                                                .foregroundColor(.gray)
                                        }
                                        
                                        Spacer()
                                        
                                        Image(systemName: "chevron.right")
                                            .foregroundColor(.gray)
                                    }
                                    .padding(.vertical, 16)
                                    .padding(.horizontal, 20)
                                }
                                .background(Color.secondary.opacity(0.2))
                            }
                        }
                        
                        Spacer(minLength: 60)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 20)
                }
            }
        }
        .navigationBarHidden(true)
        .sheet(isPresented: $showTimePicker) {
            TimePickerSheet(selectedTime: $reminderTime)
        }
        .onAppear {
            checkNotificationPermissions()
        }
    }
    
    private func checkNotificationPermissions() {
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            DispatchQueue.main.async {
                self.notificationPermissionStatus = settings.authorizationStatus
            }
        }
    }
}

// MARK: - Supporting Views

struct NotificationSectionView<Content: View>: View {
    let title: String
    let content: Content
    
    init(title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(.gray)
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
            
            content
                .background(Color.secondary.opacity(0.2))
                .cornerRadius(16)
        }
    }
}

struct NotificationToggleRow: View {
    let iconName: String
    let title: String
    let subtitle: String
    @Binding var isEnabled: Bool
    var isPrimary: Bool = false
    
    var body: some View {
        HStack {
            // Icon
            Image(systemName: iconName)
                .font(.system(size: 22))
                .foregroundColor(.white)
                .frame(width: 36)
            
            // Text content
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 18))
                    .foregroundColor(.white)
                
                Text(subtitle)
                    .font(.system(size: 14))
                    .foregroundColor(.gray)
                    .fixedSize(horizontal: false, vertical: true)
            }
            
            Spacer()
            
            // Toggle
            Toggle("", isOn: $isEnabled)
                .labelsHidden()
                .toggleStyle(SwitchToggleStyle(tint: isPrimary ? .blue : .orange))
        }
        .padding(.vertical, 16)
        .padding(.horizontal, 20)
    }
}

struct PermissionBannerView: View {
    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Image(systemName: "bell.slash")
                    .font(.system(size: 20))
                    .foregroundColor(.orange)
                
                VStack(alignment: .leading, spacing: 4) {
                    Text("Notifications Disabled")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.white)
                    
                    Text("Enable notifications in Settings to get reminders and updates")
                        .font(.system(size: 14))
                        .foregroundColor(.gray)
                        .fixedSize(horizontal: false, vertical: true)
                }
                
                Spacer()
            }
            
            Button(action: {
                // Open iOS Settings
                if let settingsUrl = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(settingsUrl)
                }
            }) {
                Text("Open Settings")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(Color.orange)
                    .cornerRadius(8)
            }
        }
        .padding(16)
        .background(Color.orange.opacity(0.1))
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.orange.opacity(0.3), lineWidth: 1)
        )
    }
}

struct TimePickerSheet: View {
    @Binding var selectedTime: Date
    @Environment(\.presentationMode) var presentationMode
    
    var body: some View {
        NavigationView {
            VStack {
                DatePicker(
                    "Reminder Time",
                    selection: $selectedTime,
                    displayedComponents: .hourAndMinute
                )
                .datePickerStyle(WheelDatePickerStyle())
                .labelsHidden()
                .padding()
                
                Spacer()
            }
            .navigationTitle("Reminder Time")
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarItems(
                leading: Button("Cancel") {
                    presentationMode.wrappedValue.dismiss()
                },
                trailing: Button("Done") {
                    presentationMode.wrappedValue.dismiss()
                }
            )
        }
        .preferredColorScheme(.dark)
    }
}

// MARK: - Preview
struct NotificationSettingsView_Previews: PreviewProvider {
    static var previews: some View {
        NotificationSettingsView()
    }
} 