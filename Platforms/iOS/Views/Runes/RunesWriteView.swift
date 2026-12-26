import SwiftUI
import UIKit
import Wurda
import WurdaDesign
import WurdaDesignUI

public struct RunesWriteView: View {
    @Bindable var appState: AppState

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var inputText = "hurną"
    @State private var result: WriteResult?
    @State private var attestations: [Attestation] = []
    @State private var errorMessage: String?
    @State private var copiedNotice = false
    @State private var workTask: Task<Void, Never>?

    public init(appState: AppState) {
        self.appState = appState
    }

    private var trimmedInput: String {
        inputText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: WurdaSpace.s4) {
            VStack(alignment: .leading, spacing: WurdaSpace.s2) {
                TextField("\(AppConfig.current.languageName) word or name", text: $inputText)
                    .font(WurdaTypography.lemmaList)
                    .foregroundStyle(WurdaColor.textPrimary)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .onSubmit {
                        KeyboardDismissal.dismiss()
                        runWrite(immediate: true)
                    }
                    .padding(.horizontal, WurdaSpace.s3)
                    .frame(minHeight: WurdaLayout.minTouchTarget + 4)
                    .background(
                        RoundedRectangle(cornerRadius: WurdaRadius.control, style: .continuous)
                            .fill(WurdaColor.bgCard)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: WurdaRadius.control, style: .continuous)
                            .stroke(WurdaColor.textPrimary, lineWidth: 1.5)
                    )
                    .accessibilityLabel("\(AppConfig.current.languageName) word or name")

                Text("Type a \(AppConfig.current.languageName) word or name. English is not turned into runes.")
                    .font(WurdaTypography.small)
                    .foregroundStyle(WurdaColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let errorMessage {
                Text(errorMessage)
                    .font(WurdaTypography.body)
                    .foregroundStyle(WurdaColor.accent)
            } else if let result {
                RunePanel(
                    runes: result.text,
                    transliteration: result.transliteration,
                    scriptName: AppConfig.current.scriptName,
                    status: AppFormatting.attestationStatus(for: result.label)
                )

                HStack(spacing: WurdaSpace.s3) {
                    Button {
                        UIPasteboard.general.string = result.text
                        copiedNotice = true
                    } label: {
                        Text(copiedNotice ? "Copied" : "Copy runes")
                            .font(WurdaTypography.bodySemibold)
                            .foregroundStyle(WurdaColor.onAccent)
                            .padding(.horizontal, WurdaSpace.s4)
                            .frame(minHeight: WurdaLayout.minTouchTarget)
                            .background(
                                RoundedRectangle(cornerRadius: WurdaRadius.control, style: .continuous)
                                    .fill(WurdaColor.accent)
                            )
                    }
                    .buttonStyle(.plain)
                    .wurdaPointerHover()

                    if let rendered = renderShareImage(result) {
                        ShareLink(
                            item: rendered,
                            preview: SharePreview(result.transliteration, image: rendered)
                        ) {
                            Text("Share image")
                                .font(WurdaTypography.bodySemibold)
                                .foregroundStyle(WurdaColor.textPrimary)
                                .padding(.horizontal, WurdaSpace.s4)
                                .frame(minHeight: WurdaLayout.minTouchTarget)
                                .background(
                                    RoundedRectangle(cornerRadius: WurdaRadius.control, style: .continuous)
                                        .fill(WurdaColor.bgCard)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: WurdaRadius.control, style: .continuous)
                                        .stroke(WurdaColor.border, lineWidth: 1)
                                )
                        }
                        .wurdaPointerHover()
                    }
                }

                let useSideBySide = UIDevice.current.userInterfaceIdiom == .pad
                    && horizontalSizeClass == .regular
                    && !dynamicTypeSize.isAccessibilitySize
                    && attestations.first != nil

                if useSideBySide, let first = attestations.first {
                    HStack(alignment: .top, spacing: WurdaSpace.s4) {
                        whyRunesCard(result)
                            .frame(maxWidth: .infinity, alignment: .topLeading)
                        onRealObjectCard(first)
                            .frame(maxWidth: .infinity, alignment: .topLeading)
                    }
                } else {
                    whyRunesCard(result)

                    if let first = attestations.first {
                        onRealObjectCard(first)
                    }
                }
            }
        }
        .onAppear { runWrite() }
        .onChange(of: inputText) { _, _ in
            copiedNotice = false
            runWrite()
        }
    }

    private func whyRunesCard(_ result: WriteResult) -> some View {
        SectionCard(title: "Why these runes") {
            VStack(alignment: .leading, spacing: WurdaSpace.s2) {
                let notes = AppFormatting.formatRuneNotes(from: result)
                ForEach(Array(notes.enumerated()), id: \.offset) { _, note in
                    Text(note)
                        .font(WurdaTypography.body)
                        .foregroundStyle(WurdaColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if !result.warnings.isEmpty {
                    ForEach(Array(result.warnings.enumerated()), id: \.offset) { _, warning in
                        Text(warning.message)
                            .font(WurdaTypography.small)
                            .foregroundStyle(WurdaColor.accent)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                Text(AppConfig.current.orthographyNote)
                    .font(WurdaTypography.small)
                    .foregroundStyle(WurdaColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func onRealObjectCard(_ first: Attestation) -> some View {
        NavigationLink(value: InscriptionRoute(idOrSignum: first.inscriptionId)) {
            SectionCard(title: "On a real object") {
                VStack(alignment: .leading, spacing: WurdaSpace.s2) {
                    let form = AppFormatting.cleanAttestationForm(first)
                    let label = first.kind == .compound ? "in \(form)" : form
                    Text("\(first.objectTypeEn ?? "Inscription") (\(first.signum)) spells this word \(label).")
                        .font(WurdaTypography.body)
                        .foregroundStyle(WurdaColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    if let runes = first.runes, !runes.isEmpty {
                        Text(runes)
                            .wurdaRunicFont(baseSize: WurdaFontMetrics.bodySize, relativeTo: .body)
                            .foregroundStyle(WurdaColor.textPrimary)
                    }
                    Text(AppFormatting.rundataCredit)
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.textMuted)
                }
            }
        }
        .buttonStyle(.plain)
        .wurdaPointerHover()
    }

    private func runWrite(immediate: Bool = false) {
        workTask?.cancel()
        let query = trimmedInput
        guard !query.isEmpty else {
            result = nil
            attestations = []
            errorMessage = nil
            return
        }
        guard let engine = appState.engine else { return }

        workTask = Task {
            if !immediate {
                try? await Task.sleep(for: .milliseconds(100))
            }
            guard !Task.isCancelled else { return }
            do {
                let writeRes = try await engine.write(WriteRequest(
                    textOrId: query,
                    pairing: "gem-pro.elder-futhark",
                    separator: .space,
                    direction: nil,
                    maxAlternatives: 3,
                    trace: true
                ))
                guard !Task.isCancelled else { return }
                result = writeRes
                errorMessage = nil

                let attRes = try? await engine.attestations(query)
                guard !Task.isCancelled else { return }
                attestations = attRes?.attestations ?? []
            } catch {
                guard !Task.isCancelled else { return }
                result = nil
                attestations = []
                errorMessage = "Could not turn this text into \(AppConfig.current.scriptName) runes. Enter a \(AppConfig.current.languageName) word or name."
            }
        }
    }

    @MainActor
    private func renderShareImage(_ writeResult: WriteResult) -> Image? {
        let card = VStack(alignment: .leading, spacing: 12) {
            Text(writeResult.text)
                .font(.custom(WurdaFonts.notoSansRunic.postScriptName, size: 42))
                .foregroundStyle(Color(red: 0.96, green: 0.95, blue: 0.92))
            Text(writeResult.transliteration)
                .font(.custom(WurdaFonts.sourceSerifRegular.postScriptName, size: 22))
                .foregroundStyle(Color(red: 0.78, green: 0.75, blue: 0.70))
            Text("\(writeResult.label.kind.rawValue) \u{00B7} \(AppConfig.current.scriptName)")
                .font(.custom(WurdaFonts.interSemiBold.postScriptName, size: 14))
                .foregroundStyle(Color(red: 0.78, green: 0.75, blue: 0.70))
        }
        .padding(32)
        .frame(width: 600, alignment: .leading)
        .background(Color(red: 0.11, green: 0.10, blue: 0.09))

        let renderer = ImageRenderer(content: card)
        renderer.scale = 2.0
        guard let uiImage = renderer.uiImage else { return nil }
        return Image(uiImage: uiImage)
    }
}
