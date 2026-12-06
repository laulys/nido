import AppKit
import Foundation
import PDFKit
import UniformTypeIdentifiers
import Vision

/// Nido's folders, the same four as in the Nido app.
enum Folder: String, Codable, CaseIterable, Identifiable {
    case trabajo = "Trabajo"
    case personal = "Personal"
    case referencias = "Referencias"
    case ideas = "Ideas"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .trabajo: return "briefcase"
        case .personal: return "person"
        case .referencias: return "bookmark"
        case .ideas: return "lightbulb"
        }
    }
}

/// Decides where a dropped thing goes and what to call it.
/// Everything runs on the Mac: it reads the text in images (Vision) and PDFs (PDFKit),
/// then looks for words that point to a folder.
enum Organizer {
    struct Result {
        var folder: Folder
        var title: String
    }

    private static let keywords: [Folder: [String]] = [
        .trabajo: ["factura", "invoice", "presupuesto", "propuesta", "proposal", "contrato", "contract",
                   "cliente", "client", "reunión", "reunion", "meeting", "proyecto", "project", "brief",
                   "entrega", "deadline", "informe", "report", "kpi", "roadmap", "sprint", "equipo",
                   "agenda", "nómina", "iva", "deck", "figma", "jira", "slack"],
        .personal: ["billete", "boarding", "vuelo", "flight", "tren", "renfe", "reserva", "booking",
                    "hotel", "médico", "medico", "cita", "receta", "pedido", "order", "envío", "envio",
                    "entrada", "ticket", "cumpleaños", "familia", "casa", "alquiler", "banco", "gimnasio",
                    "restaurante", "viaje", "pasaporte"],
        .ideas: ["idea", "ideas", "quizá", "quiza", "probar", "pendiente", "pensar", "boceto", "sketch",
                 "nota", "notas", "todo", "to do", "inspiración", "inspiracion", "concepto"],
        .referencias: ["referencia", "reference", "inspiration", "moodboard", "article", "artículo",
                       "articulo", "guía", "guia", "guide", "tutorial", "docs", "documentation", "paper",
                       "dribbble", "behance", "pinterest", "medium", "design system"],
    ]

    static func organize(_ url: URL) async -> Result {
        let type = UTType(filenameExtension: url.pathExtension) ?? .data
        let text = await readText(url, type: type)
        let haystack = (url.deletingPathExtension().lastPathComponent + " " + text).lowercased()

        var best: (Folder, Int)? = nil
        for (folder, words) in keywords {
            let score = words.reduce(0) { $0 + (haystack.contains($1) ? 1 : 0) }
            if score > 0, score > (best?.1 ?? 0) { best = (folder, score) }
        }
        let folder = best?.0 ?? fallback(for: type)
        return Result(folder: folder, title: title(for: url, text: text))
    }

    /// When no word decides it: text goes to Ideas, office files to Trabajo, the rest to Referencias.
    private static func fallback(for type: UTType) -> Folder {
        if type.conforms(to: .plainText) || type.identifier == "net.daringfireball.markdown" { return .ideas }
        let office = ["docx", "doc", "xlsx", "xls", "pptx", "ppt", "key", "numbers", "pages", "csv"]
        if let ext = type.preferredFilenameExtension, office.contains(ext) { return .trabajo }
        return .referencias
    }

    /// A short name: the first readable line of a screenshot, otherwise the file name.
    private static func title(for url: URL, text: String) -> String {
        let fileName = url.deletingPathExtension().lastPathComponent
        let looksGeneric = fileName.lowercased().hasPrefix("captura") || fileName.lowercased().hasPrefix("screenshot")
            || fileName.lowercased().hasPrefix("image") || fileName.lowercased().hasPrefix("img_")
        guard looksGeneric else { return fileName }
        let line = text.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .first { $0.count >= 4 && $0.count <= 60 && $0.rangeOfCharacter(from: .letters) != nil }
        return line.map { String($0.prefix(40)) } ?? fileName
    }

    private static func readText(_ url: URL, type: UTType) async -> String {
        if type.conforms(to: .image) { return await recognizeText(in: url) }
        if type.conforms(to: .pdf) {
            return String((PDFDocument(url: url)?.string ?? "").prefix(4000))
        }
        if type.conforms(to: .text) || type.conforms(to: .plainText) {
            return String(((try? String(contentsOf: url, encoding: .utf8)) ?? "").prefix(4000))
        }
        return ""
    }

    private static func recognizeText(in url: URL) async -> String {
        guard let image = NSImage(contentsOf: url),
              let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return "" }
        return await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let request = VNRecognizeTextRequest()
                request.recognitionLevel = .accurate
                request.recognitionLanguages = ["es-ES", "en-US"]
                request.usesLanguageCorrection = true
                try? VNImageRequestHandler(cgImage: cg).perform([request])
                let lines = (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }
                continuation.resume(returning: lines.joined(separator: "\n"))
            }
        }
    }
}
