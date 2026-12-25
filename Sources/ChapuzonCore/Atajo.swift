import Foundation

/// The iPhone shortcut: sends what was shared, or a screenshot when it runs without anything (Back Tap).
public enum Atajo {
    public static func receta(url: String) -> [String: Any] {
        func ficha(_ v: [String: Any]) -> [String: Any] { ["Value": v, "WFSerializationType": "WFTextTokenAttachment"] }
        func accion(_ id: String, _ p: [String: Any]) -> [String: Any] { ["WFWorkflowActionIdentifier": "is.workflow.actions." + id, "WFWorkflowActionParameters": p] }
        /// Sends it and shows what the Mac answered, so a photo that did not arrive never looks sent.
        func mandar(_ v: [String: Any]) -> [[String: Any]] {
            let r = UUID().uuidString, salida: [String: Any] = ["Type": "ActionOutput", "OutputUUID": r, "OutputName": "Contents of URL"]
            return [
                accion("downloadurl", ["WFURL": url, "WFHTTPMethod": "POST", "WFHTTPBodyType": "File", "WFRequestVariable": ficha(v), "ShowHeaders": false, "UUID": r]),
                accion("notification", ["WFNotificationActionTitle": "Chapuzón", "WFNotificationActionSound": false,
                                        "WFNotificationActionBody": ["Value": ["string": "\u{FFFC}", "attachmentsByRange": ["{0, 1}": salida]], "WFSerializationType": "WFTextTokenString"]]),
            ]
        }
        let compartido: [String: Any] = ["Type": "ExtensionInput"], si = UUID().uuidString, cada = UUID().uuidString, pantalla = UUID().uuidString
        return [
            "WFWorkflowName": "Chapuzón",
            "WFWorkflowMinimumClientVersion": 900, "WFWorkflowMinimumClientVersionString": "900", "WFWorkflowClientVersion": "2302.0.4",
            "WFWorkflowIcon": ["WFWorkflowIconStartColor": 463140863, "WFWorkflowIconGlyphNumber": 59511],
            "WFWorkflowTypes": ["ActionExtension"],
            "WFWorkflowInputContentItemClasses": ["WFImageContentItem"],
            "WFWorkflowOutputContentItemClasses": [String](), "WFWorkflowImportQuestions": [Any](), "WFWorkflowHasShortcutInputVariables": true,
            "WFWorkflowActions": [[
                accion("conditional", ["GroupingIdentifier": si, "WFControlFlowMode": 0, "WFCondition": 100, "WFInput": ["Type": "Variable", "Variable": ficha(compartido)]]),
                accion("repeat.each", ["GroupingIdentifier": cada, "WFControlFlowMode": 0, "WFInput": ficha(compartido)]),
            ], mandar(["Type": "Variable", "VariableName": "Repeat Item"]), [
                accion("repeat.each", ["GroupingIdentifier": cada, "WFControlFlowMode": 2]),
                accion("conditional", ["GroupingIdentifier": si, "WFControlFlowMode": 1]),
                accion("takescreenshot", ["UUID": pantalla]),
            ], mandar(["Type": "ActionOutput", "OutputUUID": pantalla, "OutputName": "Screenshot"]), [
                accion("conditional", ["GroupingIdentifier": si, "WFControlFlowMode": 2]),
            ]].flatMap { $0 },
        ]
    }

    /// Apple only imports signed shortcuts. Both copies hold the key: the unsigned one is erased here, the signed one by whoever opens it.
    public static func crear(url: String) throws -> URL {
        let d = FileManager.default.temporaryDirectory.appendingPathComponent("chapuzon-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: d, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        let crudo = d.appendingPathComponent("crudo.shortcut"), firmado = d.appendingPathComponent("Chapuzón.shortcut")
        defer { try? FileManager.default.removeItem(at: crudo) }
        try PropertyListSerialization.data(fromPropertyList: receta(url: url), format: .binary, options: 0).write(to: crudo)
        let p = Process(); p.executableURL = URL(fileURLWithPath: "/usr/bin/shortcuts")
        p.arguments = ["sign", "--mode", "people-who-know-me", "--input", crudo.path, "--output", firmado.path]
        p.standardOutput = FileHandle.nullDevice; p.standardError = FileHandle.nullDevice
        try p.run()
        DispatchQueue.global().asyncAfter(deadline: .now() + 30) { if p.isRunning { p.terminate() } }      // Apple did not answer
        p.waitUntilExit()
        guard p.terminationStatus == 0, FileManager.default.fileExists(atPath: firmado.path) else { throw CocoaError(.fileWriteUnknown) }
        return firmado
    }
}
