import SwiftUI
import WebKit
import UIKit

struct WebViewContainer: UIViewRepresentable {
    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> WKWebView {
        let contentController = WKUserContentController()
        let handlers = [
            "nativeStorage",
            "nativeExport",
            "nativePrint",
            "movekitSyncCatalog",
            "movekitCacheExercise",
            "movekitBatchDownload",
            "movekitCancelBatch",
            "movekitClearMedia",
            "movekitGetCacheStatus"
        ]
        handlers.forEach { contentController.add(context.coordinator, name: $0) }

        if let savedJSON = Coordinator.loadPersistedState(),
           let data = savedJSON.data(using: .utf8) {
            let b64 = data.base64EncodedString()
            let scriptSource = "window.__IOS_INITIAL_STATE_B64__ = '\(b64)'; window.__IS_NATIVE_IOS__ = true;"
            let userScript = WKUserScript(source: scriptSource, injectionTime: .atDocumentStart, forMainFrameOnly: true)
            contentController.addUserScript(userScript)
        } else {
            let userScript = WKUserScript(source: "window.__IS_NATIVE_IOS__ = true;", injectionTime: .atDocumentStart, forMainFrameOnly: true)
            contentController.addUserScript(userScript)
        }

        let config = WKWebViewConfiguration()
        config.userContentController = contentController
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.setURLSchemeHandler(context.coordinator.schemeHandler, forURLScheme: "movekit")

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.isOpaque = false
        webView.backgroundColor = UIColor(red: 11/255, green: 13/255, blue: 18/255, alpha: 1.0)
        webView.scrollView.backgroundColor = UIColor(red: 11/255, green: 13/255, blue: 18/255, alpha: 1.0)
        webView.scrollView.bounces = true
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        context.coordinator.webView = webView

        if let appURL = URL(string: "movekit://app/index.html") {
            webView.load(URLRequest(url: appURL))
        }

        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    class Coordinator: NSObject, WKScriptMessageHandler, WKNavigationDelegate, WKUIDelegate {
        weak var webView: WKWebView?
        let schemeHandler = MoveKitSchemeHandler()

        static var stateFileURL: URL {
            let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            return docs.appendingPathComponent("aesthetic_mode_on_state.json")
        }

        static func loadPersistedState() -> String? {
            if let data = try? Data(contentsOf: stateFileURL),
               let text = String(data: data, encoding: .utf8),
               !text.isEmpty {
                return text
            }
            return UserDefaults.standard.string(forKey: "aesthetic_mode_on_state")
        }

        static func savePersistedState(_ jsonString: String) {
            UserDefaults.standard.set(jsonString, forKey: "aesthetic_mode_on_state")
            try? jsonString.write(to: stateFileURL, atomically: true, encoding: .utf8)
        }

        private func callJS(_ script: String) {
            DispatchQueue.main.async {
                self.webView?.evaluateJavaScript(script, completionHandler: nil)
            }
        }

        private func jsonLiteral(_ obj: Any) -> String {
            guard let data = try? JSONSerialization.data(withJSONObject: obj),
                  let str = String(data: data, encoding: .utf8) else {
                return "{}"
            }
            return str
        }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            switch message.name {
            case "nativeStorage":
                if let jsonString = message.body as? String {
                    Coordinator.savePersistedState(jsonString)
                }

            case "nativeExport":
                guard let dict = message.body as? [String: Any],
                      let filename = dict["filename"] as? String,
                      let content = dict["content"] as? String else { return }
                presentShareSheet(filename: filename, content: content)

            case "nativePrint":
                let jobName = (message.body as? String) ?? "Aesthetic Mode ON Workout Guide"
                presentPrintDialog(jobName: jobName)

            case "movekitGetCacheStatus":
                DispatchQueue.global(qos: .userInitiated).async {
                    let status = MoveKitMediaStore.shared.cacheStatus()
                    self.callJS("window.__onMoveKitCacheStatus && window.__onMoveKitCacheStatus(\(self.jsonLiteral(status)));")
                }

            case "movekitSyncCatalog":
                Task {
                    do {
                        let count = try await MoveKitMediaStore.shared.syncCatalog()
                        self.callJS("window.__onMoveKitCatalogSynced && window.__onMoveKitCatalogSynced(true, \(count));")
                    } catch {
                        self.callJS("window.__onMoveKitCatalogSynced && window.__onMoveKitCatalogSynced(false, 0);")
                    }
                }

            case "movekitCacheExercise":
                guard let dict = message.body as? [String: Any],
                      let slug = dict["slug"] as? String else { return }
                let preview = dict["preview"] as? String
                let poster = dict["poster"] as? String
                let includeVideo = (dict["includeVideo"] as? Bool) ?? true
                Task {
                    let (gotV, gotP) = await MoveKitMediaStore.shared.cacheSingleExercise(
                        slug: slug,
                        previewURL: preview,
                        posterURL: poster,
                        includeVideo: includeVideo
                    )
                    let bytes = (MoveKitMediaStore.shared.cacheStatus()["totalBytes"] as? Int64) ?? 0
                    let payload: [String: Any] = [
                        "slug": MoveKitMediaStore.shared.sanitizeSlug(slug),
                        "hasVideo": gotV,
                        "hasPoster": gotP,
                        "totalBytes": bytes
                    ]
                    self.callJS("window.__onMoveKitMediaCached && window.__onMoveKitMediaCached(\(self.jsonLiteral(payload)));")
                }

            case "movekitBatchDownload":
                guard let dict = message.body as? [String: Any],
                      let items = dict["items"] as? [[String: String]] else { return }
                let includeVideos = (dict["includeVideos"] as? Bool) ?? true
                MoveKitMediaStore.shared.startBatchDownload(items: items, includeVideos: includeVideos) { completed, total, failed, totalBytes, done, cancelled in
                    let payload: [String: Any] = [
                        "completed": completed,
                        "total": total,
                        "failed": failed,
                        "totalBytes": totalBytes,
                        "done": done,
                        "cancelled": cancelled
                    ]
                    self.callJS("window.__onMoveKitBatchProgress && window.__onMoveKitBatchProgress(\(self.jsonLiteral(payload)));")
                    if done {
                        let status = MoveKitMediaStore.shared.cacheStatus()
                        self.callJS("window.__onMoveKitCacheStatus && window.__onMoveKitCacheStatus(\(self.jsonLiteral(status)));")
                    }
                }

            case "movekitCancelBatch":
                MoveKitMediaStore.shared.cancelBatch()

            case "movekitClearMedia":
                DispatchQueue.global(qos: .userInitiated).async {
                    MoveKitMediaStore.shared.clearMediaCache()
                    let status = MoveKitMediaStore.shared.cacheStatus()
                    self.callJS("window.__onMoveKitCacheStatus && window.__onMoveKitCacheStatus(\(self.jsonLiteral(status)));")
                }

            default:
                break
            }
        }

        // MARK: - WKUIDelegate
        func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
            DispatchQueue.main.async {
                guard let vc = self.topViewController() else { completionHandler(); return }
                let alert = UIAlertController(title: "Aesthetic Mode", message: message, preferredStyle: .alert)
                alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler() })
                vc.present(alert, animated: true)
            }
        }

        func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
            DispatchQueue.main.async {
                guard let vc = self.topViewController() else { completionHandler(false); return }
                let alert = UIAlertController(title: "Confirm", message: message, preferredStyle: .alert)
                alert.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in completionHandler(false) })
                alert.addAction(UIAlertAction(title: "Confirm", style: .destructive) { _ in completionHandler(true) })
                vc.present(alert, animated: true)
            }
        }

        func webView(_ webView: WKWebView, runJavaScriptTextInputPanelWithPrompt prompt: String, defaultText: String?, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (String?) -> Void) {
            DispatchQueue.main.async {
                guard let vc = self.topViewController() else { completionHandler(nil); return }
                let alert = UIAlertController(title: "Aesthetic Mode", message: prompt, preferredStyle: .alert)
                alert.addTextField { $0.text = defaultText }
                alert.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in completionHandler(nil) })
                alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler(alert.textFields?.first?.text) })
                vc.present(alert, animated: true)
            }
        }

        private func topViewController() -> UIViewController? {
            let scenes = UIApplication.shared.connectedScenes
            let windowScene = scenes.first(where: { $0.activationState == .foregroundActive }) as? UIWindowScene
            let root = windowScene?.windows.first(where: { $0.isKeyWindow })?.rootViewController
            var top = root
            while let presented = top?.presentedViewController {
                top = presented
            }
            return top
        }

        private func presentShareSheet(filename: String, content: String) {
            let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent(filename)
            do {
                try content.write(to: tempURL, atomically: true, encoding: .utf8)
            } catch {
                return
            }

            DispatchQueue.main.async {
                guard let vc = self.topViewController() else { return }
                let activityVC = UIActivityViewController(activityItems: [tempURL], applicationActivities: nil)
                if let popover = activityVC.popoverPresentationController {
                    popover.sourceView = vc.view
                    popover.sourceRect = CGRect(x: vc.view.bounds.midX, y: vc.view.bounds.midY, width: 1, height: 1)
                    popover.permittedArrowDirections = []
                }
                vc.present(activityVC, animated: true)
            }
        }

        private func presentPrintDialog(jobName: String) {
            DispatchQueue.main.async {
                guard let webView = self.webView else { return }
                let printController = UIPrintInteractionController.shared
                let printInfo = UIPrintInfo(dictionary: nil)
                printInfo.outputType = .general
                printInfo.jobName = jobName
                printController.printInfo = printInfo
                printController.printFormatter = webView.viewPrintFormatter()
                printController.present(animated: true) { _, _, _ in
                    webView.evaluateJavaScript("if(window.cleanupPrintMode) window.cleanupPrintMode();", completionHandler: nil)
                }
            }
        }
    }
}
