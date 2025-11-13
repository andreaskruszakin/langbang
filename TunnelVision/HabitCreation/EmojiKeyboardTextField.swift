import SwiftUI
import UIKit

struct EmojiKeyboardTextField: UIViewRepresentable {
	@Binding var capturedEmoji: String?
	@Binding var isFirstResponder: Bool
	
	func makeCoordinator() -> Coordinator { Coordinator(self) }
	
	func makeUIView(context: Context) -> UITextField {
		let tf = EmojiTextField()
		tf.delegate = context.coordinator
		tf.autocorrectionType = .no
		tf.spellCheckingType = .no
		tf.keyboardType = .default
		tf.text = ""
		tf.tintColor = .clear
		tf.addTarget(context.coordinator, action: #selector(Coordinator.editingChanged(_:)), for: .editingChanged)
		tf.addTarget(context.coordinator, action: #selector(Coordinator.editingEnded(_:)), for: .editingDidEnd)
		return tf
	}
	
	func updateUIView(_ uiView: UITextField, context: Context) {
		if isFirstResponder {
			if !uiView.isFirstResponder { uiView.becomeFirstResponder() }
		} else {
			if uiView.isFirstResponder { uiView.resignFirstResponder() }
		}
	}
	
	class Coordinator: NSObject, UITextFieldDelegate {
		var parent: EmojiKeyboardTextField
		init(_ parent: EmojiKeyboardTextField) { self.parent = parent }
		
		@objc func editingChanged(_ sender: UITextField) {
			guard let text = sender.text, !text.isEmpty else { return }
			if let emoji = firstEmoji(in: text) {
		 let newEmoji = emoji
			 Task { @MainActor [weak sender] in
				 parent.capturedEmoji = newEmoji
				 parent.isFirstResponder = false
				 sender?.text = ""
			 }
			}
		}

		@objc func editingEnded(_ sender: UITextField) {
			// User dismissed keyboard without picking an emoji
		 Task { @MainActor in
			 parent.isFirstResponder = false
		 }
		}
		
		func textField(_ textField: UITextField, shouldChangeCharactersIn range: NSRange, replacementString string: String) -> Bool { true }
		
	func textFieldDidEndEditing(_ textField: UITextField) {
		 Task { @MainActor in
			 parent.isFirstResponder = false
		 }
		}
		
		private func firstEmoji(in s: String) -> String? {
			for ch in s {
				if ch.unicodeScalars.contains(where: { $0.properties.isEmoji || $0.properties.isEmojiPresentation }) {
					return String(ch)
				}
			}
			return nil
		}
	}
}

private class EmojiTextField: UITextField {
	// Returning non-nil helps surface the emoji keyboard
	override var textInputContextIdentifier: String? { "emoji.input" }
	
	override var textInputMode: UITextInputMode? {
		for mode in UITextInputMode.activeInputModes {
			if mode.primaryLanguage == "emoji" { return mode }
		}
		return super.textInputMode
	}
}
