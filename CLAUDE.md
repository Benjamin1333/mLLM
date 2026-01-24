# CLAUDE.md - Projektdokumentation für mLLM Voice Assistant

## Projektidee

Ein **lokaler, offline-fähiger Sprachassistent für iOS**, der:
- Spracheingabe über Apple Speech-to-Text transkribiert
- Ein lokales LLM (TinyLLaMA/ähnliche) für Antwortgenerierung nutzt
- Antworten per Apple Text-to-Speech vorliest
- Erweiterbar ist durch ein Tool-System (z.B. Web-Recherche)

**Kernprinzip**: Datenschutz durch lokale Verarbeitung - keine Cloud-Abhängigkeit für die KI-Inferenz.

---

## Aktueller Status

### ✅ Implementiert (MVP)

- [x] SwiftUI UI mit Chat-Interface
- [x] Mikrofon-Button (Tap-to-talk)
- [x] Live-Transkript während Aufnahme
- [x] Statusanzeige (Listening/Thinking/Speaking/Idle)
- [x] Apple Speech-to-Text Integration (de-DE, en-US)
- [x] Apple Text-to-Speech Integration
- [x] LLMBackend Protocol für Backend-Austauschbarkeit
- [x] llama.cpp Backend (Simulation Mode)
- [x] MLX Backend Stub mit Dokumentation
- [x] Tool Protocol und Router
- [x] Wikipedia Search Tool
- [x] PromptBuilder mit Tool-Descriptions
- [x] Conversation History Management
- [x] Cancel/Stop Funktionalität
- [x] Settings View
- [x] Info.plist mit Permissions

### ⏳ Noch zu tun

- [ ] **llama.cpp Integration** - Echte Swift-Bindings einbinden
- [ ] **App Icon** - Eigenes Icon erstellen
- [ ] **Unit Tests** - Testabdeckung für Services
- [ ] **UI Tests** - Grundlegende UI-Tests
- [ ] **Lokalisierung** - Strings in Localizable.strings auslagern

---

## Offene Fragen

### Technisch

1. **llama.cpp Swift Package**:
   - Welche Version ist am stabilsten für iOS?
   - Gibt es Performance-Unterschiede zwischen SPM und manueller Integration?

2. **Metal Performance Shaders**:
   - Wie kann die Metal-Beschleunigung optimal genutzt werden?
   - Gibt es iOS-spezifische Optimierungen?

3. **Memory Management**:
   - Wie verhält sich das Modell bei App-Backgrounding?
   - Sollte das Modell automatisch entladen werden?

4. **Audio Session Konflikte**:
   - Wie verhält sich die App bei eingehenden Anrufen?
   - Bluetooth-Headset Handling?

### UX/Design

1. **Hold-to-talk vs Tap-to-talk**:
   - Aktuell: Tap-to-talk implementiert
   - Alternative: Hold-to-talk für kürzere Eingaben?
   - Lösung: Beides als Option anbieten?

2. **Conversation Memory**:
   - Wie lang soll der Kontext sein?
   - Automatische Zusammenfassung alter Nachrichten?

3. **Fehlerbehandlung UI**:
   - Wie werden Netzwerkfehler bei Tools angezeigt?
   - Wie wird "Modell nicht geladen" kommuniziert?

---

## Verbesserungsmöglichkeiten

### Kurzfristig (Low-Hanging Fruit)

1. **Auto-Language Detection**
   ```swift
   // In SpeechToTextService bereits vorbereitet:
   static func detectLanguage(from text: String) -> SupportedLanguage
   ```
   - Nutzer spricht → Sprache wird erkannt → TTS antwortet in gleicher Sprache

2. **Haptic Feedback**
   - Bei Start/Stop der Aufnahme
   - Bei Empfang der Antwort
   - Bereits in AppSettings vorbereitet

3. **Keyboard Shortcut (iPad)**
   - Leertaste für Start/Stop
   - Escape für Abbruch

### Mittelfristig

4. **TTS während Token-Stream**
   ```swift
   // Idee: Satzweise vorlesen während Generation läuft
   func streamingSpeak(onSentence: @escaping (String) -> Void)
   ```
   - Erkennung von Satzenden (., !, ?)
   - Vorlesen sobald Satz komplett
   - Bessere Latenz-Wahrnehmung

