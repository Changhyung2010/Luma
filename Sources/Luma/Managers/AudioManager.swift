import Foundation
import AVFoundation

class AudioManager: ObservableObject {
    private let synthesizer = AVSpeechSynthesizer()
    private let audioEngine = AVAudioEngine()
    private let mixer = AVAudioMixerNode()

    private var voiceGuidanceEnabled: Bool {
        if UserDefaults.standard.object(forKey: AppSettingsKeys.voiceGuidanceEnabled) == nil {
            return true
        }
        return UserDefaults.standard.bool(forKey: AppSettingsKeys.voiceGuidanceEnabled)
    }

    private var soundEffectsEnabled: Bool {
        if UserDefaults.standard.object(forKey: AppSettingsKeys.soundEffectsEnabled) == nil {
            return true
        }
        return UserDefaults.standard.bool(forKey: AppSettingsKeys.soundEffectsEnabled)
    }

    private var preferredLanguage: AppLanguage {
        guard
            let rawValue = UserDefaults.standard.string(forKey: AppSettingsKeys.preferredLanguage),
            let language = AppLanguage(rawValue: rawValue)
        else {
            return .english
        }
        return language
    }
    
    init() {
        UserDefaults.standard.register(defaults: [
            AppSettingsKeys.voiceGuidanceEnabled: true,
            AppSettingsKeys.soundEffectsEnabled: true,
            AppSettingsKeys.hapticsEnabled: true,
            AppSettingsKeys.reduceMotionEnabled: false,
            AppSettingsKeys.largerControlsEnabled: false,
            AppSettingsKeys.uiScaleMode: UIScaleMode.normal.rawValue,
            AppSettingsKeys.preferredLanguage: AppLanguage.english.rawValue,
            AppSettingsKeys.highContrastEnabled: false,
            AppSettingsKeys.simplifiedModeEnabled: false,
            AppSettingsKeys.appTheme: AppTheme.modern.rawValue,
            AppSettingsKeys.adaptiveTimeWindowBonusSeconds: 0,
            AppSettingsKeys.adaptiveSessionExerciseCount: 5
        ])
        configureAudioSession()
        setupAudioEngine()
    }

    private func configureAudioSession() {
        let session = AVAudioSession.sharedInstance()

        do {
            try session.setCategory(.playback, mode: .spokenAudio, options: [.mixWithOthers, .duckOthers])
            try session.setActive(true)
        } catch {
            print("Audio session configuration failed: \(error)")
        }
    }
    
    private func setupAudioEngine() {
        // routing through a mixer node so tones dont cut each other off
        audioEngine.attach(mixer)
        audioEngine.connect(mixer, to: audioEngine.mainMixerNode, format: nil)
        
        do {
            try audioEngine.start()
        } catch {
            print("Audio Engine failed to start: \(error)")
        }
    }
    
    func speak(_ text: String) {
        guard voiceGuidanceEnabled else { return }
        speakText(text)
    }

    func speakAAC(_ text: String) {
        speakText(text)
    }

    private func speakText(_ text: String) {
        let trimmedText = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedText.isEmpty else { return }

        let utterance = AVSpeechUtterance(string: trimmedText)
        utterance.rate = 0.45
        utterance.pitchMultiplier = 1.0
        let speechLanguage = preferredLanguage.speechLocaleIdentifier
        utterance.voice = AVSpeechSynthesisVoice(language: speechLanguage)
            ?? AVSpeechSynthesisVoice(language: AppLanguage.english.speechLocaleIdentifier)

        synthesizer.speak(utterance)
    }
    
    func stopSpeaking() {
        synthesizer.stopSpeaking(at: .immediate)
    }
    
    private func playTone(frequency: Float, duration: Double) {
        guard soundEffectsEnabled else { return }

        let sampleRate = Float(audioEngine.mainMixerNode.outputFormat(forBus: 0).sampleRate)
        let frameCount = AVAudioFrameCount(duration * Double(sampleRate))
        
        guard let format = AVAudioFormat(standardFormatWithSampleRate: Double(sampleRate), channels: 1),
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount) else { return }
        
        buffer.frameLength = frameCount
        let channels = buffer.floatChannelData?[0]
        
        for i in 0..<Int(frameCount) {
            let time = Float(i) / sampleRate
            channels?[i] = sin(2.0 * .pi * frequency * time)
        }
        
        let player = AVAudioPlayerNode()
        audioEngine.attach(player)
        audioEngine.connect(player, to: mixer, format: format)
        
        player.play()
        player.scheduleBuffer(buffer, at: nil, options: .interrupts) {
            DispatchQueue.main.async {
                self.audioEngine.detach(player)
            }
        }
    }
    
    func playCorrectSound() {
        playTone(frequency: 523.25, duration: 0.3) // C5
    }
    
    func playEncouragementSound() {
        playTone(frequency: 659.25, duration: 0.3) // E5
    }
    
    func playCompletionSound() {
        guard soundEffectsEnabled else { return }

        // Ascending chime: C5, E5, G5
        let tones: [(Float, Double)] = [(523.25, 0.2), (659.25, 0.2), (784.00, 0.4)]
        var delay = 0.0
        for tone in tones {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                self.playTone(frequency: tone.0, duration: tone.1)
            }
            delay += tone.1
        }
    }

    func runAACTest() {
        playCorrectSound()
        speakAAC(AppLocalizer.text("AAC audio test. If you can hear this, audio is working."))
    }
}
