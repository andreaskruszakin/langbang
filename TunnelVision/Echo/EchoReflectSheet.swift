import SwiftUI

struct EchoReflectSheet: View {
    @State private var reflectionText: String = ""
    
    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            // Header
            VStack(alignment: .leading, spacing: 8) {
                Text("What’s one thing you wish you handled better lately?")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundColor(.white)
                    .multilineTextAlignment(.leading)
                
                Text("Keep it simple. Say it straight.")
                    .font(.system(size: 15))
                    .foregroundColor(.gray)
            }
            .padding(.top, 32)
            
            // Input Field
            VStack(alignment: .leading, spacing: 8) {
                ZStack(alignment: .topLeading) {
                    if reflectionText.isEmpty {
                        Text("e.g., managing my time better")
                            .foregroundColor(.gray.opacity(0.7))
                            .padding(.horizontal, 16)
                            .padding(.vertical, 16)
                    }
                    
                    TextEditor(text: $reflectionText)
                        .scrollContentBackground(.hidden)
                        .background(Color.clear)
                        .foregroundColor(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .frame(height: 100)
                }
                .background(
                    Group {
                        if #available(iOS 26.0, *) {
                            RoundedRectangle(cornerRadius: 16)
                                .fill(.clear)
                                .glassEffect(in: .rect(cornerRadius: 16.0)) // apply glass to the background container
                        } else {
                            RoundedRectangle(cornerRadius: 16)
                                .stroke(Color.white.opacity(0.15), lineWidth: 2)
                        }
                    }
                )
                
                Text("Add a bit more detail")
                    .font(.caption)
                    .foregroundColor(.gray)
            }
            
            Spacer()
            
            // Continue Button
            Group {
                if #available(iOS 26.0, *) {
                    Button(action: {
                        // Action to continue
                    }) {
                        Text("Continue")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundColor(.black) // black text
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                    }
                    .tint(.white) // white tint for glass style
                    .buttonStyle(.glassProminent)
                } else {
                    Button(action: {
                        // Action to continue
                    }) {
                        Text("Continue")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundColor(.black) // black text
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(Color.white) // white background to mimic tint
                            .cornerRadius(30)
                    }
                }
            }
            .padding(.bottom, 20)
        }
        .padding(.horizontal, 24)
        .background(Color(red: 0.07, green: 0.07, blue: 0.07).ignoresSafeArea())
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}

struct EchoReflectSheet_Previews: PreviewProvider {
    static var previews: some View {
        EchoReflectSheet()
            .preferredColorScheme(.dark)
    }
}
