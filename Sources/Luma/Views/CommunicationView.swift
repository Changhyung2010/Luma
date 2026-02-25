import SwiftUI
import NaturalLanguage
#if canImport(TipKit)
import TipKit
#endif

struct CommunicationView: View {
    @EnvironmentObject var audioManager: AudioManager
    @EnvironmentObject var hapticsManager: HapticsManager
    @Environment(\.appTheme) private var appTheme
    @Environment(\.dismiss) var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(AppSettingsKeys.highContrastEnabled) private var highContrastEnabled = false
    @AppStorage(AppSettingsKeys.reduceMotionEnabled) private var reduceMotionEnabled = false
    @AppStorage(AppSettingsKeys.largerControlsEnabled) private var largerControlsEnabled = false

    @State private var selectedCategory: CommunicationCategory = .needs
    @State private var assembledSentence: [CommunicationSymbol] = []
    @State private var audioCheckStatus: String?
    
    private var shouldReduceMotion: Bool { reduceMotion || reduceMotionEnabled }

    private var filteredSymbols: [CommunicationSymbol] {
        CommunicationSymbolLibrary.symbols.filter { $0.category == selectedCategory }
    }
    
    private var cardStyle: AnyShapeStyle {
        if highContrastEnabled {
            return AnyShapeStyle(Color(.systemBackground))
        }
        return AnyShapeStyle(.ultraThinMaterial)
    }

    private var borderColor: Color {
        highContrastEnabled ? Color(.separator).opacity(0.6) : appTheme.separatorColor
    }

    private var selectedCategoryColor: Color {
        highContrastEnabled ? .primary : appTheme.accentColor
    }
    
    private var wordCount: Int {
        let text = assembledSentence.map { $0.localizedLabel }.joined(separator: " ")
        let tagger = NLTagger(tagSchemes: [.tokenType])
        tagger.string = text
        var count = 0
        tagger.enumerateTags(in: text.startIndex..<text.endIndex, unit: .word, scheme: .tokenType, options: []) { _, _ in
            count += 1
            return true
        }
        return count
    }
    
    
    var body: some View {
        // symbols should be big enough for fingers... 
        // wait I hope these colors dont clash
        ZStack {
            (highContrastEnabled ? Color(.systemBackground) : appTheme.groupedBackground)
                .ignoresSafeArea()
            
            VStack(spacing: 20) {
                if #available(iOS 17.0, *) {
                    TipView(CommunicationTip())
                        .padding(.horizontal)
                }

                VStack(spacing: 12) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            if assembledSentence.isEmpty {
                                Text("Tap symbols to build a sentence")
                                    .foregroundColor(.secondary)
                                    .italic()
                                    .padding(.leading)
                            } else {
                                ForEach(assembledSentence) { symbol in
                                    VStack(spacing: 4) {
                                        Text(symbol.emoji)
                                            .font(.title)
                                        Text(LocalizedStringKey(symbol.label))
                                            .font(.caption.bold())
                                    }
                                    .padding(12)
                                    .background(cardStyle)
                                    .clipShape(RoundedRectangle(cornerRadius: 16))
                                    .accessibilityLabel(symbol.localizedLabel)
                                }
                            }
                        }
                        .padding()
                    }
                    .frame(height: largerControlsEnabled ? 144 : 120)
                    .background(cardStyle)
                    .clipShape(RoundedRectangle(cornerRadius: 24))
                    .overlay(
                        RoundedRectangle(cornerRadius: 24)
                            .stroke(borderColor, lineWidth: 1)
                    )
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(assembledSentence.isEmpty
                        ? AppLocalizer.text("Sentence builder, empty. Tap symbols below to add words.")
                        : AppLocalizer.format(
                            "Assembled sentence: %@",
                            assembledSentence.map { $0.localizedLabel }.joined(separator: ", ")
                        ))
                    
