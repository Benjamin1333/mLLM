import SwiftUI

/// Settings view for configuring the assistant
struct SettingsView: View {
    @ObservedObject var viewModel: AssistantViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                // Language Section
                Section("Language") {
                    Picker("Speech Language", selection: $viewModel.selectedLanguage) {
                        ForEach(SupportedLanguage.allCases) { language in
                            Text(language.displayName)
                                .tag(language)
                        }
                    }
                }

                // Voice Output Section
                Section("Voice Output") {
                    Toggle("Auto-speak responses", isOn: $viewModel.settings.autoSpeak)
                    Toggle("Haptic feedback", isOn: $viewModel.settings.hapticFeedback)
                }

                // Tools Section
                Section("Tools") {
                    Toggle("Enable web search", isOn: $viewModel.settings.toolsEnabled)

                    if viewModel.settings.toolsEnabled {
                        Text("The assistant can search Wikipedia for information when needed.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }

                // Model Section
                Section("Model") {
                    HStack {
                        Text("Status")
                        Spacer()
                        Text(viewModel.isModelLoaded ? "Loaded" : "Not loaded")
                            .foregroundColor(viewModel.isModelLoaded ? .green : .secondary)
                    }

                    HStack {
                        Text("Context Size")
                        Spacer()
                        Text("\(viewModel.settings.llmConfig.contextSize) tokens")
                            .foregroundColor(.secondary)
                    }

                    HStack {
                        Text("Max Turns")
                        Spacer()
                        Stepper(
                            "\(viewModel.settings.maxConversationTurns)",
                            value: $viewModel.settings.maxConversationTurns,
                            in: 2...20
                        )
                    }
                }

                // About Section
                Section("About") {
                    HStack {
                        Text("Version")
                        Spacer()
                        Text("1.0.0")
                            .foregroundColor(.secondary)
                    }

                    HStack {
                        Text("Backend")
                        Spacer()
                        Text("llama.cpp (Metal)")
                            .foregroundColor(.secondary)
                    }

                    Link(destination: URL(string: "https://github.com/ggerganov/llama.cpp")!) {
                        HStack {
                            Text("llama.cpp GitHub")
                            Spacer()
                            Image(systemName: "arrow.up.right")
                                .font(.caption)
                        }
                    }
                }

                // Privacy Section
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Label("Privacy", systemImage: "lock.shield")
                            .font(.headline)

                        Text("All speech recognition and language processing happens locally on your device. No data is sent to external servers except when using the web search tool.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .padding(.vertical, 4)
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }
}

// MARK: - Model Picker View

struct ModelPickerView: View {
    @ObservedObject var viewModel: AssistantViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var customPath: String = ""
    @State private var isLoading = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                // Instructions
                Section {
                    VStack(alignment: .leading, spacing: 12) {
                        Label("Model Setup", systemImage: "cpu")
                            .font(.headline)

                        Text("Place a GGUF model file in the app's Documents folder, then load it here.")
                            .font(.subheadline)
                            .foregroundColor(.secondary)

                        Divider()

                        Text("Recommended: TinyLlama 1.1B Q4_K_M")
                            .font(.caption)
                            .foregroundColor(.secondary)

                        Text("RAM usage: ~1.5GB")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .padding(.vertical, 4)
                }

                // Default Path
                Section("Default Location") {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Documents/model.gguf")
                            .font(.system(.body, design: .monospaced))

                        HStack {
                            if viewModel.modelFileExists {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundColor(.green)
                                Text("File found")
                                    .foregroundColor(.green)
                            } else {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundColor(.red)
                                Text("File not found")
                                    .foregroundColor(.red)
                            }
                        }
                        .font(.caption)
                    }

                    if viewModel.modelFileExists {
                        Button {
                            loadDefaultModel()
                        } label: {
                            if isLoading {
                                ProgressView()
                                    .frame(maxWidth: .infinity)
                            } else {
                                Text("Load Model")
                                    .frame(maxWidth: .infinity)
                            }
                        }
                        .disabled(isLoading)
                    }
                }

                // Custom Path
                Section("Custom Path") {
                    TextField("Enter model path", text: $customPath)
                        .textContentType(.URL)
                        .autocapitalization(.none)

                    Button {
                        loadCustomModel()
                    } label: {
                        if isLoading {
                            ProgressView()
                                .frame(maxWidth: .infinity)
                        } else {
                            Text("Load from Custom Path")
                                .frame(maxWidth: .infinity)
                        }
                    }
                    .disabled(customPath.isEmpty || isLoading)
                }

                // Error Message
                if let error = errorMessage {
                    Section {
                        Text(error)
                            .foregroundColor(.red)
                            .font(.caption)
                    }
                }

                // Status
                if viewModel.isModelLoaded {
                    Section {
                        HStack {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundColor(.green)
                            Text("Model loaded successfully")
                                .foregroundColor(.green)
                        }
                    }
                }
            }
            .navigationTitle("Load Model")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }

                if viewModel.isModelLoaded {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button("Done") {
                            dismiss()
                        }
                    }
                }
            }
        }
    }

    private func loadDefaultModel() {
        isLoading = true
        errorMessage = nil

        Task {
            await viewModel.loadModel(from: viewModel.defaultModelPath)
            isLoading = false

            if !viewModel.isModelLoaded {
                errorMessage = "Failed to load model. Check the file format."
            }
        }
    }

    private func loadCustomModel() {
        isLoading = true
        errorMessage = nil

        Task {
            await viewModel.loadModel(from: customPath)
            isLoading = false

            if !viewModel.isModelLoaded {
                errorMessage = "Failed to load model from: \(customPath)"
            }
        }
    }
}

// MARK: - Preview

#Preview("Settings") {
    SettingsView(viewModel: AssistantViewModel.preview)
}

#Preview("Model Picker") {
    ModelPickerView(viewModel: AssistantViewModel())
}
