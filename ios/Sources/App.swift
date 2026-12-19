import SwiftUI
import WebKit
import AVFoundation

@main
struct MandavoshkaApp: App {
    init() {
        // game sounds: play alongside other audio, and come back after a call or another app took the audio
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
        try? session.setActive(true)
        NotificationCenter.default.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { _ in
            try? AVAudioSession.sharedInstance().setActive(true)
        }
        NotificationCenter.default.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { _ in
            try? AVAudioSession.sharedInstance().setActive(true)
        }
    }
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
        web.scrollView.minimumZoomScale = 1   // no pinch zoom
        web.scrollView.maximumZoomScale = 1
        web.scrollView.pinchGestureRecognizer?.isEnabled = false
        web.backgroundColor = UIColor(red: 0.23, green: 0.15, blue: 0.09, alpha: 1)
        web.uiDelegate = context.coordinator
        if let url = Bundle.main.url(forResource: "index", withExtension: "html") {
            web.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
        }
        return web
    }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
