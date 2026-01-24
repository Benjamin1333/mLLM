import SwiftUI

/// Displays the chat conversation history
struct ChatView: View {
    let messages: [ChatMessage]

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 12) {
                    ForEach(messages) { message in
                        MessageBubble(message: message)
                            .id(message.id)
                    }
                }
                .padding()
            }
            .onChange(of: messages.count) { _, _ in
                // Scroll to bottom when new message arrives
                if let lastMessage = messages.last {
                    withAnimation(.easeOut(duration: 0.3)) {
                        proxy.scrollTo(lastMessage.id, anchor: .bottom)
                    }
                }
            }
            .onChange(of: messages.last?.content) { _, _ in
                // Also scroll during streaming
                if let lastMessage = messages.last {
                    proxy.scrollTo(lastMessage.id, anchor: .bottom)
                }
            }
        }
        .background(Color(.systemGroupedBackground))
    }
}

// MARK: - Message Bubble

struct MessageBubble: View {
    let message: ChatMessage

    var body: some View {
        HStack {
            if message.role == .user {
                Spacer(minLength: 60)
            }

            VStack(alignment: message.role == .user ? .trailing : .leading, spacing: 4) {
                // Role indicator
                if message.role == .tool {
                    Label("Search Result", systemImage: "magnifyingglass")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                // Message content
                HStack(alignment: .bottom, spacing: 4) {
                    Text(message.content)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(bubbleColor)
                        .foregroundColor(textColor)
                        .clipShape(RoundedRectangle(cornerRadius: 18))

                    // Streaming indicator
                    if message.isStreaming {
                        ProgressView()
                            .scaleEffect(0.7)
                    }
                }

                // Timestamp
                Text(message.timestamp.formatted(date: .omitted, time: .shortened))
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }

            if message.role == .assistant || message.role == .tool {
                Spacer(minLength: 60)
            }
        }
    }

    private var bubbleColor: Color {
        switch message.role {
        case .user:
            return .blue
        case .assistant:
            return Color(.systemGray5)
        case .tool:
            return Color(.systemGray6)
        case .system:
            return Color(.systemYellow).opacity(0.3)
        }
    }

    private var textColor: Color {
        switch message.role {
        case .user:
            return .white
        default:
            return .primary
        }
    }
}

// MARK: - Empty State

struct EmptyChatView: View {
    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "waveform.circle")
                .font(.system(size: 60))
                .foregroundColor(.secondary)

            Text("No messages yet")
                .font(.headline)
                .foregroundColor(.secondary)

            Text("Tap the microphone button to start speaking")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding()
    }
}

// MARK: - Preview

#Preview("Chat View") {
    ChatView(messages: [
        .user("Hallo, wie geht es dir?"),
        .assistant("Hallo! Mir geht es gut, danke der Nachfrage. Wie kann ich Ihnen heute helfen?"),
        .user("Was ist die Hauptstadt von Frankreich?"),
        .assistant("Die Hauptstadt von Frankreich ist Paris.", isStreaming: true)
    ])
}

#Preview("Message Bubble - User") {
    MessageBubble(message: .user("This is a user message"))
        .padding()
}

#Preview("Message Bubble - Assistant") {
    MessageBubble(message: .assistant("This is an assistant response with some longer text to show wrapping."))
        .padding()
}
