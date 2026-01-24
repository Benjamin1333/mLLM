# CLAUDE.md - Project Documentation for mLLM Voice Assistant

## Communication Preferences

- **Code, comments, documentation**: Always in English
- **Conversation with user**: German (Deutsch)

---

## Project Idea

A **local, offline-capable voice assistant for iOS** that:
- Transcribes voice input via Apple Speech-to-Text
- Uses a local LLM (TinyLLaMA or similar) for response generation
- Reads responses aloud via Apple Text-to-Speech
- Is extensible through a tool system (e.g., web search)

**Core principle**: Privacy through local processing - no cloud dependency for AI inference.

---

## Current Status

### ✅ Implemented (MVP)

- [x] SwiftUI UI with chat interface
- [x] Microphone button (tap-to-talk)
- [x] Live transcript during recording
- [x] Status display (Listening/Thinking/Speaking/Idle)
- [x] Apple Speech-to-Text integration (de-DE, en-US)
- [x] Apple Text-to-Speech integration
- [x] LLMBackend protocol for backend interchangeability
- [x] llama.cpp backend (simulation mode)
- [x] MLX backend stub with documentation
- [x] Tool protocol and router
- [x] Wikipedia search tool
- [x] PromptBuilder with tool descriptions
- [x] Conversation history management
- [x] Cancel/Stop functionality
- [x] Settings view
- [x] Info.plist with permissions

### ⏳ TODO

- [ ] **llama.cpp integration** - Add real Swift bindings
- [ ] **App icon** - Create custom icon
- [ ] **Unit tests** - Test coverage for services
- [ ] **UI tests** - Basic UI tests
- [ ] **Localization** - Extract strings to Localizable.strings

---

## Open Questions

### Technical

1. **llama.cpp Swift Package**:
   - Which version is most stable for iOS?
   - Are there performance differences between SPM and manual integration?

2. **Metal Performance Shaders**:
   - How can Metal acceleration be optimally utilized?
   - Are there iOS-specific optimizations?

3. **Memory Management**:
   - How does the model behave when app goes to background?
   - Should the model be automatically unloaded?

4. **Audio Session Conflicts**:
   - How does the app behave with incoming calls?
   - Bluetooth headset handling?

### UX/Design

1. **Hold-to-talk vs Tap-to-talk**:
   - Current: Tap-to-talk implemented
   - Alternative: Hold-to-talk for shorter inputs?
   - Solution: Offer both as options?

2. **Conversation Memory**:
   - How long should the context be?
   - Automatic summarization of older messages?

3. **Error Handling UI**:
   - How are network errors for tools displayed?
   - How is "model not loaded" communicated?

---

## Improvement Opportunities

### Short-term (Low-Hanging Fruit)

1. **Auto-Language Detection**
   ```swift
   // Already prepared in SpeechToTextService:
   static func detectLanguage(from text: String) -> SupportedLanguage
   ```
   - User speaks → Language is detected → TTS responds in same language

2. **Haptic Feedback**
   - On start/stop of recording
   - On receiving response
   - Already prepared in AppSettings

3. **Keyboard Shortcut (iPad)**
   - Spacebar for start/stop
   - Escape for cancel

### Medium-term

4. **TTS During Token Stream**
   ```swift
   // Idea: Read sentence-by-sentence while generation runs
   func streamingSpeak(onSentence: @escaping (String) -> Void)
   ```
   - Detection of sentence endings (., !, ?)
   - Read aloud as soon as sentence is complete
   - Better perceived latency

5. **Conversation Summarization**
   ```swift
   // Stub already in PromptBuilder:
   struct ConversationSummarizer {
       static func summarize(_ messages: [ChatMessage], maxLength: Int) -> String
   }
   ```
   - Summarize older messages
   - Optimally use context window

6. **Additional Tools**
   - Weather API (OpenWeatherMap)
   - Calendar integration (EventKit)
   - Reminders
   - Timer/Alarm

7. **Voice Activity Detection (VAD)**
   - Automatic detection when user is finished
   - No manual stop required
   - WebRTC VAD or custom implementation

### Long-term

8. **On-Device Fine-Tuning**
   - Model personalization
   - Learning user preferences
   - Core ML Training?

9. **Siri Shortcuts Integration**
   - App Intents for Shortcuts
   - "Hey Siri, ask my assistant..."

10. **Widget Support**
    - Quick-access widget
    - Complication for Apple Watch

11. **watchOS App**
    - Companion app for Apple Watch
    - Simple voice commands
    - Streaming to iPhone for inference

12. **macOS Version**
    - With real MLX support
    - Larger models possible
    - Menu bar app

---

## Architecture Decisions

### Why llama.cpp instead of MLX?

| Aspect | MLX | llama.cpp |
|--------|-----|-----------|
| iOS Support | ❌ No | ✅ Yes |
| Metal Accel. | ✅ | ✅ |
| Community | Growing | Very active |
| Models | MLX format | GGUF (standard) |

**Decision**: llama.cpp as primary backend, MLX stub for future.

### Why Protocol-based Backends?

```swift
protocol LLMBackend {
    func loadModel(from path: String, config: LLMConfiguration) async throws
    func generate(prompt: String, ...) async throws -> String
    func cancelGeneration()
}
```

- Easy swapping of backends
- Testability (mock backend)
- Future-proofing (MLX, Core ML, etc.)

### Why Tool Tags instead of Function Calling?

```
<tool_call>{"name":"web_search","args":{"query":"..."}}</tool_call>
```

- Works with any LLM (no special training required)
- Easy to parse
- Transparent for debugging

---

## Known Limitations

1. **Model size**: Max ~3B parameters realistic on iPhone
2. **Context length**: 2048 tokens practical maximum
3. **Latency**: First response can take 2-5 seconds
4. **Battery**: Intensive use consumes significant energy
5. **Storage**: ~2GB for model + app

---

## Useful Resources

- [llama.cpp GitHub](https://github.com/ggerganov/llama.cpp)
- [llama.cpp iOS Example](https://github.com/ggerganov/llama.cpp/tree/master/examples/llama.swiftui)
- [TinyLlama](https://github.com/jzhang38/TinyLlama)
- [GGUF Format Spec](https://github.com/ggerganov/ggml/blob/master/docs/gguf.md)
- [Apple Speech Framework](https://developer.apple.com/documentation/speech)
- [AVSpeechSynthesizer](https://developer.apple.com/documentation/avfaudio/avspeechsynthesizer)

---

## Development Commands

```bash
# Open project
open mLLM.xcodeproj

# Download model (TinyLlama Q4)
curl -L -o model.gguf \
  https://huggingface.co/TheBloke/TinyLlama-1.1B-Chat-v1.0-GGUF/resolve/main/tinyllama-1.1b-chat-v1.0.Q4_K_M.gguf

# Deploy to device (Xcode CLI)
xcodebuild -project mLLM.xcodeproj -scheme mLLM -destination 'platform=iOS,name=iPhone' build

# Run SwiftLint (if installed)
swiftlint lint --path mLLM/
```

---

*Last updated: January 2026*
