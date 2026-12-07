// nido-mcp: a Model Context Protocol server (stdio) that lets Claude Code use Nido.
// Claude can add and tick tasks (they live in Apple Reminders), write notes that Nido files,
// write in the Bloc, run the focus timer and keep the Mac awake.
// It talks to the running Nido app through small JSON files in its inbox folder.

import AppKit
import Foundation

let bundleID = "app.nido.notch"
let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
    .appendingPathComponent("Nido Notch", isDirectory: true)
let inbox = support.appendingPathComponent("inbox", isDirectory: true)
let stateFile = support.appendingPathComponent("state.json")

// MARK: Tools

struct Tool {
    let name: String
    let description: String
    let properties: [String: [String: String]]
    let required: [String]

    var json: [String: Any] {
        [
            "name": name,
            "description": description,
            "inputSchema": ["type": "object", "properties": properties, "required": required],
        ]
    }
}

let tools: [Tool] = [
    Tool(name: "nido_add_task",
         description: "Apunta una tarea en Nido (va a Recordatorios de Apple, así que también sale en el iPhone). Úsalo cuando la persona diga «apúntalo», «recuérdame…», «tengo que…». Si dice una hora, pásala en `due`. Para varias cosas a la vez, llama una vez por tarea.",
         properties: ["title": ["type": "string", "description": "La tarea, corta y en imperativo. Ej.: «Terminar el diseño de mi web»."],
                      "due": ["type": "string", "description": "Opcional. Fecha y hora local ISO 8601, p. ej. 2026-12-05T17:00. Con hora, suena como recordatorio."]],
         required: ["title"]),
    Tool(name: "nido_complete_task",
         description: "Marca como hecha una tarea de Nido (y de Recordatorios). Busca por título, también por parte del título.",
         properties: ["title": ["type": "string", "description": "Título o parte del título de la tarea."]],
         required: ["title"]),
    Tool(name: "nido_list_tasks",
         description: "Devuelve las tareas de hoy en Nido (pendientes y hechas), el estado del foco y si el Mac está en «Despierto».",
         properties: [:], required: []),
    Tool(name: "nido_add_note",
         description: "Guarda una nota en Nido: va al Bloc del notch, a Notas de Apple (carpeta «Nido», también en el iPhone) y a Clips, ordenada en Trabajo, Personal, Referencias o Ideas.",
         properties: ["text": ["type": "string", "description": "El texto de la nota. La primera línea será su nombre."]],
         required: ["text"]),
    Tool(name: "nido_write_bloc",
         description: "Añade una línea al Bloc del día de Nido.",
         properties: ["text": ["type": "string", "description": "Lo que hay que escribir."]],
         required: ["text"]),
    Tool(name: "nido_plan_day",
         description: "Planea el día: coloca las tareas de hoy sin hora en los huecos libres entre los eventos del calendario, primero las importantes (30 min cada una, hasta las 20:00) y les pone aviso.",
         properties: [:], required: []),
    Tool(name: "nido_wrap_up",
         description: "Cierra el día: pasa a mañana todo lo que queda pendiente de hoy.",
         properties: [:], required: []),
    Tool(name: "nido_start_focus",
         description: "Empieza el temporizador de foco de Nido.",
         properties: ["minutes": ["type": "number", "description": "Minutos. Por defecto 25."],
                      "task": ["type": "string", "description": "Opcional. En qué tarea se va a concentrar."]],
         required: []),
    Tool(name: "nido_stop_focus",
         description: "Para y reinicia el temporizador de foco.",
         properties: [:], required: []),
    Tool(name: "nido_keep_awake",
         description: "Mantiene el Mac despierto (no se apaga la pantalla ni se duerme) durante unas horas. Útil mientras Claude trabaja en algo largo. 0 lo apaga.",
         properties: ["hours": ["type": "number", "description": "Horas, hasta 24. 0 para dejar que el Mac se duerma."]],
         required: ["hours"]),
]

// MARK: Talking to the app

func ensureAppRunning() {
    if NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).isEmpty {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        p.arguments = ["-g", "-b", bundleID]
        try? p.run()
        p.waitUntilExit()
        Thread.sleep(forTimeInterval: 1.5)
    }
}

func send(_ command: [String: Any]) throws {
    try FileManager.default.createDirectory(at: inbox, withIntermediateDirectories: true)
    let name = String(format: "%.6f-%@.json", Date().timeIntervalSince1970, UUID().uuidString)
    let data = try JSONSerialization.data(withJSONObject: command)
    let tmp = inbox.appendingPathComponent(name + ".tmp")
    try data.write(to: tmp)
    try FileManager.default.moveItem(at: tmp, to: inbox.appendingPathComponent(name))
}

func readState() -> [String: Any]? {
    guard let data = try? Data(contentsOf: stateFile) else { return nil }
    return try? JSONSerialization.jsonObject(with: data) as? [String: Any]
}

func describeState() -> String {
    guard let s = readState() else { return "Nido no tiene datos todavía. ¿Está abierta la app?" }
    var lines: [String] = []
    let open = s["por_hacer"] as? [[String: Any]] ?? []
    let done = s["hechas_hoy"] as? [[String: Any]] ?? []
    lines.append("Por hacer (\(open.count)):")
    for t in open {
        let hora = (t["hora"] as? String).flatMap { $0.isEmpty ? nil : $0 }
        lines.append("- \(t["titulo"] as? String ?? "")" + (hora.map { " · \($0)" } ?? ""))
    }
    lines.append("Hechas hoy (\(done.count)):")
    for t in done { lines.append("- \(t["titulo"] as? String ?? "")") }
    if let foco = s["foco"] as? [String: Any] {
        lines.append("Foco: \(foco["estado"] as? String ?? "") \(foco["queda"] as? String ?? "")")
    }
    lines.append("Despierto: \((s["despierto"] as? Bool) == true ? "sí" : "no")")
    if (s["recordatorios_conectados"] as? Bool) != true {
        lines.append("(Recordatorios no está conectado en Nido: las tareas se guardan solo en el Mac.)")
    }
    return lines.joined(separator: "\n")
}

