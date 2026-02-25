import SwiftUI

struct AccessibilitySettingsView: View {
    @EnvironmentObject var audioManager: AudioManager
    @EnvironmentObject var hapticsManager: HapticsManager
    @Environment(\.dismiss) private var dismiss

    @AppStorage(AppSettingsKeys.voiceGuidanceEnabled) private var voiceGuidanceEnabled = true
    @AppStorage(AppSettingsKeys.soundEffectsEnabled) private var soundEffectsEnabled = true
    @AppStorage(AppSettingsKeys.hapticsEnabled) private var hapticsEnabled = true
    @AppStorage(AppSettingsKeys.reduceMotionEnabled) private var reduceMotionEnabled = false
    @AppStorage(AppSettingsKeys.largerControlsEnabled) private var largerControlsEnabled = false
    @AppStorage(AppSettingsKeys.uiScaleMode) private var uiScaleModeRawValue = UIScaleMode.normal.rawValue
    @AppStorage(AppSettingsKeys.preferredLanguage) private var preferredLanguageCode = AppLanguage.english.rawValue
    @AppStorage(AppSettingsKeys.highContrastEnabled) private var highContrastEnabled = false

    private var uiScaleMode: UIScaleMode { UIScaleMode(rawValue: uiScaleModeRawValue) ?? .normal }
    private var preferredLanguage: AppLanguage { AppLanguage(rawValue: preferredLanguageCode) ?? .english }

    var body: some View {
        NavigationStack {
            Form {
                Section("Accessibility") {
                    Toggle("Voice Guidance", isOn: $voiceGuidanceEnabled)
                    Toggle("Sound Effects", isOn: $soundEffectsEnabled)
                    Toggle("Haptic Feedback", isOn: $hapticsEnabled)
                    Toggle("Reduce Motion", isOn: $reduceMotionEnabled)
                    Toggle("High Contrast Mode", isOn: $highContrastEnabled)
                }

                Section("UI Size") {
                    Picker("UI Size", selection: $uiScaleModeRawValue) {
                        ForEach(UIScaleMode.allCases) { mode in
                            Text(LocalizedStringKey(mode.title)).tag(mode.rawValue)
                        }
                    }
                    Text(LocalizedStringKey(uiScaleMode.description))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section("Language") {
                    Picker("Language", selection: $preferredLanguageCode) {
                        ForEach(AppLanguage.allCases) { language in
                            Text(language.displayName).tag(language.rawValue)
                        }
                    }
                    Text(AppLocalizer.format("Current language: %@", preferredLanguage.displayName))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section("Test") {
                    Button("Test Voice") {
                        let announcement = AppLocalizer.text("Voice guidance is on")
                        audioManager.speak(announcement)
                    }
                    .foregroundStyle(.black)
                    .disabled(!voiceGuidanceEnabled)

                    Button("Test Haptic") {
                        hapticsManager.successTap()
                    }
                    .foregroundStyle(.black)
                    .disabled(!hapticsEnabled)
                }

                Section {
                    Text("Changes are saved automatically and applied immediately.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Accessibility Settings")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                synchronizeScaleSettings()
            }
            .onValueChange(of: uiScaleModeRawValue) { _ in
                synchronizeScaleSettings()
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
    }

    private func synchronizeScaleSettings() {
        if uiScaleMode == .normal, largerControlsEnabled {
            uiScaleModeRawValue = UIScaleMode.large.rawValue
        }

        let shouldEnableLegacyToggle = uiScaleMode.usesExpandedLayout
        if largerControlsEnabled != shouldEnableLegacyToggle {
            largerControlsEnabled = shouldEnableLegacyToggle
        }
    }
}
