import Foundation
import Network
import SystemConfiguration
import ChapuzonCore

/// Serves the phone page and receives photos (HTTP), and the finger movement (WebSocket, next port).
final class Servidor {
    private let cola = DispatchQueue(label: "chapuzon.red")
    private var oyentes: [NWListener] = []
    private var telefonos: [ObjectIdentifier: NWConnection] = [:]
    private let web: URL
    private var clave: String
    private(set) var puerto: UInt16 = 0

    var alMensaje: (([String: Any]) -> Void)?                 // main queue
    var alFoto: ((String, String, Data) -> Void)?             // network queue: id, name, bytes
    var alFotoSola: ((String, Data) -> Void)?                 // network queue: name, bytes. From the share sheet, without a drag
    var alCambiar: ((Int) -> Void)?                           // main queue: phones connected

    init(web: URL, clave: String) { self.web = web; self.clave = clave }

    func arrancar(desde: UInt16, listo: @escaping (UInt16?) -> Void) { probar(desde, intentos: 10, listo) }

    private func probar(_ p: UInt16, intentos: Int, _ listo: @escaping (UInt16?) -> Void) {
        guard intentos > 0 else { DispatchQueue.main.async { listo(nil) }; return }
        let ws = NWParameters.tcp, o = NWProtocolWebSocket.Options()
        o.autoReplyPing = true; o.maximumMessageSize = Mensaje.maxMini + 10_000
        ws.defaultProtocolStack.applicationProtocols.insert(o, at: 0)
        guard let a = try? NWListener(using: .tcp, on: NWEndpoint.Port(rawValue: p)!),
              let b = try? NWListener(using: ws, on: NWEndpoint.Port(rawValue: p + 1)!) else {
            return probar(p + 2, intentos: intentos - 1, listo)
        }
        var listos = 0, cerrado = false
        let estado: (NWListener.State) -> Void = { [weak self] s in
            guard let self, !cerrado else { return }
            switch s {
            case .ready:
                listos += 1
                if listos == 2 { cerrado = true; self.oyentes = [a, b]; self.puerto = p; DispatchQueue.main.async { listo(p) } }
            case .failed:
                cerrado = true; a.cancel(); b.cancel()
                self.probar(p + 2, intentos: intentos - 1, listo)
            default: break
            }
        }
        a.stateUpdateHandler = estado; b.stateUpdateHandler = estado
        a.newConnectionHandler = { [weak self] in self?.atenderWeb($0) }
        b.newConnectionHandler = { [weak self] in self?.atenderDedo($0) }
        a.start(queue: cola); b.start(queue: cola)
    }

    func cambiarClave(_ nueva: String) {
        cola.async {
            self.clave = nueva
            self.telefonos.values.forEach { $0.cancel() }
            self.telefonos = [:]; self.avisarCambio()
        }
    }

    func avisar(_ m: [String: Any]) {
        guard let d = try? JSONSerialization.data(withJSONObject: m) else { return }
        cola.async { for c in self.telefonos.values { self.mandar(d, a: c) } }
    }

    // MARK: Page and photos

    private func atenderWeb(_ c: NWConnection) {
        c.start(queue: cola)
        cola.asyncAfter(deadline: .now() + 60) { c.cancel() }          // slow or abandoned connections never pile up
        recibir(c, Data(), nil)
    }

    private func recibir(_ c: NWConnection, _ previo: Data, _ cab: (Peticion, Int)?) {
        c.receive(minimumIncompleteLength: 1, maximumLength: 256 * 1024) { [weak self] d, _, fin, err in
            guard let self else { return }
            var datos = previo; if let d { datos.append(d) }
            var cab = cab
            if cab == nil {
                cab = Peticion.leer(datos)
                if let (p, _) = cab {
                    // The key is checked before accepting a single byte of the photo.
                    guard mismaClave(p.query["k"] ?? "", self.clave) else { return self.responder(c, 403, "text/plain", Data("Escanea el codigo de tu Mac otra vez.".utf8)) }
                    guard p.largo >= 0, p.largo <= Peticion.maxCuerpo else { return self.responder(c, 413, "text/plain", Data()) }
                    if p.cabeceras["expect"]?.lowercased() == "100-continue" { c.send(content: Data("HTTP/1.1 100 Continue\r\n\r\n".utf8), completion: .idempotent) }
                } else if datos.count > Peticion.maxCabecera { return self.responder(c, 400, "text/plain", Data()) }
            }
            if let (p, inicio) = cab, p.cabeceras["transfer-encoding"]?.lowercased() == "chunked" {
                guard datos.count <= Peticion.maxCuerpo + 1_000_000 else { return self.responder(c, 413, "text/plain", Data()) }
                // Reading every piece again on each arrival would be slow with big photos: wait for the closing mark.
                if datos.suffix(5) == Data("0\r\n\r\n".utf8) {
                    switch Trozos.leer(datos, desde: datos.startIndex + inicio) {
                    case .listo(let cuerpo): return self.contestar(c, p, cuerpo)
                    case .malo: return self.responder(c, 400, "text/plain", Data())
                    case .falta: break
                    }
                }
            } else if let (p, inicio) = cab, datos.count >= inicio + p.largo {
                return self.contestar(c, p, datos.subdata(in: (datos.startIndex + inicio)..<(datos.startIndex + inicio + p.largo)))
            }
            if fin || err != nil { c.cancel(); return }
            self.recibir(c, datos, cab)
        }
    }

    private static let archivos = ["/agua.js": "text/javascript; charset=utf-8", "/icono.png": "image/png", "/zima-tel.webp": "image/webp"]

