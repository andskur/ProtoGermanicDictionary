import AppKit
import SwiftUI
import UniformTypeIdentifiers
import Wurda
import WurdaDesign

public struct MacRuneSharePayload: Equatable, Sendable {
    public let runes: String
    public let transliteration: String
    public let labelKind: String
    public let scriptName: String

    public init(runes: String, transliteration: String, labelKind: String, scriptName: String) {
        self.runes = runes
        self.transliteration = transliteration
        self.labelKind = labelKind
        self.scriptName = scriptName
    }

    public var suggestedFileName: String {
        let cleaned = transliteration
            .lowercased()
            .replacingOccurrences(of: #"[^a-z0-9]+"#, with: "-", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet(charactersIn: "-"))
        return "\(cleaned.isEmpty ? "runes" : cleaned)-runes.png"
    }
}

public enum MacRuneImageRenderer {
    @MainActor
    public static func renderImage(_ payload: MacRuneSharePayload) -> NSImage? {
        WurdaFonts.registerAll()
        let card = VStack(alignment: .leading, spacing: 14) {
            Text(payload.runes)
                .font(.custom(WurdaFonts.notoSansRunic.postScriptName, size: 46))
                .foregroundStyle(Color(.sRGB, red: 0.96, green: 0.95, blue: 0.92, opacity: 1.0))
                .fixedSize(horizontal: false, vertical: true)
            Text(payload.transliteration)
                .font(.custom(WurdaFonts.sourceSerifRegular.postScriptName, size: 24))
                .foregroundStyle(Color(.sRGB, red: 0.81, green: 0.78, blue: 0.73, opacity: 1.0))
                .fixedSize(horizontal: false, vertical: true)
            Text("\(payload.labelKind) \u{00B7} \(payload.scriptName)")
                .font(.custom(WurdaFonts.interSemiBold.postScriptName, size: 14))
                .foregroundStyle(Color(.sRGB, red: 0.81, green: 0.78, blue: 0.73, opacity: 1.0))
        }
        .padding(36)
        .frame(width: 640, alignment: .leading)
        .background(Color(.sRGB, red: 0.118, green: 0.114, blue: 0.102, opacity: 1.0))

        let renderer = ImageRenderer(content: card)
        renderer.scale = 2.0
        renderer.isOpaque = true
        return renderer.nsImage
    }

    @MainActor
    public static func renderPNGData(_ payload: MacRuneSharePayload) -> Data? {
        guard let image = renderImage(payload),
              let tiff = image.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff) else {
            return nil
        }
        return bitmap.representation(using: .png, properties: [:])
    }

    @MainActor
    public static func savePNGWithPanel(payload: MacRuneSharePayload) -> (message: String, isError: Bool)? {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.canCreateDirectories = true
        panel.nameFieldStringValue = payload.suggestedFileName
        panel.title = "Save Rune Image"
        guard panel.runModal() == .OK, let url = panel.url else {
            return nil
        }
        guard let data = renderPNGData(payload) else {
            return ("Could not render PNG image.", true)
        }
        do {
            try data.write(to: url, options: .atomic)
            return ("Saved \(url.lastPathComponent).", false)
        } catch {
            return ("Could not save image: \(error.localizedDescription)", true)
        }
    }

    @MainActor
    public static func presentShareMenu(payload: MacRuneSharePayload, from anchorView: NSView?) {
        guard let image = renderImage(payload) else { return }
        let picker = NSSharingServicePicker(items: [image])
        let targetView = anchorView ?? NSApp.keyWindow?.contentView
        guard let targetView else { return }
        let rect: NSRect
        if anchorView != nil {
            rect = NSRect(x: targetView.bounds.midX, y: targetView.bounds.minY, width: 1, height: 1)
        } else {
            rect = NSRect(
                x: max(16, targetView.bounds.maxX - 96),
                y: max(16, targetView.bounds.maxY - 24),
                width: 1,
                height: 1
            )
        }
        picker.show(relativeTo: rect, of: targetView, preferredEdge: .minY)
    }
}

public enum MacSavedDataPanels {
    @MainActor
    public static func exportJSON(appState: AppState) -> (message: String, isError: Bool)? {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.canCreateDirectories = true
        panel.nameFieldStringValue = "wurda-saved-words.json"
        panel.title = "Export Saved Words and Drafts"
        guard panel.runModal() == .OK, let url = panel.url else {
            return nil
        }
        do {
            let data = try appState.exportJSONData()
            try data.write(to: url, options: .atomic)
            return ("Exported saved words and drafts to \(url.lastPathComponent).", false)
        } catch {
            return ("Export failed: \(error.localizedDescription)", true)
        }
    }

    public enum ImportReadResult: Equatable, Sendable {
        case success(Data)
        case failure(String)
    }

    public static func readValidatedImportData(from url: URL) -> ImportReadResult {
        if let fileSize = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize,
           fileSize > ExportPayload.maxImportBytes {
            return .failure("This file is too large to import (limit is 1 MB). Nothing was changed.")
        }
        guard let data = try? Data(contentsOf: url) else {
            return .failure("Could not open the selected file. Nothing was changed.")
        }
        if data.count > ExportPayload.maxImportBytes {
            return .failure("This file is too large to import (limit is 1 MB). Nothing was changed.")
        }
        return .success(data)
    }

    @MainActor
    public static func importJSON(appState: AppState) -> (message: String, isError: Bool)? {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.title = "Import Saved Words and Drafts"
        guard panel.runModal() == .OK, let url = panel.url else {
            return nil
        }
        switch readValidatedImportData(from: url) {
        case .failure(let message):
            return (message, true)
        case .success(let data):
            switch appState.importJSONData(data) {
            case .success(_, _, let summary):
                return (summary.message, false)
            case .failure(let message):
                return (message, true)
            }
        }
    }
}

public enum DraftReorderHelper {
    public static func move<T>(items: [T], from sourceIndex: Int, to destinationIndex: Int) -> [T] {
        guard items.indices.contains(sourceIndex),
              items.indices.contains(destinationIndex),
              sourceIndex != destinationIndex else {
            return items
        }
        var next = items
        let element = next.remove(at: sourceIndex)
        next.insert(element, at: destinationIndex)
        return next
    }
}