5. **Conversation Summarization**
   ```swift
   // In PromptBuilder bereits Stub:
   struct ConversationSummarizer {
       static func summarize(_ messages: [ChatMessage], maxLength: Int) -> String
   }
   ```
   - Ältere Nachrichten zusammenfassen
   - Kontext-Fenster optimal nutzen

6. **Weitere Tools**
   - Wetter-API (OpenWeatherMap)
   - Kalender-Integration (EventKit)
   - Erinnerungen (Reminders)
   - Timer/Wecker

7. **Voice Activity Detection (VAD)**
   - Automatisches Erkennen wenn Nutzer fertig ist
   - Kein manuelles Stop nötig
   - WebRTC VAD oder eigene Implementierung

### Langfristig

8. **On-Device Fine-Tuning**
   - Personalisierung des Modells
   - Lernen von Nutzer-Präferenzen
   - Core ML Training?

9. **Siri Shortcuts Integration**
   - App-Intents für Shortcuts
   - "Hey Siri, frag meinen Assistenten..."

10. **Widget Support**
    - Quick-Access Widget
    - Complication für Apple Watch

11. **watchOS App**
    - Companion App für Apple Watch
    - Einfache Sprachbefehle
    - Streaming zu iPhone für Inferenz

12. **macOS Version**
    - Mit echtem MLX Support
    - Größere Modelle möglich
    - Menu Bar App

---

## Architektur-Entscheidungen

### Warum llama.cpp statt MLX?

| Aspekt | MLX | llama.cpp |
|--------|-----|-----------|
| iOS Support | ❌ Nein | ✅ Ja |
| Metal Accel. | ✅ | ✅ |
| Community | Wachsend | Sehr aktiv |
| Modelle | MLX-Format | GGUF (Standard) |

**Entscheidung**: llama.cpp als primäres Backend, MLX-Stub für Zukunft.

### Warum Protocol-basierte Backends?

```swift
protocol LLMBackend {
    func loadModel(from path: String, config: LLMConfiguration) async throws
    func generate(prompt: String, ...) async throws -> String
    func cancelGeneration()
}
```

- Einfacher Austausch von Backends
- Testbarkeit (Mock-Backend)
- Zukunftssicherheit (MLX, Core ML, etc.)

### Warum Tool-Tags statt Function Calling?

```
<tool_call>{"name":"web_search","args":{"query":"..."}}</tool_call>
```

- Funktioniert mit jedem LLM (kein spezielles Training nötig)
- Einfach zu parsen
- Transparent für Debugging

---

## Bekannte Limitierungen

1. **Modellgröße**: Max ~3B Parameter realistisch auf iPhone
2. **Kontextlänge**: 2048 Tokens praktisches Maximum
3. **Latenz**: Erste Antwort kann 2-5 Sekunden dauern
4. **Akku**: Intensive Nutzung verbraucht viel Energie
5. **Speicher**: ~2GB für Modell + App

---

## Nützliche Ressourcen

- [llama.cpp GitHub](https://github.com/ggerganov/llama.cpp)
- [llama.cpp iOS Example](https://github.com/ggerganov/llama.cpp/tree/master/examples/llama.swiftui)
- [TinyLlama](https://github.com/jzhang38/TinyLlama)
- [GGUF Format Spec](https://github.com/ggerganov/ggml/blob/master/docs/gguf.md)
- [Apple Speech Framework](https://developer.apple.com/documentation/speech)
- [AVSpeechSynthesizer](https://developer.apple.com/documentation/avfaudio/avspeechsynthesizer)

---

## Kommandos für Entwicklung

```bash
# Projekt öffnen
open mLLM.xcodeproj

# Modell herunterladen (TinyLlama Q4)
curl -L -o model.gguf \
  https://huggingface.co/TheBloke/TinyLlama-1.1B-Chat-v1.0-GGUF/resolve/main/tinyllama-1.1b-chat-v1.0.Q4_K_M.gguf

# Auf Gerät deployen (Xcode CLI)
xcodebuild -project mLLM.xcodeproj -scheme mLLM -destination 'platform=iOS,name=iPhone' build

# SwiftLint ausführen (falls installiert)
swiftlint lint --path mLLM/
```

---

*Letzte Aktualisierung: Januar 2026*
