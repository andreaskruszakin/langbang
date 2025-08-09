// SupabaseImports.swift
// A helper file to simplify Supabase imports across the app

import Foundation
import SwiftUI
import Combine
import Supabase

// Re-export Supabase classes without using module paths
// This is a simple import file - import this single file in your views
// instead of importing multiple Supabase-related files

// No module exports needed - these files are already in the same target
// and are directly accessible

func testSupabaseImports() {
    print("Supabase imports loaded successfully")
    // Create a test client to verify
    let client = SupabaseClient(
        supabaseURL: URL(string: "https://yblncmeaawxbltadiaio.supabase.co")!,
        supabaseKey: "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InlibG5jbWVhYXd4Ymx0YWRpYWlvIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NDY4MDYyNDUsImV4cCI6MjA2MjM4MjI0NX0.Ne4qPhf0JWfRW6M_U3hT1nK7XRBXSoCYIjTQ6JcdCOg"
    )
    print("Created client: \(client)")
} 