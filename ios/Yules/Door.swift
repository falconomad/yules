import LocalAuthentication
import SwiftUI
import UIKit
import UserNotifications

/// The privacy lock. It asks for Face ID, Touch ID or the iPhone's own code. Yules never sees or keeps any of them.
@MainActor
final class Door: ObservableObject {
    @Published private(set) var isShut = Door.isWanted { didSet { if isShut { Self.clear() } } }
    /// The rule itself is in Link/Lock.swift and tested without an iPhone.
    private var lock = Lock()
    private var isAsking = false
    private var hasAsked = false     // Face ID itself makes the app active again: ask once, then wait for the button

    static var isWanted: Bool { Store.read("lock").map { String(decoding: $0, as: UTF8.self) == "true" } ?? false }
    /// The keyboard, a sheet with her data or a question would otherwise lie on top of the lock.
    private static func clear() {
        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
            for window in scene.windows {
                window.endEditing(true)
                if window.rootViewController?.presentedViewController != nil { window.rootViewController?.dismiss(animated: false) }
            }
        }
    }
    static var isPossible: Bool { LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: nil) }

    func changed(to phase: ScenePhase) {
        switch phase {
        case .background:
            lock.leave(at: .now)
            hasAsked = false
            isShut = Self.isWanted  // also hides the page in the app switcher
        case .active:
            isShut = !lock.enter(at: .now, isWanted: Self.isWanted)
            if isShut, !hasAsked { open() }
        default:
            break
        }
    }

    func open() {
        guard !isAsking else { return }
        isAsking = true
        hasAsked = true
        LAContext().evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Opens your diary") { done, _ in
            Task { @MainActor in
                self.isAsking = false
                // An answer that comes after she has left opens nothing.
                if done, UIApplication.shared.applicationState != .background { self.lock.open(); self.isShut = false }
            }
        }
    }
}

struct DoorView: View {
    @ObservedObject var door: Door
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(spacing: 20) {
            Image("pip-tired").resizable().scaledToFit().frame(width: 220)
            Text("Yules is locked").font(.title2.bold())
            Button("Unlock") { door.open() }
                .font(.headline)
                .padding(.horizontal, 32)
                .frame(minHeight: 52)
                .background(Color(red: 0.69, green: 0, blue: 0.29), in: Capsule())
                .foregroundStyle(.white)
        }
        .fontDesign(.rounded)
        .foregroundStyle(scheme == .dark ? .white : Color(red: 0.35, green: 0.14, blue: 0.31))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(LinearGradient(colors: scheme == .dark ? [Color(red: 0.27, green: 0.12, blue: 0.25), Color(red: 0.09, green: 0.05, blue: 0.08)] : [Color(red: 0.84, green: 0.7, blue: 0.82), .white], startPoint: .top, endPoint: .bottom))
        .ignoresSafeArea()
    }
}

/// Receives instant news on his iPhone. Without the Push Notifications capability in Xcode, iOS simply says no, and everything else goes on.
final class Postman: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = Bell.shared
        if Store.plan?.isHis == true { application.registerForRemoteNotifications() }
        return true
    }

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken token: Data) {
        Store.write("push", Data(token.map { String(format: "%02x", $0) }.joined().utf8))
        Task { await Server.register() }
    }

    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        print("No instant news:", error.localizedDescription)
    }

    /// The words are already on screen. This keeps the widget and the coming days up to date.
    func application(_ application: UIApplication, didReceiveRemoteNotification info: [AnyHashable: Any]) async -> UIBackgroundFetchResult {
        await Courier.refresh(tellsHim: false)
        return .newData
    }
}
