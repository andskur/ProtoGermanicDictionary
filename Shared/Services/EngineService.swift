import Foundation
import Wurda

/// Errors returned when bundled packs or the word index cannot be opened safely.
public enum PackStartupError: Error, Equatable, Sendable {
    case missingLexiconPack
    case missingLexiconSignature
    case missingInscriptionsPack
    case missingInscriptionsSignature
    case signatureFailed(String)
    case packOpenFailed(String)
    case missingWordIndex
    case invalidWordIndex(String)

    public var title: String {
        switch self {
        case .missingLexiconPack, .missingInscriptionsPack:
            return "Dictionary data is missing"
        case .missingLexiconSignature, .missingInscriptionsSignature, .signatureFailed:
            return "Dictionary data could not be verified"
        case .packOpenFailed:
            return "Dictionary data could not be opened"
        case .missingWordIndex, .invalidWordIndex:
            return "Word index is unavailable"
        }
    }

    public var message: String {
        switch self {
        case .missingLexiconPack:
            return "This build does not include the \(AppConfig.current.languageName) lexicon pack. Reinstall the app or run the pack fetch script before building."
        case .missingLexiconSignature:
            return "The signature file for the lexicon pack is missing. The app will not open unsigned data."
        case .missingInscriptionsPack:
            return "This build does not include the inscriptions pack. Reinstall the app or run the pack fetch script before building."
        case .missingInscriptionsSignature:
            return "The signature file for the inscriptions pack is missing. The app will not open unsigned data."
        case .signatureFailed(let detail):
            return "Signature verification failed (\(detail)). The app refuses to open unverified data."
        case .packOpenFailed(let detail):
            return "The verified data pack could not be opened (\(detail))."
        case .missingWordIndex:
            return "The bundled A to Z word index is missing. Run the word index build script before building."
        case .invalidWordIndex(let detail):
            return "The bundled word index does not match the installed lexicon pack (\(detail))."
        }
    }
}

/// Summary metadata exposed to the UI after startup verification succeeds.
public struct LoadedPackMetadata: Equatable, Sendable {
    public let lexiconVersion: String
    public let inscriptionsVersion: String
    public let entryCount: Int
    public let inscriptionCount: Int
    public let wurdaVersion: String
    public let attributions: [String]
}

