import SwiftUI
import WebKit
import SafariServices

/// WKWebView с мостом в нативные функции: диалоги JS, камера и микрофон, уведомления, значок, вибрация, Face ID.
struct WebView: UIViewRepresentable {
    let url: URL
    let store: ServerStore

    func makeCoordinator() -> Coordinator { Coordinator(url: url, store: store) }

    func makeUIView(context: Context) -> WKWebView {
        let cfg = WKWebViewConfiguration()
        cfg.allowsInlineMediaPlayback = true
        cfg.mediaTypesRequiringUserActionForPlayback = []
        cfg.allowsPictureInPictureMediaPlayback = true
        let ucc = cfg.userContentController
        ucc.add(context.coordinator, name: "sonora")
        let flags = "window.__SONORA_IOS=true;window.__SONORA_LOCK=\(AppLock.enabled ? "true" : "false");"
        ucc.addUserScript(WKUserScript(source: flags, injectionTime: .atDocumentStart, forMainFrameOnly: true))

        let wv = WKWebView(frame: .zero, configuration: cfg)
        wv.navigationDelegate = context.coordinator
        wv.uiDelegate = context.coordinator
        wv.scrollView.bounces = false
        wv.scrollView.contentInsetAdjustmentBehavior = .never
        wv.isOpaque = false
        let bg = UIColor(red: 0.06, green: 0.07, blue: 0.09, alpha: 1)
        wv.backgroundColor = bg
        wv.scrollView.backgroundColor = bg
        #if DEBUG
        if #available(iOS 16.4, *) { wv.isInspectable = true }
        #endif
        context.coordinator.webView = wv
        wv.load(URLRequest(url: url))
        return wv
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
        let url: URL
        let store: ServerStore
        weak var webView: WKWebView?

        init(url: URL, store: ServerStore) {
            self.url = url
            self.store = store
        }

        // MARK: мост JS -> iOS
        func userContentController(_ c: WKUserContentController, didReceive message: WKScriptMessage) {
            guard let d = message.body as? [String: Any], let type = d["type"] as? String else { return }
            switch type {
            case "notify":
                Notifier.shared.notify(title: d["title"] as? String ?? "Sonora", body: d["body"] as? String ?? "")
            case "askNotify":
                Notifier.shared.requestAuth()
            case "badge":
                Notifier.shared.setBadge(d["n"] as? Int ?? 0)
            case "haptic":
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
            case "changeServer":
                store.reset()
            case "appLock":
                AppLock.setEnabled(d["on"] as? Bool ?? false)
            case "openExternal":
                if let s = d["url"] as? String, let u = URL(string: s) { UIApplication.shared.open(u) }
            default:
                break
            }
        }

        // MARK: навигация
        func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let u = action.request.url else { decisionHandler(.cancel); return }
            if ["about", "blob", "data"].contains(u.scheme ?? "") || u.host == url.host {
                decisionHandler(.allow)
                return
            }
            if action.navigationType == .linkActivated || action.targetFrame == nil {
                UIApplication.shared.open(u)   // внешние ссылки открываются в Safari
                decisionHandler(.cancel)
                return
            }
            decisionHandler(.allow)
        }

        func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                     for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
            guard let u = action.request.url else { return nil }
            if u.host == url.host, let vc = topController() {
                vc.present(SFSafariViewController(url: u), animated: true)   // политика, условия, файлы
            } else {
                UIApplication.shared.open(u)
            }
            return nil
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) { showOffline(error) }
        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { showOffline(error) }

        private func showOffline(_ error: Error) {
            if (error as NSError).code == NSURLErrorCancelled { return }
            let html = """
            <meta name="viewport" content="width=device-width,initial-scale=1">
            <body style="font-family:-apple-system;background:#0f1218;color:#fff;display:grid;place-items:center;height:100vh;margin:0;text-align:center">
            <div><h2>Нет связи с сервером</h2><p style="color:#9aa4b2">\(url.host ?? "")</p>
            <p><button style="font-size:17px;padding:12px 22px;border-radius:12px;border:0;background:#4f8cff;color:#fff" onclick="location.href='\(url.absoluteString)'">Повторить</button></p>
            <p><button style="font-size:15px;padding:10px 18px;border-radius:12px;border:0;background:#222a38;color:#fff" onclick="webkit.messageHandlers.sonora.postMessage({type:'changeServer'})">Сменить сервер</button></p></div></body>
            """
            webView?.loadHTMLString(html, baseURL: nil)
        }

        // MARK: камера и микрофон (звонки, голосовые, кружки)
        @available(iOS 15.0, *)
        func webView(_ webView: WKWebView, requestMediaCapturePermissionFor origin: WKSecurityOrigin,
                     initiatedByFrame frame: WKFrameInfo, type: WKMediaCaptureType,
                     decisionHandler: @escaping (WKPermissionDecision) -> Void) {
            decisionHandler(origin.host == url.host ? .grant : .deny)
        }

        // MARK: окна alert / confirm / prompt (без них WKWebView молча их отклоняет)
        func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String,
                     initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
            let a = UIAlertController(title: nil, message: message, preferredStyle: .alert)
            a.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler() })
            present(a, fallback: completionHandler)
        }

        func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                     initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
            let a = UIAlertController(title: nil, message: message, preferredStyle: .alert)
            a.addAction(UIAlertAction(title: "Отмена", style: .cancel) { _ in completionHandler(false) })
            a.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler(true) })
            present(a, fallback: { completionHandler(false) })
        }

        func webView(_ webView: WKWebView, runJavaScriptTextInputPanelWithPrompt prompt: String, defaultText: String?,
                     initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (String?) -> Void) {
            let a = UIAlertController(title: nil, message: prompt, preferredStyle: .alert)
            a.addTextField { $0.text = defaultText }
            a.addAction(UIAlertAction(title: "Отмена", style: .cancel) { _ in completionHandler(nil) })
            a.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler(a.textFields?.first?.text) })
            present(a, fallback: { completionHandler(nil) })
        }

        private func present(_ vc: UIViewController, fallback: () -> Void) {
            if let top = topController() { top.present(vc, animated: true) } else { fallback() }
        }

        private func topController() -> UIViewController? {
            let scene = UIApplication.shared.connectedScenes
                .compactMap { $0 as? UIWindowScene }
                .first { $0.activationState == .foregroundActive }
            var vc = scene?.windows.first { $0.isKeyWindow }?.rootViewController
            while let p = vc?.presentedViewController { vc = p }
            return vc
        }
    }
}