                    HStack(spacing: 16) {
                        Button {
                            speakSentence()
                        } label: {
                            Label("Speak", systemImage: "speaker.wave.2.fill")
                                .font(largerControlsEnabled ? .title3.bold() : .headline)
                                .frame(maxWidth: .infinity, minHeight: largerControlsEnabled ? 60 : 48)
                                .padding(.vertical, largerControlsEnabled ? 6 : 0)
                                .background(assembledSentence.isEmpty ? Color.gray : appTheme.accentColor)
                                .foregroundColor(.white)
                                .clipShape(RoundedRectangle(cornerRadius: 16))
                        }
                        .disabled(assembledSentence.isEmpty)
                        .accessibilityHint("Speaks the assembled sentence aloud")

                        Button {
                            withAnimation(shouldReduceMotion ? nil : .easeOut(duration: 0.2)) {
                                assembledSentence.removeAll()
                            }
                            hapticsManager.lightTap()
                        } label: {
                            Image(systemName: "trash")
                                .font(largerControlsEnabled ? .title2 : .title3)
                                .padding(largerControlsEnabled ? 20 : 16)
                                .background(cardStyle)
                                .clipShape(RoundedRectangle(cornerRadius: 16))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16)
                                        .stroke(borderColor, lineWidth: 1)
                                )
                        }
                        .accessibilityLabel("Clear all symbols")
                        .accessibilityHint("Removes everything from the sentence")
                    }

                    Button {
                        testAudio()
                    } label: {
                        Label("Test Audio", systemImage: "waveform.and.mic")
                            .font(largerControlsEnabled ? .title3.bold() : .headline)
                            .frame(maxWidth: .infinity, minHeight: largerControlsEnabled ? 60 : 48)
                            .padding(.vertical, largerControlsEnabled ? 6 : 0)
                            .background(appTheme.accentColor)
                            .foregroundColor(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                    }
                    .accessibilityHint("Speaks a short sample so you can confirm AAC audio works")

                    if let audioCheckStatus {
                        Label(audioCheckStatus, systemImage: "checkmark.circle.fill")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(appTheme.accentColor)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(.horizontal)
                
                HStack(spacing: 8) {
                    ForEach(CommunicationCategory.allCases, id: \.self) { category in
                        Button {
                            selectedCategory = category
                            hapticsManager.lightTap()
                        } label: {
                            VStack(spacing: 4) {
                                Image(systemName: category.icon)
                                    .font(largerControlsEnabled ? .headline : .subheadline)
                                Text(category.title)
                                    .font(largerControlsEnabled ? .caption.bold() : .caption2.bold())
                            }
                            .frame(minHeight: largerControlsEnabled ? 64 : 52)
                            .padding(.vertical, 8)
                            .frame(maxWidth: .infinity)
                            .background(
                                selectedCategory == category
                                ? AnyShapeStyle(selectedCategoryColor)
                                : cardStyle
                            )
                            .foregroundColor(selectedCategory == category
                                ? (highContrastEnabled ? Color(UIColor.systemBackground) : .white)
                                : .primary)
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                            .overlay(
                                RoundedRectangle(cornerRadius: 16)
                                    .stroke(borderColor, lineWidth: 1)
                            )
                        }
                        .accessibilityLabel(category.title)
                        .accessibilityHint(AppLocalizer.format("Show %@ symbols", category.title))
                        .accessibilityAddTraits(selectedCategory == category ? [.isSelected] : [])
                    }
                }
                .padding(.horizontal)
                
                ScrollView {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 16), count: 3), spacing: 16) {
                        ForEach(filteredSymbols) { symbol in
                            Button {
                                addSymbol(symbol)
                            } label: {
                                VStack(spacing: 8) {
                                    Text(symbol.emoji)
                                        .font(.system(size: largerControlsEnabled ? 46 : 40))
                                    Text(LocalizedStringKey(symbol.label))
                                        .font(largerControlsEnabled ? .title3.bold() : .headline)
                                }
                                .frame(maxWidth: .infinity, minHeight: largerControlsEnabled ? 144 : 120)
                                .background(cardStyle)
                                .clipShape(RoundedRectangle(cornerRadius: 24))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 24)
                                        .stroke(borderColor, lineWidth: 1)
                                )
                                .shadow(color: .black.opacity(0.05), radius: 6, y: 2)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(
                                AppLocalizer.format(
                                    "%@, double tap to add to sentence",
                                    symbol.localizedLabel
                                )
                            )
                        }
                    }
                    .padding()
                }
                
                Button {
                    backspace()
                } label: {
                    Label("Backspace", systemImage: "delete.left")
                        .font(largerControlsEnabled ? .headline : .body)
                        .frame(maxWidth: .infinity, minHeight: largerControlsEnabled ? 60 : 48)
                        .padding(.vertical, largerControlsEnabled ? 6 : 0)
                        .background(cardStyle)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16)
                                .stroke(borderColor, lineWidth: 1)
                        )
                }
                .disabled(assembledSentence.isEmpty)
                .padding(.horizontal)
                .padding(.bottom, 20)
            }
            .centeredContentWidth()
        }
        .navigationTitle("Communication")
        .navigationBarTitleDisplayMode(.inline)
    }
    
    private func addSymbol(_ symbol: CommunicationSymbol) {
        assembledSentence.append(symbol)
        hapticsManager.lightTap()
        audioManager.speakAAC(symbol.localizedLabel)
    }
    
    private func backspace() {
        guard !assembledSentence.isEmpty else { return }
        assembledSentence.removeLast()
        hapticsManager.lightTap()
    }
    
    private func speakSentence() {
        let textToSpeak = assembledSentence.map { $0.localizedLabel }.joined(separator: " ")
        audioManager.speakAAC(textToSpeak)
        hapticsManager.successTap()
    }

    private func testAudio() {
        audioManager.runAACTest()
        audioCheckStatus = AppLocalizer.text("Audio test played. If you heard voice and tone, AAC sound is working.")
        hapticsManager.successTap()
    }
}
