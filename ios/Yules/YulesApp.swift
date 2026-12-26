import SwiftUI
import WebKit

@main
struct YulesApp: App {
    @UIApplicationDelegateAdaptor(Postman.self) private var postman
    @Environment(\.scenePhase) private var phase
    @StateObject private var door = Door()

    init() {
        Vault.wipeAfterReinstall()
        Quick.answer = CheckIn.answer
        WatchLink.shared.start()
    }

    var body: some Scene {
        WindowGroup {
            Screen()
                .ignoresSafeArea()
                .accessibilityHidden(door.isShut)       // VoiceOver doesn't read what is behind the lock
                .background(Color("Sky"))
                .overlay { if door.isShut { DoorView(door: door) } }
        }
        .onChange(of: phase) { _, now in
            WatchLink.update()
            if now == .background {
                Courier.askForBackgroundTime()
                if Sync.isWaiting { Task { await Sync.send() } }
            }
            door.changed(to: now)
        }
        .backgroundTask(.appRefresh(Courier.taskName)) {
            if Sync.isWaiting { _ = await Sync.send() }
            Courier.askForBackgroundTime()
            await Courier.refresh(tellsHim: true)
        }
    }
}

/// The page with Pip and Bo fills the screen. It is part of the app and is never loaded from the internet.
struct Screen: UIViewRepresentable {
    func makeCoordinator() -> Bridge { Bridge() }

    func makeUIView(context: Context) -> WKWebView {
        let setup = WKWebViewConfiguration()
        setup.setURLSchemeHandler(PageFiles(), forURLScheme: PageFiles.scheme)
        setup.userContentController.addScriptMessageHandler(context.coordinator, contentWorld: .page, name: "yules")
        setup.websiteDataStore = .nonPersistent()      // everything worth keeping is in the keychain or the app's own files

        let web = WKWebView(frame: .zero, configuration: setup)
        web.navigationDelegate = context.coordinator
        web.isOpaque = false
        web.backgroundColor = .clear
        web.scrollView.backgroundColor = .clear
        web.scrollView.isScrollEnabled = false
        web.scrollView.bounces = false
        web.scrollView.contentInsetAdjustmentBehavior = .never
        web.allowsLinkPreview = false
        #if DEBUG
        web.isInspectable = true
        #endif
        context.coordinator.web = web
        context.coordinator.watch(web)
        web.load(URLRequest(url: PageFiles.start))
        return web
    }

    func updateUIView(_ web: WKWebView, context: Context) {}
}

/// Hands the files in the "web" folder to the page.
final class PageFiles: NSObject, WKURLSchemeHandler {
    static let scheme = "yules"
    static let start = URL(string: "yules://app/index.html")!
    static let plain = URL(string: "yules://app/index.html#plain")!

    private let types = ["html": "text/html", "css": "text/css", "js": "text/javascript", "woff2": "font/woff2", "webp": "image/webp"]

    func webView(_ webView: WKWebView, start task: WKURLSchemeTask) {
        guard let url = task.request.url,
              let file = Bundle.main.url(forResource: url.lastPathComponent, withExtension: nil, subdirectory: "web"),
              let data = try? Data(contentsOf: file),
              let answer = HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: [
                  "Content-Type": types[file.pathExtension] ?? "application/octet-stream",
                  "Content-Length": String(data.count),
                  "Access-Control-Allow-Origin": "*",
              ])
        else {
            task.didFailWithError(URLError(.fileDoesNotExist))
            return
        }
        task.didReceive(answer)
        task.didReceive(data)
        task.didFinish()
    }

    func webView(_ webView: WKWebView, stop task: WKURLSchemeTask) {}
}
