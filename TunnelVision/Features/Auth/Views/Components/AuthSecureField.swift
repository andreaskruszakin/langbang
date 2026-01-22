import SwiftUI

// AuthSecureField is now a typealias to the centralized StyledSecureField.
// See: DesignSystem/Inputs/StyledSecureField.swift
//
// This file is kept for backward compatibility.
// New code should use StyledSecureField directly.

#Preview {
    VStack(spacing: 16) {
        StyledSecureField(
            placeholder: "Your Password",
            text: .constant("")
        )
        
        StyledSecureField(
            placeholder: "Confirm Password",
            text: .constant("••••••")
        )
    }
    .padding()
    .authBackground()
}

