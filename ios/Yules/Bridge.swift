import UIKit
import UserNotifications
import WebKit
import WidgetKit

/// Everything the page may ask of the iPhone. `api.js` is the other end.
@MainActor
final class Bridge: NSObject, WKScriptMessageHandlerWithReply, WKNavigationDelegate {
    weak var web: WKWebView?

    /// True once the page has caught up after opening. What he already sees on opening needs no message.
    private var isWarm = false
    private var crashes = 0
    private var watcher: NSObjectProtocol?

    override init() {
        super.init()
        watcher = NotificationCenter.default.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.isWarm = false }
        }
    }

    private let tick = UISelectionFeedbackGenerator()
    private let soft = UIImpactFeedbackGenerator(style: .soft)
    private let rigid = UIImpactFeedbackGenerator(style: .rigid)
    private let success = UINotificationFeedbackGenerator()

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage, replyHandler: @escaping (Any?, String?) -> Void) {
        guard let body = message.body as? [String: Any], let what = body["what"] as? String else { return replyHandler(nil, "Unreadable") }
        let value = body["value"]
        switch what {
        case "load":
            replyHandler(Self.load(value as? String ?? "") ?? NSNull(), nil)
            return
        case "save":
            if let pair = value as? [String: Any], let key = pair["key"] as? String { 
                _ = Self.save(key, pair["data"])
                if key == "done" { WatchLink.update() }
            }
        case "queue":
            Task { replyHandler(await Sync.outbox.queue(value as? [String: Any] ?? [:]) ?? NSNull(), nil) }
            return
        case "sync":
            Task { replyHandler(await Sync.send(), nil) }
            return
        case "token":
            Task { replyHandler(await Sync.outbox.token(value as? String), nil) }
            return
        case "plan":
            var plan = Self.data(value).flatMap { try? JSONDecoder().decode(Plan.self, from: $0) }
            // The page asks every few seconds. Only real changes are passed on.
            let before = Store.plan
            plan?.held = before?.held
            let old = isWarm ? before : nil
            isWarm = plan != nil
            Store.plan = plan
            let fresh = plan
            wearIcon(plan?.isHis == true ? "AppIconBo" : nil)
            Task {
                if fresh?.isHis == true {
                    UIApplication.shared.registerForRemoteNotifications()
                    await Server.register()
                }
                guard fresh != before else { return }
                await Courier.schedule(fresh)
                if let old, let fresh { await News.tellHim(fresh, after: old) }
                WidgetCenter.shared.reloadAllTimelines()
            }
        case "askNotifications":
            Task {
                _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
                await Courier.schedule(Store.plan)
            }
        case "haptic":
            switch value as? String {
            case "tick": tick.selectionChanged()
            case "rigid": rigid.impactOccurred()
            case "success": success.notificationOccurred(.success)
            default: soft.impactOccurred()
            }
        case "lock":
            Quick.prepare(isLocked: value as? Bool == true)
        case "canLock":
            replyHandler(Door.isPossible, nil)
            return
        case "export":
            if let file = value as? [String: Any], let name = file["name"] as? String, let text = file["text"] as? String {
                let url = FileManager.default.temporaryDirectory.appendingPathComponent((name as NSString).lastPathComponent)
                if (try? Data(text.utf8).write(to: url, options: .completeFileProtection)) != nil { share(url) }
            }
        case "share":
            if let text = value as? String { share(text) }
        case "looks":
            replyHandler(["letters": letters], nil)
            return
        default:
            break       // "insets": the page asks Safari's own engine for those.
        }
        replyHandler(NSNull(), nil)
    }

    /// How large the person wants letters to be. 1 is the usual size.
    private var letters: Double { UIFontMetrics(forTextStyle: .body).scaledValue(for: 100) / 100 }
    private var zoom: NSKeyValueObservation?
    private var place: NSKeyValueObservation?
    private var size: NSObjectProtocol?

    /// Two fingers enlarge the page, and then it can be moved. The rest of the time it stays where it is.
    func watch(_ web: WKWebView) {
        zoom = web.scrollView.observe(\.zoomScale) { view, _ in
            MainActor.assumeIsolated { view.isScrollEnabled = view.zoomScale > 1.01 }
        }
        // For the keyboard the page makes itself shorter. iOS would push it up as well, and the button below the field would be gone.
        place = web.scrollView.observe(\.contentOffset) { view, _ in
            MainActor.assumeIsolated { if view.zoomScale <= 1.01, !view.isZooming, view.contentOffset != .zero { view.contentOffset = .zero } }
        }
        size = NotificationCenter.default.addObserver(forName: UIContentSizeCategory.didChangeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.web?.evaluateJavaScript("window.looks&&looks({letters:\(self.letters)})")
            }
        }
    }

    /// Pip for her, Bo for him. iOS tells the person once that the icon has changed.
    private func wearIcon(_ name: String?) {
        let app = UIApplication.shared
        guard app.supportsAlternateIcons, app.applicationState == .active, app.alternateIconName != name else { return }
        app.setAlternateIconName(name) { _ in }
    }

    // MARK: What the page keeps

    nonisolated static func load(_ key: String) -> Any? {
        guard let data = Vault.keys.contains(key) ? Vault.read(key) : Store.read(key) else { return nil }
        return try? JSONSerialization.jsonObject(with: data, options: .fragmentsAllowed)
    }

    /// False if it isn't there afterwards, for example because the iPhone is full.
    nonisolated static func save(_ key: String, _ value: Any?) -> Bool {
        let data = data(value)
        if Vault.keys.contains(key) { Vault.write(key, data) } else { Store.write(key, data) }
        return (Vault.keys.contains(key) ? Vault.read(key) : Store.read(key)) == data
    }

    private nonisolated static func data(_ value: Any?) -> Data? {
        guard let value, !(value is NSNull) else { return nil }
        return try? JSONSerialization.data(withJSONObject: value, options: .fragmentsAllowed)
    }

    // MARK: Sharing the secret code or her data

    private func share(_ item: Any) {
        guard let web, var top = web.window?.rootViewController else { return }
        while let next = top.presentedViewController { top = next }
        let sheet = UIActivityViewController(activityItems: [item], applicationActivities: nil)
        sheet.popoverPresentationController?.sourceView = web
        sheet.popoverPresentationController?.sourceRect = CGRect(x: web.bounds.midX, y: web.bounds.maxY - 120, width: 1, height: 1)
        // Her whole diary is in that file. Once it has been handed on, no copy stays behind.
        if let file = item as? URL { sheet.completionWithItemsHandler = { _, _, _, _ in try? FileManager.default.removeItem(at: file) } }
        top.present(sheet, animated: true)
    }

    // MARK: The page itself

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction, decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void) {
        decisionHandler(action.request.url?.scheme == PageFiles.scheme ? .allow : .cancel)
    }

    /// iOS may clear the page from memory while the app is in the background.
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        // If drawing in 3D has taken the page down twice while she was looking, it goes on without 3D.
        if UIApplication.shared.applicationState == .active { crashes += 1 }
        webView.load(URLRequest(url: crashes < 2 ? PageFiles.start : PageFiles.plain))
    }
}
