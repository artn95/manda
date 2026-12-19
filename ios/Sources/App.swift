import SwiftUI
import WebKit

@main
struct MandavoshkaApp: App {
    var body: some Scene {
        WindowGroup {
            GameView()
                .background(Color(red: 0.23, green: 0.15, blue: 0.09))
                .ignoresSafeArea(edges: .bottom)
        }
    }
}

// The whole game is the bundled index.html, shown in a web view.
struct GameView: UIViewRepresentable {
    final class Coordinator: NSObject, WKUIDelegate {
        // lets "shake to roll" use the motion sensor without an extra prompt
        @available(iOS 15.0, *)
        func webView(_ webView: WKWebView, requestDeviceOrientationAndMotionPermissionFor origin: WKSecurityOrigin,
                     initiatedByFrame frame: WKFrameInfo, decisionHandler: @escaping (WKPermissionDecision) -> Void) {
            decisionHandler(.grant)
        }
    }
    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        let web = WKWebView(frame: .zero, configuration: config)
        web.isOpaque = false
        web.backgroundColor = .clear
        web.scrollView.bounces = false
        web.scrollView.alwaysBounceVertical = false
        web.scrollView.alwaysBounceHorizontal = false
        web.scrollView.isScrollEnabled = false   // the page itself never scrolls or rubber-bands
        web.scrollView.contentInsetAdjustmentBehavior = .never
        web.backgroundColor = UIColor(red: 0.23, green: 0.15, blue: 0.09, alpha: 1)
        web.uiDelegate = context.coordinator
        if let url = Bundle.main.url(forResource: "index", withExtension: "html") {
            web.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
        }
        return web
    }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
