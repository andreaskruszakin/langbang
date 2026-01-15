import SwiftUI

// AuthTextField is now a typealias to the centralized StyledTextField.
// See: DesignSystem/Inputs/StyledTextField.swift
//
// This file is kept for backward compatibility.
// New code should use StyledTextField directly.

#Preview {
    VStack(spacing: 16) {
        StyledTextField(
            placeholder: "Your Email",
            text: .constant(""),
            keyboardType: .emailAddress
        )
        
        StyledTextField(
            placeholder: "Your Name",
            text: .constant("David"),
            autocapitalization: .words
        )
    }
    .padding()
    .authBackground()
}

