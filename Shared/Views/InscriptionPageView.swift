import SwiftUI
import Wurda
import WurdaDesign
import WurdaDesignUI

/// Shared runic inscription detail view reusable on iPhone, iPad, and Mac.
public struct InscriptionPageView: View {
    @Bindable var appState: AppState
    let idOrSignum: String
    let maxWidth: CGFloat
    let onOpenWord: (String) -> Void
    let onLoadedInscription: ((String, String?) -> Void)?

    @State private var inscription: InscriptionResult?
    @State private var entryLemmasByID: [String: String] = [:]
    @State private var isLoading = true
    @State private var loadError: String?

    public init(
        appState: AppState,
        idOrSignum: String,
        maxWidth: CGFloat = 700,
        onOpenWord: @escaping (String) -> Void,
        onLoadedInscription: ((String, String?) -> Void)? = nil
    ) {
        self.appState = appState
        self.idOrSignum = idOrSignum
        self.maxWidth = maxWidth
        self.onOpenWord = onOpenWord
        self.onLoadedInscription = onLoadedInscription
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: WurdaSpace.s4) {
                if isLoading {
                    ProgressView("Loading inscription...")
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.vertical, WurdaSpace.s6)
                } else if let loadError {
                    Text(loadError)
                        .font(WurdaTypography.body)
                        .foregroundStyle(WurdaColor.accent)
                } else if let inscription {
                    content(inscription)
                }
            }
            .padding(.horizontal, WurdaSpace.s4)
            .padding(.vertical, WurdaSpace.s3)
            .frame(maxWidth: maxWidth, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .scrollDismissesKeyboard(.immediately)
        .background(WurdaColor.bgPage)
        .task(id: idOrSignum) {
            await loadInscription()
        }
    }

    @ViewBuilder
    private func content(_ ins: InscriptionResult) -> some View {
        let title = ins.object.findPlace.place.flatMap { place in
            if let obj = ins.object.objectTypeEn {
                return "\(place) \(obj)"
            }
            return place
        } ?? ins.object.objectTypeEn ?? ins.signum

        Text(title)
            .font(WurdaTypography.title)
            .foregroundStyle(WurdaColor.textPrimary)
            .wurdaSelectableText()
            .accessibilityAddTraits(.isHeader)

        let placeParts = AppFormatting.formatDetailFindPlace(signum: ins.signum, findPlace: ins.object.findPlace)
        let objectText: String? = {
            if let obj = ins.object.objectTypeEn {
                return ins.object.lost ? "\(obj), now lost" : obj
            }
            return ins.object.lost ? "now lost" : nil
        }()
        let dating = AppFormatting.formatDatingEn(ins.dating.text)
        let metaLine = [
            ins.signum,
            objectText,
            placeParts.isEmpty ? nil : placeParts.joined(separator: ", "),
            dating.isEmpty ? nil : dating,
        ].compactMap { $0 }.joined(separator: " \u{00B7} ")

        Text(metaLine)
            .font(WurdaTypography.small)
            .foregroundStyle(WurdaColor.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .wurdaSelectableText()

        let cleanTranslit = AppFormatting.cleanRundataText(ins.transliteration)
        RunePanel(
            runes: ins.runes ?? cleanTranslit,
            transliteration: cleanTranslit,
            scriptName: "",
            status: .attested
        )

        if let english = ins.readings.first(where: { $0.kind == "english" }) {
            Text(english.text)
                .font(WurdaTypography.body)
                .foregroundStyle(WurdaColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .wurdaSelectableText()
        }

        let linkedTokens = ins.tokens.filter { !$0.links.isEmpty }
        if !linkedTokens.isEmpty {
            SectionCard(title: "Words in the dictionary") {
                VStack(spacing: 0) {
                    ForEach(Array(linkedTokens.enumerated()), id: \.offset) { idx, token in
                        if let link = token.links.first {
                            Button {
                                onOpenWord(link.entry)
                            } label: {
                                HStack(alignment: .firstTextBaseline) {
                                    Text(AppFormatting.cleanInscriptionToken(token))
                                        .font(WurdaTypography.body)
                                        .foregroundStyle(WurdaColor.textSecondary)
                                    Spacer(minLength: WurdaSpace.s2)
                                    Text(WurdaTypography.lemmaDisplayString(entryLemmasByID[link.entry] ?? link.matchedForm))
                                        .font(WurdaTypography.lemmaList)
                                        .foregroundStyle(WurdaColor.textPrimary)
                                }
                                .frame(maxWidth: .infinity, minHeight: WurdaLayout.minTouchTarget)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .wurdaPointerHover()

                            if idx < linkedTokens.count - 1 {
                                Divider().overlay(WurdaColor.border)
                            }
                        }
                    }
                }
            }
        }

        Text(AppFormatting.rundataCredit)
            .font(WurdaTypography.small)
            .foregroundStyle(WurdaColor.textMuted)
    }

    private func loadInscription() async {
        isLoading = true
        loadError = nil
        entryLemmasByID = [:]
        onLoadedInscription?(idOrSignum, nil)
        guard let engine = appState.engine else {
            loadError = "Dictionary engine is unavailable."
            onLoadedInscription?(idOrSignum, nil)
            isLoading = false
            return
        }
        do {
            let loaded = try await engine.inscription(idOrSignum)
            inscription = loaded
            let displayTitle = loaded.object.findPlace.place.flatMap { place in
                if let obj = loaded.object.objectTypeEn {
                    return "\(place) \(obj)"
                }
                return place
            } ?? loaded.object.objectTypeEn ?? loaded.signum
            onLoadedInscription?(displayTitle, loaded.runes)
            if let index = appState.wordIndex {
                var map: [String: String] = [:]
                for entry in index.entries {
                    map[entry.id] = entry.lemma
                }
                entryLemmasByID = map
            }
        } catch {
            onLoadedInscription?(idOrSignum, nil)
            loadError = "Could not open this inscription."
        }
        isLoading = false
    }
}
