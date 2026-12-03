import AVFoundation
import Observation

/// Учебная озвучка (синтез речи iOS, арабский голос). Работает без интернета и с первого нажатия.
/// Для аятов Корана синтез не используется никогда — только записи чтецов.
@Observable
final class Speech: NSObject, AVSpeechSynthesizerDelegate {
    static let shared = Speech()

    private(set) var speakingText: String?
    @ObservationIgnored private let synth = AVSpeechSynthesizer()
    @ObservationIgnored var rate: Double = 0.8   // как на сайте: 1 = обычная скорость

    override init() {
        super.init()
        synth.delegate = self
    }

    /// Лучший доступный арабский голос (премиум → улучшенный → обычный).
    @ObservationIgnored lazy var voice: AVSpeechSynthesisVoice? = {
        let ar = AVSpeechSynthesisVoice.speechVoices().filter { $0.language.hasPrefix("ar") }
        let best = ar.max { a, b in
            if a.quality != b.quality { return a.quality.rawValue < b.quality.rawValue }
            return (a.language == "ar-SA" ? 1 : 0) < (b.language == "ar-SA" ? 1 : 0)
        }
        return best ?? AVSpeechSynthesisVoice(language: "ar-SA")
    }()
    var hasArabicVoice: Bool { voice != nil }

    func speak(_ text: String) {
        AudioSessionManager.activate()
        Recitation.shared.pauseForSpeech()
        if synth.isSpeaking { synth.stopSpeaking(at: .immediate) }
        let u = AVSpeechUtterance(string: text)
        u.voice = voice
        u.rate = Float(max(0.1, min(0.62, AVSpeechUtteranceDefaultSpeechRate * Float(rate))))
        u.preUtteranceDelay = 0
        speakingText = text
        synth.speak(u)
    }
    func toggle(_ text: String) {
        if speakingText == text && synth.isSpeaking { stop() } else { speak(text) }
    }
    func stop() {
        synth.stopSpeaking(at: .immediate)
        speakingText = nil
    }

    func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish u: AVSpeechUtterance) {
        if speakingText == u.speechString { speakingText = nil }
    }
    func speechSynthesizer(_ s: AVSpeechSynthesizer, didCancel u: AVSpeechUtterance) {
        if speakingText == u.speechString { speakingText = nil }
    }
}

enum AudioSessionManager {
    private static var active = false
    static func activate() {
        guard !active else { return }
        let s = AVAudioSession.sharedInstance()
        try? s.setCategory(.playback, mode: .spokenAudio, options: [])
        try? s.setActive(true)
        active = true
    }
    static func forRecording() {
        let s = AVAudioSession.sharedInstance()
        try? s.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetoothHFP])
        try? s.setActive(true)
        active = false
    }
}
