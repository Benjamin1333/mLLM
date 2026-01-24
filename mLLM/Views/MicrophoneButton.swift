import SwiftUI

/// Animated microphone button for voice input
struct MicrophoneButton: View {
    let state: AssistantState
    let isModelLoaded: Bool
    let action: () -> Void

    @State private var isAnimating = false
    @State private var pulseScale: CGFloat = 1.0

    var body: some View {
        Button(action: action) {
            ZStack {
                // Pulse animation (when listening)
                if state == .listening {
                    Circle()
                        .fill(Color.red.opacity(0.3))
                        .frame(width: 80, height: 80)
                        .scaleEffect(pulseScale)
                        .animation(
                            Animation.easeInOut(duration: 1.0)
                                .repeatForever(autoreverses: true),
                            value: pulseScale
                        )
                }

                // Main button
                Circle()
                    .fill(buttonColor)
                    .frame(width: 70, height: 70)
                    .shadow(color: buttonColor.opacity(0.4), radius: 10, x: 0, y: 5)

                // Icon
                Image(systemName: buttonIcon)
                    .font(.system(size: 28, weight: .medium))
                    .foregroundColor(.white)
            }
        }
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1.0 : 0.6)
        .onAppear {
            if state == .listening {
                pulseScale = 1.2
            }
        }
        .onChange(of: state) { _, newState in
            if newState == .listening {
                pulseScale = 1.2
            } else {
                pulseScale = 1.0
            }
        }
    }

    private var buttonColor: Color {
        switch state {
        case .idle:
            return isModelLoaded ? .blue : .gray
        case .listening:
            return .red
        case .thinking:
            return .orange
        case .speaking:
            return .green
        case .error:
            return .red
        }
    }

    private var buttonIcon: String {
        switch state {
        case .idle:
            return "mic.fill"
        case .listening:
            return "mic.fill"
        case .thinking:
            return "brain"
        case .speaking:
            return "speaker.wave.2.fill"
        case .error:
            return "exclamationmark.triangle.fill"
        }
    }

    private var isEnabled: Bool {
        switch state {
        case .idle:
            return isModelLoaded
        case .listening:
            return true
        default:
            return false
        }
    }
}

// MARK: - Preview

#Preview("Idle") {
    VStack(spacing: 30) {
        MicrophoneButton(state: .idle, isModelLoaded: true, action: {})
        MicrophoneButton(state: .idle, isModelLoaded: false, action: {})
    }
    .padding()
}

#Preview("Listening") {
    MicrophoneButton(state: .listening, isModelLoaded: true, action: {})
        .padding()
}

#Preview("States") {
    HStack(spacing: 20) {
        MicrophoneButton(state: .thinking, isModelLoaded: true, action: {})
        MicrophoneButton(state: .speaking, isModelLoaded: true, action: {})
        MicrophoneButton(state: .error("Test"), isModelLoaded: true, action: {})
    }
    .padding()
}
