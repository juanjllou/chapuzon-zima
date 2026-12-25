import AppKit
import CoreImage
import ChapuzonCore

final class Delegado: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let ajustes = UserDefaults.standard
    private let web = Bundle.main.resourceURL!.appendingPathComponent("web")
    private var barra: NSStatusItem!
    private var servidor: Servidor!
    private var escenario: Escenario!
    private var ventana: NSWindow?
    private let qr = NSImageView(), estado = NSTextField(wrappingLabelWithString: "")
    private var puerto: UInt16?
    private var telefonos = 0
    private static let taller = DispatchQueue(label: "chapuzon.miniaturas", qos: .userInitiated)      // one at a time, away from the network
    private var fotos: [String: (nombre: String, datos: Data)] = [:]      // arrived, waiting for Zima to drop them
    /// Only for tests: another folder and a fixed key, so nothing lands on the real desktop.
    private let entorno = ProcessInfo.processInfo.environment
    private lazy var destino: URL = entorno["CHAPUZON_DESTINO"].map { URL(fileURLWithPath: $0) }
        ?? FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask)[0]

    private var clave: String {
        if let k = entorno["CHAPUZON_CLAVE"], k.count >= 32 { return k }
        if let k = ajustes.string(forKey: "clave"), k.count == 32 { return k }
        let k = claveNueva(); ajustes.set(k, forKey: "clave"); return k
    }

    func applicationDidFinishLaunching(_ n: Notification) {
        barra = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        barra.button?.image = NSImage(systemSymbolName: "drop.fill", accessibilityDescription: "Chapuzón")
        let m = NSMenu(); m.delegate = self; barra.menu = m

        escenario = Escenario(web: web)
        escenario.sonido = ajustes.object(forKey: "sonido") as? Bool ?? true
        escenario.alAterrizar = { [weak self] id in self?.guardar(id) }
        escenario.alFallar = { [weak self] id in self?.servidor.avisar(["t": "fallo", "id": id]) }

        servidor = Servidor(web: web, clave: clave)
        servidor.alCambiar = { [weak self] n in self?.telefonos = n; self?.pintarEstado() }
        servidor.alMensaje = { [weak self] m in
            guard let self else { return }
            self.escenario.recibir(m, icono: m["t"] as? String == "suelta" ? self.lugarDelIcono() : nil)
        }
        servidor.alFoto = { [weak self] id, nombre, datos in
            DispatchQueue.main.async {
                guard let self else { return }
                self.fotos[id] = (nombre, datos)
                self.escenario.recibir(["t": "archivo", "id": id])
                // Whatever happens with the animation, the photo is saved.
                DispatchQueue.main.asyncAfter(deadline: .now() + 9) { self.guardar(id) }
            }
        }
        servidor.alFotoSola = { [weak self] nombre, datos in
            DispatchQueue.main.async {
                guard let self else { return }
                let id = "s" + claveNueva()
                self.fotos[id] = (nombre, datos)                           // first of all: from here on it is never lost
                DispatchQueue.main.asyncAfter(deadline: .now() + 9) { self.guardar(id) }
                Self.taller.async {
                    let mini = Foto.mini(datos)
                    DispatchQueue.main.async {
                        guard self.fotos[id] != nil else { return }
                        guard let mini else { return self.guardar(id) }    // cannot be drawn, but it is still delivered
                        self.escenario.recibir(["t": "sola", "id": id, "mini": mini.url, "ar": mini.ar], icono: self.lugarDelIcono())
                    }
                }
            }
        }
        servidor.arrancar(desde: 47820) { [weak self] p in self?.puerto = p; self?.pintarEstado() }
        // Reading the desktop now makes macOS ask for permission here and not in the middle of a throw.
        DispatchQueue.global().async { [destino] in _ = try? FileManager.default.contentsOfDirectory(atPath: destino.path) }
        if entorno["CHAPUZON_DESTINO"] == nil { abrirQR() }
    }

    /// Photos still swimming when the app quits are saved, not lost.
    func applicationWillTerminate(_ n: Notification) {
        for f in fotos.values { do { _ = try Foto.guardar(f.datos, nombre: f.nombre, en: destino) } catch { NSLog("Chapuzon no pudo guardar al salir: %@", "\(error)") } }
        fotos = [:]
    }

    func applicationShouldHandleReopen(_ s: NSApplication, hasVisibleWindows: Bool) -> Bool { abrirQR(); return false }

    private func guardar(_ id: String) {
        guard let f = fotos.removeValue(forKey: id) else { return }
        DispatchQueue.global(qos: .userInitiated).async { [destino, servidor] in
            do {
                let u = try Foto.guardar(f.datos, nombre: f.nombre, en: destino)
                servidor!.avisar(["t": "llego", "id": id, "nombre": u.lastPathComponent])
            } catch {
                NSLog("Chapuzon no pudo guardar: %@", "\(error)")
                servidor!.avisar(["t": "fallo", "id": id])
                DispatchQueue.main.async { self.avisarPermiso() }
            }
        }
    }

    private func avisarPermiso() {
        abrirQR()
        estado.stringValue = "No pude guardar la foto en el escritorio. Dale permiso en Ajustes del Sistema → Privacidad y seguridad → Archivos y carpetas → Chapuzón."
    }

    /// Finder fills the desktop from the top right, downwards. An estimate of where the new icon will appear, in screen points from the top left.
    private func lugarDelIcono() -> CGPoint {
        guard let s = NSScreen.screens.first else { return .zero }
        let n = ((try? FileManager.default.contentsOfDirectory(atPath: destino.path)) ?? []).filter { !$0.hasPrefix(".") }.count
        let arriba = s.frame.maxY - s.visibleFrame.maxY, alto = s.visibleFrame.height
        let filas = max(1, Int(alto / 112)), columna = n / filas, fila = n % filas
        return CGPoint(x: max(s.frame.width * 0.55, s.frame.width - 58 - CGFloat(columna) * 112), y: arriba + 48 + CGFloat(fila) * 112)
    }

    // MARK: Menu and QR window

    func menuNeedsUpdate(_ m: NSMenu) {
        m.removeAllItems()
        m.addItem(NSMenuItem(title: resumen, action: nil, keyEquivalent: ""))
        m.addItem(.separator())
        func item(_ t: String, _ s: Selector, _ k: String = "") -> NSMenuItem { let i = NSMenuItem(title: t, action: s, keyEquivalent: k); i.target = self; m.addItem(i); return i }
        _ = item("Conectar un teléfono…", #selector(abrirQR))
        _ = item("Crear el atajo para el iPhone…", #selector(crearAtajo))
        item("Sonido", #selector(cambiarSonido)).state = escenario.sonido ? .on : .off
        _ = item("Desconectar todos y cambiar el código", #selector(renovar))
        m.addItem(.separator())
        _ = item("Salir de Chapuzón", #selector(salir), "q")
    }

    private var resumen: String { puerto == nil ? "Sin conexión" : telefonos == 0 ? "Esperando un teléfono" : telefonos == 1 ? "Teléfono conectado" : "\(telefonos) teléfonos conectados" }

    @objc private func cambiarSonido() { escenario.sonido.toggle(); ajustes.set(escenario.sonido, forKey: "sonido") }
    @objc private func renovar() { let k = claveNueva(); ajustes.set(k, forKey: "clave"); servidor.cambiarClave(k); abrirQR() }
    /// Signs a Shortcut with this Mac's address and opens it: Shortcuts asks to add it and iCloud takes it to the iPhone.
    @objc private func crearAtajo() {
        guard let puerto, let mac = Servidor.nombreLocal() ?? Servidor.direccion() else { return abrirQR() }
        let url = "http://\(mac):\(puerto)/foto?k=\(clave)"
        DispatchQueue.global(qos: .userInitiated).async {
            do { let f = try Atajo.crear(url: url); DispatchQueue.main.async { NSWorkspace.shared.open(f) }
                DispatchQueue.global().asyncAfter(deadline: .now() + 600) { try? FileManager.default.removeItem(at: f.deletingLastPathComponent()) } }
            catch {
                NSLog("Chapuzon atajo: %@", "\(error)")
                DispatchQueue.main.async { self.abrirQR(); self.estado.stringValue = "No pude crear el atajo. Abre la app Atajos una vez, revisa que tengas iCloud activo y vuelve a intentarlo." }
            }
        }
    }
    @objc private func salir() { NSApp.terminate(nil) }

    @objc private func abrirQR() {
        if ventana == nil {
            let titulo = NSTextField(labelWithString: "Escanea con la cámara del teléfono")
            titulo.font = .systemFont(ofSize: 19, weight: .bold)
            estado.alignment = .center; estado.textColor = .secondaryLabelColor; estado.preferredMaxLayoutWidth = 300
            qr.imageScaling = .scaleProportionallyUpOrDown
            let v = NSStackView(views: [titulo, qr, estado])
            v.orientation = .vertical; v.spacing = 16; v.edgeInsets = NSEdgeInsets(top: 24, left: 32, bottom: 28, right: 32)
            NSLayoutConstraint.activate([qr.widthAnchor.constraint(equalToConstant: 260), qr.heightAnchor.constraint(equalToConstant: 260), estado.widthAnchor.constraint(equalToConstant: 300)])
            let w = NSWindow(contentRect: .zero, styleMask: [.titled, .closable], backing: .buffered, defer: false)
            w.title = "Chapuzón"; w.contentView = v; w.isReleasedWhenClosed = false
            w.setContentSize(v.fittingSize); w.center(); ventana = w
        }
        pintarEstado()
        NSApp.activate(ignoringOtherApps: true)
        ventana?.makeKeyAndOrderFront(nil)
    }

    private func pintarEstado() {
        guard ventana != nil else { return }
        guard let puerto, let ip = Servidor.direccion() else { qr.image = nil; estado.stringValue = "Conecta este Mac al Wi-Fi y vuelve a abrir esta ventana."; return }
        qr.image = Self.codigo("http://\(ip):\(puerto)/?k=\(clave)")
        estado.stringValue = telefonos > 0 ? "\(resumen). Elige fotos y lánzalas hacia el Mac." : "El teléfono y el Mac deben estar en el mismo Wi-Fi."
    }

    private static func codigo(_ t: String) -> NSImage? {
        guard let f = CIFilter(name: "CIQRCodeGenerator") else { return nil }
        f.setValue(Data(t.utf8), forKey: "inputMessage"); f.setValue("M", forKey: "inputCorrectionLevel")
        guard let c = f.outputImage?.transformed(by: CGAffineTransform(scaleX: 12, y: 12)) else { return nil }
        let r = NSCIImageRep(ciImage: c), i = NSImage(size: r.size); i.addRepresentation(r); return i
    }
}

let app = NSApplication.shared
let delegado = Delegado()
app.delegate = delegado
app.setActivationPolicy(.accessory)
app.run()
