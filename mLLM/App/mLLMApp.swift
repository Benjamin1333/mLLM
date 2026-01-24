import SwiftUI

/// Main entry point for the mLLM Voice Assistant app
@main
struct mLLMApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

/// App Delegate for handling app lifecycle events
class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        // Configure audio session for the app
        configureAudioSession()
        return true
    }

    func applicationWillTerminate(_ application: UIApplication) {
        // Clean up resources
        deactivateAudioSession()
    }

    func applicationDidEnterBackground(_ application: UIApplication) {
        // Optional: Unload model when entering background to free memory
        // This is commented out as it would require model reload on resume
        // NotificationCenter.default.post(name: .appDidEnterBackground, object: nil)
    }

    // MARK: - Audio Session Configuration

    private func configureAudioSession() {
        do {
            let audioSession = AVAudioSession.sharedInstance()

            // Configure for both recording and playback
            try audioSession.setCategory(
                .playAndRecord,
                mode: .default,
                options: [.defaultToSpeaker, .allowBluetooth, .duckOthers]
            )

            // Activate the session
            try audioSession.setActive(true)

            print("[AppDelegate] Audio session configured successfully")
        } catch {
            print("[AppDelegate] Failed to configure audio session: \(error)")
        }
    }

    private func deactivateAudioSession() {
        do {
            try AVAudioSession.sharedInstance().setActive(false)
        } catch {
            print("[AppDelegate] Failed to deactivate audio session: \(error)")
        }
    }
}

// MARK: - Notification Names

extension Notification.Name {
    static let appDidEnterBackground = Notification.Name("appDidEnterBackground")
    static let appWillEnterForeground = Notification.Name("appWillEnterForeground")
}

import AVFoundation
