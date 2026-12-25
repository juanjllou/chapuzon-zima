import Foundation

/// Just enough HTTP for one web page and one photo upload.
public struct Peticion: Equatable {
    public let metodo: String
    public let ruta: String
    public let query: [String: String]
    public let cabeceras: [String: String]
    public var largo: Int { Int(cabeceras["content-length"] ?? "0") ?? -1 }

    public static let maxCabecera = 16 * 1024
    public static let maxCuerpo = 60 * 1024 * 1024
    static let fin = Data("\r\n\r\n".utf8)

    /// Returns the request and the index where its body starts, or nil while the header is incomplete or invalid.
    public static func leer(_ d: Data) -> (Peticion, Int)? {
        guard let r = d.range(of: fin), let texto = String(data: d[d.startIndex..<r.lowerBound], encoding: .utf8) else { return nil }
        var lineas = texto.components(separatedBy: "\r\n")
        let primera = lineas.removeFirst().split(separator: " ")
        guard primera.count == 3, primera[2].hasPrefix("HTTP/1."), let u = URLComponents(string: String(primera[1])) else { return nil }
        var q: [String: String] = [:], h: [String: String] = [:]
        for i in u.queryItems ?? [] { q[i.name] = i.value ?? "" }
        for l in lineas {
            guard let c = l.firstIndex(of: ":") else { return nil }
            h[l[..<c].lowercased()] = l[l.index(after: c)...].trimmingCharacters(in: .whitespaces)
        }
        return (Peticion(metodo: String(primera[0]), ruta: u.path, query: q, cabeceras: h), r.upperBound - d.startIndex)
    }
}

/// A body sent in pieces, without saying its size first. Some iPhone apps upload like this.
public enum Trozos {
    public enum Estado: Equatable { case falta, listo(Data), malo }

    public static func leer(_ d: Data, desde: Int) -> Estado {
        var cuerpo = Data(), i = desde
        while true {
            guard let r = d.range(of: Data("\r\n".utf8), in: i..<d.endIndex) else { return d.endIndex - i > 64 ? .malo : .falta }
            guard let t = String(data: d[i..<r.lowerBound], encoding: .ascii), let n = Int(t.prefix { $0 != ";" }, radix: 16), n >= 0, n <= Peticion.maxCuerpo - cuerpo.count else { return .malo }
            if n == 0 { return .listo(cuerpo) }
            guard d.endIndex >= r.upperBound + n + 2 else { return .falta }
            guard d[(r.upperBound + n)..<(r.upperBound + n + 2)] == Data("\r\n".utf8) else { return .malo }
            cuerpo.append(d[r.upperBound..<(r.upperBound + n)]); i = r.upperBound + n + 2
        }
    }
}

/// Same time for every wrong key, so it cannot be guessed letter by letter.
public func mismaClave(_ a: String, _ b: String) -> Bool {
    let x = Array(a.utf8), y = Array(b.utf8)
    guard !y.isEmpty, x.count == y.count else { return false }
    return zip(x, y).reduce(UInt8(0)) { $0 | ($1.0 ^ $1.1) } == 0
}

public func claveNueva() -> String {
    var g = SystemRandomNumberGenerator()
    return (0..<16).map { _ in String(format: "%02x", UInt8.random(in: 0...255, using: &g)) }.joined()
}
