import Foundation
import ImageIO

public enum Foto {
    /// The real type comes from the first bytes, never from the name the phone sends.
    public static func tipo(_ d: Data) -> String? {
        let b = [UInt8](d.prefix(12))
        guard b.count == 12 else { return nil }
        if b.starts(with: [0xFF, 0xD8, 0xFF]) { return "jpg" }
        if b.starts(with: [0x89, 0x50, 0x4E, 0x47]) { return "png" }
        if b.starts(with: Array("GIF8".utf8)) { return "gif" }
        if b.starts(with: Array("RIFF".utf8)), Array(b[8..<12]) == Array("WEBP".utf8) { return "webp" }
        if Array(b[4..<8]) == Array("ftyp".utf8), ["heic", "heix", "mif1", "msf1", "hevc"].contains(String(decoding: b[8..<12], as: UTF8.self)) { return "heic" }
        return nil
    }

    /// Small copy for the animation, already turned the right way up, and its width/height ratio.
    public static func mini(_ d: Data, lado: Int = 900) -> (url: String, ar: Double)? {
        let o: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: lado]
        guard let f = CGImageSourceCreateWithData(d as CFData, nil), let i = CGImageSourceCreateThumbnailAtIndex(f, 0, o as CFDictionary), i.height > 0 else { return nil }
        let s = NSMutableData()
        guard let g = CGImageDestinationCreateWithData(s, "public.jpeg" as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(g, i, [kCGImageDestinationLossyCompressionQuality: 0.82] as CFDictionary)
        guard CGImageDestinationFinalize(g) else { return nil }
        return ("data:image/jpeg;base64," + (s as Data).base64EncodedString(), min(5, max(0.2, Double(i.width) / Double(i.height))))
    }

    /// Safe name: no folders, no hidden files, no control characters. Generic phone names get the date instead.
    public static func nombre(_ original: String, tipo: String, fecha: Date = Date()) -> String {
        let ultimo = original.components(separatedBy: CharacterSet(charactersIn: "/\\:")).last ?? ""
        var base = (ultimo as NSString).deletingPathExtension
        base = String(base.unicodeScalars.filter { !CharacterSet.controlCharacters.contains($0) })
        base = String(base.trimmingCharacters(in: CharacterSet(charactersIn: ". ")).prefix(80))
        if base.isEmpty || ["image", "photo", "foto", "imagen"].contains(base.lowercased()) {
            let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd HH.mm.ss"
            base = "Foto " + f.string(from: fecha)
        }
        return base + "." + tipo
    }

    /// Saves without ever replacing an existing file ("foto.jpg", "foto 2.jpg"...).
    public static func guardar(_ d: Data, nombre: String, en carpeta: URL) throws -> URL {
        let base = (nombre as NSString).deletingPathExtension, ext = (nombre as NSString).pathExtension
        for i in 1...999 {
            let u = carpeta.appendingPathComponent(i == 1 ? nombre : "\(base) \(i).\(ext)")
            do { try d.write(to: u, options: .withoutOverwriting); return u }
            catch let e as CocoaError where e.code == .fileWriteFileExists { continue }
        }
        throw CocoaError(.fileWriteFileExists)
    }
}

/// Messages from the phone. Anything unexpected is dropped before it reaches the stage.
public enum Mensaje {
    public static let maxMini = 1_500_000

    public static func limpiar(_ d: Data) -> [String: Any]? {
        guard let m = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any],
              let t = m["t"] as? String, let id = m["id"] as? String, idValido(id) else { return nil }
        func num(_ k: String, _ a: Double, _ b: Double) -> Double? {
            guard let v = (m[k] as? NSNumber)?.doubleValue, v.isFinite else { return nil }
            return min(b, max(a, v))
        }
        switch t {
        case "toma":
            guard let mini = m["mini"] as? String, mini.count < maxMini, mini.hasPrefix("data:image/jpeg;base64,"),
                  let ar = num("ar", 0.2, 5) else { return nil }
            return ["t": t, "id": id, "mini": mini, "ar": ar]
        case "mueve", "suelta":
            guard let lado = m["lado"] as? String, lado == "izq" || lado == "der", let y = num("y", 0, 1), let p = num("p", 0, 1) else { return nil }
            return ["t": t, "id": id, "lado": lado, "y": y, "p": p]
        case "vuelve", "fallo": return ["t": t, "id": id]
        default: return nil
        }
    }

    public static func idValido(_ s: String) -> Bool {
        (1...40).contains(s.count) && s.unicodeScalars.allSatisfy { ("a"..."z").contains($0) || ("0"..."9").contains($0) }
    }
}
