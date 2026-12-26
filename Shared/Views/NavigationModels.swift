import SwiftUI
import UniformTypeIdentifiers

public struct WordRoute: Hashable, Sendable {
    public let idOrLemma: String
    public init(idOrLemma: String) {
        self.idOrLemma = idOrLemma
    }
}

public struct InscriptionRoute: Hashable, Sendable {
    public let idOrSignum: String
    public init(idOrSignum: String) {
        self.idOrSignum = idOrSignum
    }
}

public struct CompareRoute: Hashable, Sendable {
    public let entryIDs: [String]
    public init(entryIDs: [String]) {
        self.entryIDs = entryIDs
    }
}

public struct DraftRoute: Hashable, Sendable {
    public let draftID: String
    public init(draftID: String) {
        self.draftID = draftID
    }
}

public struct JSONExportDocument: FileDocument {
    public static var readableContentTypes: [UTType] { [.json] }
    public var data: Data

    public init(data: Data) {
        self.data = data
    }

    public init(configuration: ReadConfiguration) throws {
        self.data = configuration.file.regularFileContents ?? Data()
    }

    public func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
