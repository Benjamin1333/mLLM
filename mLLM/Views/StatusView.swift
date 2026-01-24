import SwiftUI

/// Displays the current state of the assistant
struct StatusView: View {
    let state: AssistantState

    @State private var dotCount = 0
    private let timer = Timer.publish(every: 0.5, on: .main, in: .common).autoconnect()

    var body: some View {
        HStack(spacing: 8) {
            // Status icon with animation
            statusIcon
                .font(.subheadline)

            // Status text
            Text(statusText)
                .font(.subheadline)
                .foregroundColor(statusColor)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(statusBackgroundColor)
        .clipShape(Capsule())
        .onReceive(timer) { _ in
            if state.isActive {
                dotCount = (dotCount + 1) % 4
            }
        }
    }

    @ViewBuilder
    private var statusIcon: some View {
        switch state {
        case .idle:
            Image(systemName: "circle")
                .foregroundColor(.secondary)
        case .listening:
            Image(systemName: "waveform")
                .foregroundColor(.red)
                .symbolEffect(.variableColor.iterative)
        case .thinking:
            ProgressView()
                .scaleEffect(0.8)
        case .speaking:
            Image(systemName: "speaker.wave.2")
                .foregroundColor(.green)
                .symbolEffect(.variableColor.iterative)
        case .error:
            Image(systemName: "exclamationmark.triangle")
                .foregroundColor(.red)
        }
    }

    private var statusText: String {
        let dots = String(repeating: ".", count: dotCount)
        switch state {
        case .idle:
            return "Ready"
        case .listening:
            return "Listening\(dots)"
        case .thinking:
            return "Thinking\(dots)"
        case .speaking:
            return "Speaking\(dots)"
        case .error(let message):
            return message
        }
    }

    private var statusColor: Color {
        switch state {
        case .idle:
            return .secondary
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

    private var statusBackgroundColor: Color {
        switch state {
        case .idle:
            return Color(.systemGray6)
        case .listening:
            return Color.red.opacity(0.1)
        case .thinking:
            return Color.orange.opacity(0.1)
        case .speaking:
            return Color.green.opacity(0.1)
        case .error:
            return Color.red.opacity(0.1)
        }
    }
}

// MARK: - Preview

#Preview("All States") {
    VStack(spacing: 20) {
        StatusView(state: .idle)
        StatusView(state: .listening)
        StatusView(state: .thinking)
        StatusView(state: .speaking)
        StatusView(state: .error("Microphone access denied"))
    }
    .padding()
}
