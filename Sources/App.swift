// 30-nov: Ventas 24h para iPhone. Abre ventas24h.com/panel dentro de la app (la misma fuente que la web).
// Lo que no es de ventas24h.com (WhatsApp, teléfono, correo, otras páginas) se abre afuera, en su app.
import SwiftUI
import WebKit

@main
struct Ventas24hApp: App {
    var body: some Scene {
        WindowGroup {
            Pantalla()
                .background(Color("Fondo"))
                .ignoresSafeArea(.container, edges: .bottom)
        }
    }
}

struct Pantalla: UIViewRepresentable {
    static let inicio = URL(string: "https://ventas24h.com/panel?app=ios")!

    func makeCoordinator() -> Coordinador { Coordinador() }

    func makeUIView(context: Context) -> WKWebView {
        let conf = WKWebViewConfiguration()
        conf.allowsInlineMediaPlayback = true
        conf.mediaTypesRequiringUserActionForPlayback = []
        conf.websiteDataStore = .default()
        conf.applicationNameForUserAgent = "Ventas24hApp/1.0 iOS"
        let web = WKWebView(frame: .zero, configuration: conf)
        web.navigationDelegate = context.coordinator
        web.uiDelegate = context.coordinator
        web.allowsBackForwardNavigationGestures = true
        web.isOpaque = false
        web.backgroundColor = UIColor(named: "Fondo")
        web.scrollView.backgroundColor = UIColor(named: "Fondo")
        let jalar = UIRefreshControl()
        jalar.addTarget(context.coordinator, action: #selector(Coordinador.recargar(_:)), for: .valueChanged)
        web.scrollView.refreshControl = jalar
        context.coordinator.web = web
        web.load(URLRequest(url: Pantalla.inicio))
        return web
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    final class Coordinador: NSObject, WKNavigationDelegate, WKUIDelegate {
        weak var web: WKWebView?

        @objc func recargar(_ c: UIRefreshControl) {
            web?.reload()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { c.endRefreshing() }
        }

        static func esNuestra(_ url: URL) -> Bool {
            guard let h = url.host?.lowercased() else { return false }
            return h == "ventas24h.com" || h.hasSuffix(".ventas24h.com")
        }

        func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let url = action.request.url else { return decisionHandler(.allow) }
            let s = url.scheme?.lowercased() ?? ""
            if s == "about" || s == "blob" || s == "data" { return decisionHandler(.allow) }
            if (s == "http" || s == "https") && (Coordinador.esNuestra(url) || action.targetFrame?.isMainFrame == false) {
                return decisionHandler(.allow)
            }
            UIApplication.shared.open(url)
            decisionHandler(.cancel)
        }

        // Ligas con target=_blank / window.open: las de ventas24h.com se quedan aquí; las demás salen.
        func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                     for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
            if let url = action.request.url {
                if Coordinador.esNuestra(url) { webView.load(action.request) } else { UIApplication.shared.open(url) }
            }
            return nil
        }

        func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String,
                     initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
            let a = UIAlertController(title: nil, message: message, preferredStyle: .alert)
            a.addAction(UIAlertAction(title: "Listo", style: .default) { _ in completionHandler() })
            Coordinador.presentar(a, o: completionHandler)
        }

        func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                     initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
            let a = UIAlertController(title: nil, message: message, preferredStyle: .alert)
            a.addAction(UIAlertAction(title: "Cancelar", style: .cancel) { _ in completionHandler(false) })
            a.addAction(UIAlertAction(title: "Sí", style: .default) { _ in completionHandler(true) })
            Coordinador.presentar(a) { completionHandler(false) }
        }

        static func presentar(_ a: UIAlertController, o siNo: @escaping () -> Void) {
            let raiz = UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first?.rootViewController
            if let r = raiz { r.present(a, animated: true) } else { siNo() }
        }

        // 1-dic (Abelardo: «me pide permiso de abrir la cámara… esperaría que fuera en la misma aplicación»): la página de ventas24h.com
        // ya tiene permiso; iOS pregunta UNA sola vez por la app (NSCameraUsageDescription) y la página no vuelve a preguntar.
        @available(iOS 15.0, *)
        func webView(_ webView: WKWebView, requestMediaCapturePermissionFor origin: WKSecurityOrigin, initiatedByFrame frame: WKFrameInfo,
                     type: WKMediaCaptureType, decisionHandler: @escaping (WKPermissionDecision) -> Void) {
            let h = origin.host.lowercased()
            decisionHandler(h == "ventas24h.com" || h.hasSuffix(".ventas24h.com") ? .grant : .prompt)
        }

        // Sin internet: una pantalla clara con botón para reintentar (no la página de error en blanco).
        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            let html = """
            <html><head><meta name=viewport content='width=device-width,initial-scale=1'></head>
            <body style="font-family:-apple-system;background:#F6F1E8;color:#1d1d1f;display:flex;flex-direction:column;align-items:center;justify-content:center;height:90vh;text-align:center;padding:24px">
            <h2 style="font-size:24px;margin:0 0 8px">No hay conexión</h2>
            <p style="font-size:18px;margin:0 0 24px">Revisa tu internet y vuelve a intentar.</p>
            <a href="\(Pantalla.inicio.absoluteString)" style="background:#1d1d1f;color:#fff;font-size:18px;padding:14px 28px;border-radius:14px;text-decoration:none">Volver a intentar</a>
            </body></html>
            """
            webView.loadHTMLString(html, baseURL: nil)
        }
    }
}