/// Actor owning the immutable `Wurda` engine handle so every engine call runs
/// off the main thread.
public actor EngineService {
    public struct StartupBundle: Sendable {
        public let metadata: LoadedPackMetadata
        public let wordIndex: WordIndex
    }

    private let engine: Wurda
    public let metadata: LoadedPackMetadata
    public let wordIndex: WordIndex

    public init(engine: Wurda, metadata: LoadedPackMetadata, wordIndex: WordIndex) {
        self.engine = engine
        self.metadata = metadata
        self.wordIndex = wordIndex
    }

    /// Loads, signature-verifies, and opens the bundled lexicon and inscriptions
    /// packs alongside the build-time word index off the main thread.
    public static func loadFromBundle(
        bundle: Bundle = .main,
        subdirectory: String? = AppConfig.current.packsSubdirectory
    ) throws -> EngineService {
        guard let lexiconURL = bundle.url(
            forResource: nil,
            withExtension: "wpk",
            subdirectory: subdirectory,
            prefix: AppConfig.current.lexiconPackPrefix
        ) else {
            throw PackStartupError.missingLexiconPack
        }
        let lexiconSigURL = lexiconURL.appendingPathExtension("minisig")
        guard FileManager.default.fileExists(atPath: lexiconSigURL.path) else {
            throw PackStartupError.missingLexiconSignature
        }

        guard let inscriptionsURL = bundle.url(
            forResource: nil,
            withExtension: "wpk",
            subdirectory: subdirectory,
            prefix: AppConfig.current.inscriptionsPackPrefix
        ) else {
            throw PackStartupError.missingInscriptionsPack
        }
        let inscriptionsSigURL = inscriptionsURL.appendingPathExtension("minisig")
        guard FileManager.default.fileExists(atPath: inscriptionsSigURL.path) else {
            throw PackStartupError.missingInscriptionsSignature
        }

        return try loadFromFiles(
            lexiconURL: lexiconURL,
            inscriptionsURL: inscriptionsURL,
            wordIndexURL: bundle.url(
                forResource: AppConfig.current.wordIndexResourceName,
                withExtension: AppConfig.current.wordIndexExtension,
                subdirectory: subdirectory
            )
        )
    }

    /// Opens signed packs from explicit URLs and checks that the word index
    /// matches the lexicon pack SHA-256 digest.
    public static func loadFromFiles(
        lexiconURL: URL,
        inscriptionsURL: URL,
        wordIndexURL: URL?
    ) throws -> EngineService {
        let engine: Wurda
        do {
            engine = try Wurda(
                lexicon: lexiconURL,
                inscriptions: inscriptionsURL,
                verify: .signed
            )
        } catch let error as WurdaError {
            if error.code == .signature {
                throw PackStartupError.signatureFailed(error.message)
            }
            throw PackStartupError.packOpenFailed(error.message)
        } catch {
            throw PackStartupError.packOpenFailed(error.localizedDescription)
        }

        guard let wordIndexURL else {
            throw PackStartupError.missingWordIndex
        }

        let lexiconBytes: Data
        let indexBytes: Data
        do {
            lexiconBytes = try Data(contentsOf: lexiconURL)
            indexBytes = try Data(contentsOf: wordIndexURL)
        } catch {
            throw PackStartupError.invalidWordIndex(error.localizedDescription)
        }

        let packSHA = WordIndex.sha256Hex(of: lexiconBytes)
        let wordIndex: WordIndex
        do {
            wordIndex = try WordIndex.decode(data: indexBytes, expectedPackSHA256: packSHA)
        } catch let error as WordIndex.LoadError {
            throw PackStartupError.invalidWordIndex(String(describing: error))
        }

        let info = try mapPackError { try engine.info() }
        let lexiconVersion = info.packs.first?.dataVersion ?? "unknown"
        let entryCount = info.packs.reduce(0) { $0 + Int($1.counts.entries) }
        let inscriptionsVersion = info.inscriptionsPack?.dataVersion ?? "unknown"
        let inscriptionCount = Int(info.inscriptionsPack?.counts.inscriptions ?? 0)

        let metadata = LoadedPackMetadata(
            lexiconVersion: lexiconVersion,
            inscriptionsVersion: inscriptionsVersion,
            entryCount: entryCount,
            inscriptionCount: inscriptionCount,
            wurdaVersion: info.sdkVersion,
            attributions: info.attribution
        )

        return EngineService(engine: engine, metadata: metadata, wordIndex: wordIndex)
    }

    public func startupBundle() -> StartupBundle {
        StartupBundle(metadata: metadata, wordIndex: wordIndex)
    }

    public func search(_ request: SearchRequest) throws -> SearchResult {
        try engine.search(request)
    }

    public func entry(_ request: EntryRequest) throws -> EntryResult {
        try engine.entry(request)
    }

    public func paradigm(_ id: String) throws -> ParadigmResult {
        try engine.paradigm(id)
    }

    public func etymology(_ request: EtymologyRequest) throws -> EtymologyResult {
        try engine.etymology(request)
    }

    public func descendants(_ id: String) throws -> DescendantsResult {
        try engine.descendants(id)
    }

    public func analyse(_ request: AnalyseRequest) throws -> AnalyseResult {
        try engine.analyse(request)
    }

    public func write(_ request: WriteRequest) throws -> WriteResult {
        try engine.write(request)
    }

    public func read(_ request: ReadRequest) throws -> ReadResult {
        try engine.read(request)
    }

    public func alliterate(_ request: AlliterateRequest) throws -> AlliterateResult {
        try engine.alliterate(request)
    }

    public func rhyme(_ request: RhymeRequest) throws -> RhymeResult {
        try engine.rhyme(request)
    }

    public func compare(_ request: CompareRequest) throws -> CompareResult {
        try engine.compare(request)
    }

    public func attestations(_ idOrLemma: String) throws -> AttestsResult {
        try engine.attestations(idOrLemma)
    }

    public func inscription(_ idOrSignum: String) throws -> InscriptionResult {
        try engine.inscription(idOrSignum)
    }

    public func inscriptions() throws -> InscriptionsListResult {
        try engine.inscriptions()
    }

    public func buildName(first: String, second: String, female: Bool) throws -> NameResult {
        try engine.buildName(NameRequest(first: first, second: second, female: female))
    }

    public func nameElements() throws -> NameElementsResult {
        try engine.nameElements()
    }

    private static func mapPackError<T>(_ body: () throws -> T) throws -> T {
        do {
            return try body()
        } catch let error as WurdaError {
            throw PackStartupError.packOpenFailed(error.message)
        } catch {
            throw PackStartupError.packOpenFailed(error.localizedDescription)
        }
    }
}

private extension Bundle {
    func url(
        forResource resourceName: String?,
        withExtension ext: String,
        subdirectory: String?,
        prefix: String
    ) -> URL? {
        guard let urls = urls(forResourcesWithExtension: ext, subdirectory: subdirectory) else {
            return nil
        }
        return urls
            .filter { url in
                let base = url.lastPathComponent
                if let resourceName {
                    return base == "\(resourceName).\(ext)"
                }
                return base.hasPrefix(prefix)
            }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
            .first
    }
}