func call(_ name: String, _ args: [String: Any]) throws -> String {
    guard tools.contains(where: { $0.name == name }) else { throw ToolError.unknown(name) }
    ensureAppRunning()
    switch name {
    case "nido_add_task":
        guard let title = args["title"] as? String else { throw ToolError.missing("title") }
        var cmd: [String: Any] = ["action": "add_task", "title": title]
        var when = ""
        if let due = args["due"] as? String {
            // Only a date Nido can read is passed on (and promised in the answer).
            let ok = ["yyyy-MM-dd'T'HH:mm:ssXXXXX", "yyyy-MM-dd'T'HH:mm:ss", "yyyy-MM-dd'T'HH:mm", "yyyy-MM-dd HH:mm", "yyyy-MM-dd"].contains { f in
                let d = DateFormatter(); d.locale = Locale(identifier: "en_US_POSIX"); d.dateFormat = f
                return d.date(from: due) != nil
            }
            if ok { cmd["due"] = due; when = " para \(due)" } else { when = " (sin fecha: no entendí «\(due)»)" }
        }
        try send(cmd)
        return "Apuntado en Nido: «\(title)»" + when + "."
    case "nido_complete_task":
        guard let title = args["title"] as? String else { throw ToolError.missing("title") }
        try send(["action": "complete_task", "title": title])
        return "Marcada como hecha en Nido: «\(title)»."
    case "nido_list_tasks":
        return describeState()
    case "nido_add_note":
        guard let text = args["text"] as? String else { throw ToolError.missing("text") }
        try send(["action": "add_note", "text": text])
        return "Nota guardada en Nido (Bloc, Clips y Notas de Apple › Nido)."
    case "nido_write_bloc":
        guard let text = args["text"] as? String else { throw ToolError.missing("text") }
        try send(["action": "write_bloc", "text": text])
        return "Escrito en el Bloc."
    case "nido_plan_day":
        try send(["action": "plan_day"])
        Thread.sleep(forTimeInterval: 1.5)
        return "Día planeado en Nido.\n\n" + describeState()
    case "nido_wrap_up":
        try send(["action": "wrap_up"])
        Thread.sleep(forTimeInterval: 1.5)
        return "Día cerrado: lo pendiente pasa a mañana.\n\n" + describeState()
    case "nido_start_focus":
        var cmd: [String: Any] = ["action": "start_focus", "minutes": (args["minutes"] as? Double) ?? 25]
        if let task = args["task"] as? String { cmd["task"] = task }
        try send(cmd)
        return "Foco en marcha."
    case "nido_stop_focus":
        try send(["action": "stop_focus"])
        return "Foco parado."
    case "nido_keep_awake":
        // At most a day: a forgotten «stay awake» must not keep the Mac up for good.
        let hours = min(24, max(0, (args["hours"] as? Double) ?? 2))
        try send(["action": "keep_awake", "hours": hours])
        return hours <= 0 ? "El Mac ya puede dormirse." : "El Mac se queda despierto \(hours) h."
    default:
        throw ToolError.unknown(name)
    }
}

enum ToolError: Error, CustomStringConvertible {
    case missing(String), unknown(String)
    var description: String {
        switch self {
        case .missing(let f): return "Falta el campo «\(f)»."
        case .unknown(let n): return "No conozco la herramienta \(n)."
        }
    }
}

// MARK: JSON-RPC over stdio

func reply(_ id: Any, result: [String: Any]) {
    write(["jsonrpc": "2.0", "id": id, "result": result])
}

func replyError(_ id: Any, code: Int, message: String) {
    write(["jsonrpc": "2.0", "id": id, "error": ["code": code, "message": message]])
}

func write(_ object: [String: Any]) {
    guard let data = try? JSONSerialization.data(withJSONObject: object),
          var line = String(data: data, encoding: .utf8) else { return }
    line += "\n"
    FileHandle.standardOutput.write(line.data(using: .utf8)!)
}

while let line = readLine(strippingNewline: true) {
    guard let data = line.data(using: .utf8),
          let msg = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
          let method = msg["method"] as? String else { continue }
    let id = msg["id"]
    let params = msg["params"] as? [String: Any] ?? [:]

    switch method {
    case "initialize":
        let version = params["protocolVersion"] as? String ?? "2025-06-18"
        reply(id ?? 0, result: [
            "protocolVersion": version,
            "capabilities": ["tools": [:]],
            "serverInfo": ["name": "nido", "version": "0.1.0"],
            "instructions": "Nido es la app de notas y tareas de la persona, en el notch de su Mac. Cuando diga que apuntes algo, que le recuerdes algo o que tiene que hacer algo, usa nido_add_task. Para ideas o apuntes largos, nido_add_note.",
        ])
    case "tools/list":
        reply(id ?? 0, result: ["tools": tools.map(\.json)])
    case "tools/call":
        let name = params["name"] as? String ?? ""
        let args = params["arguments"] as? [String: Any] ?? [:]
        do {
            let text = try call(name, args)
            reply(id ?? 0, result: ["content": [["type": "text", "text": text]]])
        } catch {
            reply(id ?? 0, result: ["content": [["type": "text", "text": "\(error)"]], "isError": true])
        }
    case "ping":
        reply(id ?? 0, result: [:])
    default:
        if let id { replyError(id, code: -32601, message: "Método no disponible: \(method)") }
    }
}
