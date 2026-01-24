import SwiftUI

/// Main view of the voice assistant app
struct ContentView: View {
    @StateObject private var viewModel = AssistantViewModel()
    @State private var showSettings = false
    @State private var showModelPicker = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Chat messages
                ChatView(messages: viewModel.messages)

                // Live transcript (when listening)
                if viewModel.state == .listening && !viewModel.currentTranscript.isEmpty {
                    TranscriptView(transcript: viewModel.currentTranscript)
                }

                Divider()

                // Bottom control area
                ControlPanel(
                    state: viewModel.state,
                    selectedLanguage: $viewModel.selectedLanguage,
                    isModelLoaded: viewModel.isModelLoaded,
                    onMicTap: handleMicTap,
                    onStop: viewModel.cancel
                )
            }
            .navigationTitle("Voice Assistant")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "gear")
                    }
                }

                ToolbarItem(placement: .navigationBarTrailing) {
                    Menu {
                        Button("Clear Chat", role: .destructive) {
                            viewModel.clearConversation()
                        }
                        Button("Undo Last") {
                            viewModel.undoLastExchange()
                        }
                        Divider()
                        Button("Load Model") {
                            showModelPicker = true
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
            }
            .sheet(isPresented: $showSettings) {
                SettingsView(viewModel: viewModel)
            }
            .sheet(isPresented: $showModelPicker) {
                ModelPickerView(viewModel: viewModel)
            }
            .task {
                // Request permissions on launch
                await viewModel.requestPermissions()

                // Auto-load model if exists
                if viewModel.modelFileExists {
                    await viewModel.loadModel(from: viewModel.defaultModelPath)
                }
            }
        }
    }

    private func handleMicTap() {
        Task {
            switch viewModel.state {
            case .idle:
                await viewModel.startListening()
            case .listening:
                await viewModel.stopListening()
            default:
                break
            }
        }
    }
}

// MARK: - Transcript View

struct TranscriptView: View {
    let transcript: String

    var body: some View {
        HStack {
            Image(systemName: "waveform")
                .foregroundColor(.blue)

            Text(transcript)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .lineLimit(2)

            Spacer()
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(Color(.systemGray6))
    }
}

// MARK: - Control Panel

struct ControlPanel: View {
    let state: AssistantState
    @Binding var selectedLanguage: SupportedLanguage
    let isModelLoaded: Bool
    let onMicTap: () -> Void
    let onStop: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            // Status text
            StatusView(state: state)

            HStack(spacing: 20) {
                // Language toggle
                Picker("Language", selection: $selectedLanguage) {
                    ForEach(SupportedLanguage.allCases) { language in
                        Text(language.displayName)
                            .tag(language)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 160)

                Spacer()

                // Stop button (when active)
                if state.isActive {
                    Button(action: onStop) {
                        Image(systemName: "stop.fill")
                            .font(.title2)
                            .foregroundColor(.white)
                            .frame(width: 50, height: 50)
                            .background(Color.red)
                            .clipShape(Circle())
                    }
                }

                // Microphone button
                MicrophoneButton(
                    state: state,
                    isModelLoaded: isModelLoaded,
                    action: onMicTap
                )
            }
        }
        .padding()
        .background(Color(.systemBackground))
    }
}

// MARK: - Preview

#Preview {
    ContentView()
}
