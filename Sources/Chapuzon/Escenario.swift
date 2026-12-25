import AppKit
import WebKit

/// Transparent window over the desktop where the water and Zima are drawn. Clicks go through it.
final class Escenario: NSObject, WKScriptMessageHandler, WKNavigationDelegate {
    private let ventana: NSPanel
    let vista: WKWebView
    private let web: URL
    private var lista = false
    private var pendientes: [[String: Any]] = []
    var alAterrizar: ((String) -> Void)?
    var alFallar: ((String) -> Void)?

    init(web: URL) {
        self.web = web
        let c = WKWebViewConfiguration()
        c.mediaTypesRequiringUserActionForPlayback = []
        c.websiteDataStore = .nonPersistent()
        vista = WKWebView(frame: .zero, configuration: c)
        vista.setValue(false, forKey: "drawsBackground")
        ventana = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        super.init()
        ventana.isOpaque = false; ventana.backgroundColor = .clear; ventana.hasShadow = false
        ventana.ignoresMouseEvents = true; ventana.hidesOnDeactivate = false; ventana.isReleasedWhenClosed = false
        ventana.level = .screenSaver
        ventana.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        ventana.contentView = vista
        c.userContentController.add(self, name: "app")
        vista.navigationDelegate = self
        vista.loadFileURL(web.appendingPathComponent("escena.html"), allowingReadAccessTo: web)
    }

    var sonido = true { didSet { correr("E.sonido=\(sonido)") } }

    func recibir(_ m: [String: Any], icono: CGPoint? = nil) {
        guard lista else { if pendientes.count < 50 { pendientes.append(m) }; return }
        if ["toma", "sola"].contains(m["t"] as? String) { mostrar() }
        var m = m
        if let p = icono { m["ix"] = p.x; m["iy"] = p.y }
        guard let d = try? JSONSerialization.data(withJSONObject: m), let j = String(data: d, encoding: .utf8) else { return }
        correr("E.recibe(\(j))")
    }

    private func mostrar() {
        guard let s = NSScreen.screens.first else { return }           // the screen with the menu bar
        if ventana.frame != s.frame { ventana.setFrame(s.frame, display: true) }
        ventana.orderFrontRegardless()
    }

    private func correr(_ js: String) { guard lista else { return }; vista.evaluateJavaScript(js + ";0") { _, e in if let e { NSLog("Chapuzon escena: %@", "\(e)") } } }

    func webView(_ w: WKWebView, didFinish n: WKNavigation!) {
        lista = true; correr("E.sonido=\(sonido)")
        let p = pendientes; pendientes = []; p.forEach { recibir($0) }
    }

    /// If the drawing process dies, reload it: the photos still arrive.
    func webViewWebContentProcessDidTerminate(_ w: WKWebView) {
        lista = false; ventana.orderOut(nil)
        w.loadFileURL(web.appendingPathComponent("escena.html"), allowingReadAccessTo: web)
    }

    func userContentController(_ u: WKUserContentController, didReceive msg: WKScriptMessage) {
        guard let m = msg.body as? [String: Any] else { return }
        let id = m["id"] as? String ?? ""
        switch m["t"] as? String {
        case "aterrizo": alAterrizar?(id)
        case "fallo": alFallar?(id)
        case "fin": ventana.orderOut(nil)
        default: break
        }
    }
}
