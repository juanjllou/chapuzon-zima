import Foundation
import ImageIO
import ChapuzonCore

var malas = 0, total = 0
func ok(_ c: Bool, _ que: String) { total += 1; if !c { malas += 1; print("FALLA: \(que)") } }

let cruda = Data("POST /foto?k=abc&n=mi%20foto.jpg HTTP/1.1\r\nHost: x\r\nContent-Length: 3\r\n\r\nxyz".utf8)
if let (p, i) = Peticion.leer(cruda) {
    ok(p.metodo == "POST" && p.ruta == "/foto" && p.query["n"] == "mi foto.jpg" && p.largo == 3, "lee la petición")
    ok(cruda[i...] == Data("xyz".utf8), "el cuerpo empieza donde toca")
} else { ok(false, "lee la petición") }
ok(Peticion.leer(Data("GET / HTTP/1.1\r\nHost: x\r\n".utf8)) == nil, "espera la cabecera completa")
ok(Peticion.leer(Data("basura\r\n\r\n".utf8)) == nil, "rechaza basura")
ok(Peticion.leer(Data("GET / HTTP/1.1\r\nContent-Length: abc\r\n\r\n".utf8))!.0.largo == -1, "largo inválido no pasa por cero")

func trozos(_ s: String) -> Trozos.Estado { Trozos.leer(Data(s.utf8), desde: 0) }
ok(trozos("3\r\nabc\r\n2;x=1\r\nde\r\n0\r\n\r\n") == .listo(Data("abcde".utf8)), "junta los trozos")
ok(trozos("5\r\nab") == .falta && trozos("zz\r\nab\r\n") == .malo && trozos("-1\r\n") == .malo && trozos("2\r\nabXX0\r\n\r\n") == .malo && trozos("FFFFFFFF\r\n") == .malo, "trozos incompletos o inválidos")

ok(mismaClave("abc", "abc") && !mismaClave("abd", "abc") && !mismaClave("", "") && !mismaClave("ab", "abc"), "clave")
let k = claveNueva(); ok(k.count == 32 && k != claveNueva(), "clave nueva de 128 bits")

let jpg = Data([0xFF, 0xD8, 0xFF, 0xE0] + [UInt8](repeating: 0, count: 20))
ok(Foto.tipo(jpg) == "jpg", "jpg")
ok(Foto.tipo(Data([0, 0, 0, 24] + Array("ftypheic".utf8) + [0, 0])) == "heic", "heic")
ok(Foto.tipo(Data("#!/bin/bash rm -rf".utf8)) == nil, "un script no es una foto")
ok(Foto.tipo(Data([0xFF, 0xD8])) == nil, "muy corto")

ok(Foto.nombre("../../.ssh/authorized_keys", tipo: "jpg") == "authorized_keys.jpg", "sin carpetas")
ok(Foto.nombre(".zshrc", tipo: "png") == "zshrc.png", "sin archivos ocultos")
ok(Foto.nombre("IMG_1.HEIC", tipo: "jpg") == "IMG_1.jpg", "extensión real")
ok(Foto.nombre("image.jpg", tipo: "jpg", fecha: Date(timeIntervalSince1970: 0)).hasPrefix("Foto 19"), "nombre genérico lleva la fecha")
ok(Foto.nombre("..", tipo: "jpg").hasPrefix("Foto "), "nombre vacío")

let dir = FileManager.default.temporaryDirectory.appendingPathComponent("chapuzon-\(UUID().uuidString)")
try! FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
let a = try! Foto.guardar(Data("1".utf8), nombre: "a.jpg", en: dir), b = try! Foto.guardar(Data("2".utf8), nombre: "a.jpg", en: dir)
ok(b.lastPathComponent == "a 2.jpg" && (try! Data(contentsOf: a)) == Data("1".utf8), "nunca reemplaza")
try? FileManager.default.removeItem(at: dir)

func limpio(_ s: String) -> [String: Any]? { Mensaje.limpiar(Data(s.utf8)) }
ok(limpio(#"{"t":"mueve","id":"a1","lado":"izq","y":7,"p":-3,"extra":1}"#).map { $0["y"] as! Double == 1 && $0["p"] as! Double == 0 && $0["extra"] == nil } == true, "limita y quita extras")
ok(limpio(#"{"t":"mueve","id":"a1","lado":"x","y":0,"p":0}"#) == nil, "lado inválido")
ok(limpio(#"{"t":"toma","id":"a1","ar":1,"mini":"https://malo.com/x.jpg"}"#) == nil, "la miniatura no puede ser un enlace")
ok(limpio(#"{"t":"vuelve","id":"A');x("}"#) == nil, "id con código")
ok(limpio(#"{"t":"aterrizo","id":"a1"}"#) == nil, "mensaje desconocido")

// A real 4x2 image: the animation needs its small copy, and a broken one must not crash
let espacio = CGContext(data: nil, width: 4, height: 2, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
let png = NSMutableData(), sale = CGImageDestinationCreateWithData(png, "public.png" as CFString, 1, nil)!
CGImageDestinationAddImage(sale, espacio.makeImage()!, nil); CGImageDestinationFinalize(sale)
ok(Foto.mini(png as Data).map { $0.ar == 2 && $0.url.hasPrefix("data:image/jpeg;base64,") } == true, "miniatura con su proporción")
ok(Foto.mini(jpg) == nil, "una foto dañada no tiene miniatura")

let pasos = Atajo.receta(url: "http://mac.local:47820/foto?k=abc")["WFWorkflowActions"] as! [[String: Any]]
let envios = pasos.filter { $0["WFWorkflowActionIdentifier"] as? String == "is.workflow.actions.downloadurl" }.map { $0["WFWorkflowActionParameters"] as! [String: Any] }
ok(envios.count == 2 && envios.allSatisfy { $0["WFURL"] as? String == "http://mac.local:47820/foto?k=abc" && $0["WFHTTPMethod"] as? String == "POST" && $0["WFHTTPBodyType"] as? String == "File" }, "el atajo manda lo compartido o la captura")
ok(pasos.filter { $0["WFWorkflowActionIdentifier"] as? String == "is.workflow.actions.notification" }.count == 2 && PropertyListSerialization.propertyList(pasos, isValidFor: .binary), "el atajo avisa qué respondió el Mac")

let avisos = pasos.filter { $0["WFWorkflowActionIdentifier"] as? String == "is.workflow.actions.notification" }.map { p -> String? in
    let c = (p["WFWorkflowActionParameters"] as! [String: Any])["WFNotificationActionBody"] as! [String: Any], v = c["Value"] as! [String: Any]
    return ((v["attachmentsByRange"] as! [String: Any])["{0, 1}"] as! [String: Any])["OutputUUID"] as? String
}
ok(avisos == envios.map { $0["UUID"] as? String }, "cada aviso muestra la respuesta de su propio envío")

print(malas == 0 ? "\(total) pruebas bien" : "\(malas) de \(total) fallaron")
exit(malas == 0 ? 0 : 1)
