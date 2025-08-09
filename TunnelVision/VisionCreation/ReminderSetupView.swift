import SwiftUI
import Foundation  // For Date related functionality
import Supabase

// Notification extension for clean navigation
extension Notification.Name {
    static let navigateToProfile = Notification.Name("NavigateToProfile")
    static let dismissVisionCreationFlow = Notification.Name("DismissVisionCreationFlow")
    static let visionCreated = Notification.Name("VisionCreated")
}

// Import necessary project components
// The VisionModel and VisionManager are defined in VisionManager.swift
// The VisionCreationState is defined in VisionCreationState.swift
// The SupabaseManager is defined in Supabase/SupabaseManager.swift

// This file is part of the Vision Creation flow.
// It allows users to configure reminders for their vision activity.
// It uses the shared VisionCreationState to maintain state across the flow.
// Note: This file requires VisionCreationState.swift to be in the same module.

struct ReminderSetupView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var state: VisionCreationState
    
    // Local state for UI
    @State private var showTimePicker = false
    @State private var isSaving = false
    @State private var showError = false
    @State private var errorMessage = ""
    @State private var savedVision: VisionModel? = nil
    @State private var showVisionTracker = false  // State for showing VisionTrackerView
    
    // Callback when setup is complete
    var onComplete: () -> Void
    
    // Time formatter
    private let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter
    }()
    
    var body: some View {
        ZStack {
            // Background
            Color.black.ignoresSafeArea()
            
            VStack(spacing: 0) {
                // Header with back button and title
                HStack {
                    Button(action: {
                        dismiss()
                    }) {
                        Image(systemName: "chevron.left")
                            .font(.title2)
                            .foregroundColor(.white)
                    }
                    
                    Spacer()
                    
                    Text("NEW VISION")
                        .font(.headline)
                        .fontWeight(.bold)
                        .foregroundColor(.white)
                }
                .padding(.horizontal)
                .padding(.top, 16)
                .padding(.bottom, 40)
                
                Spacer()
                
                // Main content
                VStack(alignment: .leading, spacing: 24) {
                    // Heading text - Properly aligned flowing sentence
                    VStack(alignment: .leading, spacing: 0) {
                        // First line: "The goal is to stay"
                        Text("The goal is to stay")
                            .font(.system(size: 30, weight: .semibold))
                            .foregroundColor(Color.gray.opacity(0.8))
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                        
                        // Second line: Icon + "consistent and build"
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Image(systemName: "arrow.trianglehead.2.clockwise.rotate.90")
                                .font(.system(size: 28, weight: .semibold))
                                .foregroundColor(.white)
                            
                            (Text("consistent")
                                .font(.system(size: 30, weight: .semibold))
                                .foregroundColor(.white) +
                            Text(" and build")
                                .font(.system(size: 30, weight: .semibold))
                                .foregroundColor(Color.gray.opacity(0.8)))
                            .multilineTextAlignment(.leading)
                            .lineLimit(nil)
                            .fixedSize(horizontal: false, vertical: true)
                        }
                        
                        // Third line: "a daily habit." - Aligned with container edge
                        Text("a daily habit.")
                            .font(.system(size: 30, weight: .semibold))
                            .foregroundColor(Color.gray.opacity(0.8))
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.trailing, 20) // Right padding for text wrapping
                    .padding(.bottom, 60)
                }
                
                Spacer()
                
                // Reminder setup section
                VStack {
                    HStack {
                        Text("Reminder at")
                            .foregroundColor(.gray)
                            .font(.system(size: 20, weight: .semibold))
                        
                        Spacer()
                            .frame(width: 16)
                        
                        // Time button
                        Button(action: {
                            if state.reminderOn {
                                showTimePicker = true
                            }
                        }) {
                            Text(timeFormatter.string(from: state.reminderTime))
                                .font(.system(size: 24, weight: .bold))
                                .foregroundColor(state.reminderOn ? .white : .gray)
                                .padding(.vertical, 8)
                                .padding(.horizontal, 20)
                                .background(
                                    RoundedRectangle(cornerRadius: 8)
                                        .fill(Color.gray.opacity(0.3))
                                )
                        }
                        .disabled(!state.reminderOn)
                        
                        Spacer()
                        
                        // Toggle switch
                        Toggle("", isOn: $state.reminderOn)
                            .toggleStyle(SwitchToggleStyle(tint: .white))
                            .labelsHidden()
                    }
                    .padding(.vertical, 16)
                    .padding(.horizontal, 20)
                }
                .background(Color.gray.opacity(0.2))
                .cornerRadius(16)
                .padding(.horizontal)
                .padding(.bottom, 60)
                
                // Continue button
                Button(action: {
                    print("🔘 Continue button tapped in ReminderSetupView")
                    // Save to Supabase and complete the flow
                    saveVisionToSupabase()
                }) {
                    if isSaving {
                        ProgressView()
                            .tint(.black)
                    } else {
                        Text("Continue")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundColor(.black)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(Color.white)
                .cornerRadius(12)
                .padding(.horizontal)
                .padding(.bottom, 50)
                .disabled(isSaving)
            }
            
            // Time picker overlay
            if showTimePicker {
                VStack {
                    Spacer()
                    
                    VStack(spacing: 0) {
                        // Time picker header
                        HStack {
                            Button(action: {
                                showTimePicker = false
                            }) {
                                Text("Cancel")
                                    .foregroundColor(.white)
                            }
                            
                            Spacer()
                            
                            Button(action: {
                                showTimePicker = false
                            }) {
                                Text("Done")
                                    .fontWeight(.bold)
                                    .foregroundColor(.white)
                            }
                        }
                        .padding()
                        .background(Color.gray.opacity(0.2))
                        
                        // Time picker
                        DatePicker("", selection: $state.reminderTime, displayedComponents: .hourAndMinute)
                            .datePickerStyle(.wheel)
                            .labelsHidden()
                            .background(Color.black)
                            .colorScheme(.dark) // Ensure dark mode for the picker
                    }
                    .background(Color.black)
                    .cornerRadius(12)
                    .padding(.horizontal)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.black.opacity(0.8))
                .ignoresSafeArea()
                .transition(.opacity)
                .onTapGesture {
                    // Dismiss when tapping outside the picker
                    showTimePicker = false
                }
            }
        }
        .alert("Error Saving Vision", isPresented: $showError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage)
        }
        .sheet(isPresented: $showVisionTracker, onDismiss: {
            // Handle case where sheet is dismissed interactively (swipe down)
            print("🔄 VisionTrackerView sheet dismissed interactively")
            
            // Send notification to dismiss the entire vision creation flow from ProfileView
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                NotificationCenter.default.post(name: .dismissVisionCreationFlow, object: nil)
                print("📱 Sent notification to dismiss entire vision creation flow (interactive)")
            }
            
            // Then redirect to ProfileView
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                NotificationCenter.default.post(name: .navigateToProfile, object: nil)
                print("📱 Redirecting to ProfileView after interactive dismissal")
            }
        }) {
            if let vision = savedVision {
                VisionTrackerView(
                    visionId: vision.id ?? UUID(),
                    identity: vision.identity,
                    action: vision.action,
                    schedule: vision.days,
                    streakDays: 0,
                    reminderOn: vision.reminder_on,
                    reminderAt: vision.reminder_at,
                    dismissEntireFlow: {
                        print("🎯 VisionTrackerView dismissed - dismissing entire vision creation flow")
                        
                        // Immediately dismiss VisionTrackerView
                        showVisionTracker = false
                        
                        // Send notification to dismiss the entire vision creation flow from ProfileView
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                            NotificationCenter.default.post(name: .dismissVisionCreationFlow, object: nil)
                            print("📱 Sent notification to dismiss entire vision creation flow")
                        }
                        
                        // Then redirect to ProfileView
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                            NotificationCenter.default.post(name: .navigateToProfile, object: nil)
                            print("📱 Redirecting to ProfileView after dismissing vision flow")
                        }
                    }
                )
            }
        }
        .onAppear {
            print("🟢 ReminderSetupView appeared")
            print("🔍 Current state - reminderOn: \(state.reminderOn), selectedDays: \(state.selectedDays)")
            print("🔍 State navigation flags - showReminderSetup: \(state.showReminderSetup)")
        }
        .onDisappear {
            print("🔴 ReminderSetupView disappeared")
        }
        .onChange(of: state.showReminderSetup) { newValue in
            print("⚠️ showReminderSetup changed to: \(newValue)")
            if !newValue {
                print("🚨 showReminderSetup was set to false - this might cause dismissal!")
            }
        }
    }
    
    // Save the completed vision to Supabase
    private func saveVisionToSupabase() {
        print("🚀 saveVisionToSupabase called")
        isSaving = true
        
        // 🔍 Add this to debug the session/token
        print("✅ Session access token: \(SupabaseManager.shared.client.auth.currentSession?.accessToken ?? "nil")")
        
        // Create a Vision object from the state
        guard let userId = SupabaseManager.shared.client.auth.currentUser?.id else {
            // Handle the case where there's no current user
            print("❌ No current user found")
            errorMessage = "You need to be logged in to create a vision"
            showError = true
            isSaving = false
            return
        }
        
        print("🧪 Current Supabase user ID: \(userId)")
        // Format the days as a comma-separated string
        let daysString = state.getDaysString()
        print("📅 Days string: \(daysString)")
        
        // Format the reminder time as a time string if reminders are enabled
        let reminderTimeString = state.getReminderTimeString()
        print("⏰ Reminder time string: \(reminderTimeString ?? "nil")")
        
        // Create the Vision object
        let vision = VisionModel(
            id: nil, // This will be auto-generated by Supabase
            user_id: userId,
            created_at: nil, // This will be auto-generated by Supabase
            identity: state.identity,
            action: state.action,
            days: daysString,
            reminder_on: state.reminderOn,
            reminder_at: reminderTimeString
        )
        
        print("🔨 Created vision object: \(vision)")
        
        // Save to Supabase
        Task {
            do {
                print("💾 Attempting to save vision to Supabase...")
                let createdVision = try await VisionManager.createVision(vision)
                print("✅ Vision created successfully: \(createdVision)")
                
                // Update UI on the main thread
                await MainActor.run {
                    isSaving = false
                    
                    // Store the created vision ID for the tracker
                    if createdVision.id != nil {
                        savedVision = createdVision
                        print("🎯 Vision saved successfully! Opening VisionTrackerView...")
                        
                        // Notify ProfileView that a new vision was created
                        NotificationCenter.default.post(name: .visionCreated, object: nil)
                        print("📢 Sent notification that new vision was created")
                        
                        // Show VisionTrackerView with the saved vision data
                        showVisionTracker = true
                    } else {
                        // Vision was created but ID is missing
                        print("⚠️ Vision created but ID is missing")
                        errorMessage = "Vision created but ID is missing"
                        showError = true
                    }
                }
            } catch {
                // Handle errors
                print("❌ Error saving vision: \(error)")
                await MainActor.run {
                    errorMessage = "Failed to save vision: \(error.localizedDescription)"
                    showError = true
                    isSaving = false
                }
            }
        }
    }
}

#Preview {
    ReminderSetupView(state: VisionCreationState(), onComplete: {})
}