    private func contestar(_ c: NWConnection, _ p: Peticion, _ cuerpo: Data) {
        switch (p.metodo, p.ruta) {
        case ("GET", "/"):
            guard let h = try? String(contentsOf: web.appendingPathComponent("telefono.html"), encoding: .utf8) else { return responder(c, 500, "text/plain", Data()) }
            responder(c, 200, "text/html; charset=utf-8", Data(h.replacingOccurrences(of: "{{WS}}", with: String(puerto + 1)).replacingOccurrences(of: "{{K}}", with: clave).utf8))
        case ("GET", let r) where Self.archivos[r] != nil:
            guard let d = try? Data(contentsOf: web.appendingPathComponent(String(r.dropFirst()))) else { return responder(c, 404, "text/plain", Data()) }
            responder(c, 200, Self.archivos[r]!, d)
        case ("POST", "/foto"):
            guard let tipo = Foto.tipo(cuerpo) else { return responder(c, 415, "text/plain; charset=utf-8", Data("Eso no es una foto.".utf8)) }
            let nombre = Foto.nombre(p.query["n"] ?? "", tipo: tipo)
            if let id = p.query["id"] {
                guard Mensaje.idValido(id) else { return responder(c, 415, "text/plain", Data()) }
                alFoto?(id, nombre, cuerpo)
            } else {
                alFotoSola?(nombre, cuerpo)
                return responder(c, 200, "text/plain; charset=utf-8", Data("Zima la lleva a tu Mac.".utf8))
            }
            responder(c, 200, "application/json", Data("{\"ok\":true}".utf8))
        default: responder(c, 404, "text/plain", Data())
        }
    }

    private func responder(_ c: NWConnection, _ codigo: Int, _ tipo: String, _ cuerpo: Data) {
        let h = "HTTP/1.1 \(codigo) \(codigo == 200 ? "OK" : "Error")\r\nContent-Type: \(tipo)\r\nContent-Length: \(cuerpo.count)\r\n"
            + "Cache-Control: no-store\r\nReferrer-Policy: no-referrer\r\nX-Content-Type-Options: nosniff\r\nX-Frame-Options: DENY\r\nConnection: close\r\n\r\n"
        c.send(content: Data(h.utf8) + cuerpo, isComplete: true, completion: .contentProcessed { [cola] _ in
            cola.asyncAfter(deadline: .now() + 1) { c.cancel() }       // let the last bytes leave before closing
        })
    }

    // MARK: Finger

    private func atenderDedo(_ c: NWConnection) {
        c.stateUpdateHandler = { [weak self, weak c] s in
            guard let self, let c else { return }
            switch s {
            case .failed: c.cancel()
            case .cancelled:
                c.stateUpdateHandler = nil
                if self.telefonos.removeValue(forKey: ObjectIdentifier(c)) != nil { self.avisarCambio() }
            default: break
            }
        }
        c.start(queue: cola)
        cola.asyncAfter(deadline: .now() + 5) { [weak self, weak c] in
            if let self, let c, self.telefonos[ObjectIdentifier(c)] == nil { c.cancel() }     // never said the key
        }
        escuchar(c)
    }

    private func escuchar(_ c: NWConnection) {
        c.receiveMessage { [weak self] d, ctx, _, err in
            guard let self else { return }
            let meta = ctx?.protocolMetadata(definition: NWProtocolWebSocket.definition) as? NWProtocolWebSocket.Metadata
            guard err == nil, let d, meta?.opcode != .close else { c.cancel(); return }
            if self.telefonos[ObjectIdentifier(c)] == nil {
                let m = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any]
                guard m?["t"] as? String == "hola", mismaClave(m?["k"] as? String ?? "", self.clave) else { c.cancel(); return }
                self.telefonos[ObjectIdentifier(c)] = c
                self.mandar(Data("{\"t\":\"listo\"}".utf8), a: c); self.avisarCambio()
            } else if let m = Mensaje.limpiar(d) {
                DispatchQueue.main.async { self.alMensaje?(m) }
            }
            self.escuchar(c)
        }
    }

    private func mandar(_ d: Data, a c: NWConnection) {
        let ctx = NWConnection.ContentContext(identifier: "m", metadata: [NWProtocolWebSocket.Metadata(opcode: .text)])
        c.send(content: d, contentContext: ctx, isComplete: true, completion: .idempotent)
    }

    private func avisarCambio() { let n = telefonos.count; DispatchQueue.main.async { self.alCambiar?(n) } }

    /// This Mac's name on the home network: unlike the address, it survives a router restart.
    static func nombreLocal() -> String? {
        (SCDynamicStoreCopyLocalHostName(nil) as String?).map { $0 + ".local" }
    }

    /// This Mac's address on the home network (Wi-Fi first).
    static func direccion() -> String? {
        var lista: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&lista) == 0 else { return nil }
        defer { freeifaddrs(lista) }
        var hallada: [String: String] = [:]
        var i = lista
        while let p = i {
            defer { i = p.pointee.ifa_next }
            let n = String(cString: p.pointee.ifa_name), f = Int32(p.pointee.ifa_flags)
            guard n.hasPrefix("en"), f & IFF_UP != 0, let a = p.pointee.ifa_addr, a.pointee.sa_family == UInt8(AF_INET) else { continue }
            var h = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            if getnameinfo(a, socklen_t(a.pointee.sa_len), &h, socklen_t(h.count), nil, 0, NI_NUMERICHOST) == 0 { hallada[n] = String(cString: h) }
        }
        return hallada["en0"] ?? hallada.sorted { $0.key < $1.key }.first?.value
    }
}
