import Cocoa
import AVFoundation

let special = CGEventType(rawValue: 14)!
let captured: [CGEventType] = [.keyDown, .keyUp, .flagsChanged, special]
let keyNames: [Int:String] = [
    0:"A",1:"S",2:"D",3:"F",4:"H",5:"G",6:"Z",7:"X",8:"C",9:"V",11:"B",
    12:"Q",13:"W",14:"E",15:"R",16:"Y",17:"T",18:"1",19:"2",20:"3",21:"4",
    22:"6",23:"5",25:"9",26:"7",28:"8",29:"0",31:"O",32:"U",34:"I",35:"P",
    37:"L",38:"J",40:"K",45:"N",46:"M",123:"←",124:"→",125:"↓",126:"↑",
    82:"0",83:"1",84:"2",85:"3",86:"4",87:"5",88:"6",89:"7",91:"8",92:"9"
]

final class Keyboard {
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    var onPress: (Int)->Void = { _ in }
    var onFailure: ()->Void = {}
    var active: Bool { tap.map { CGEvent.tapIsEnabled(tap: $0) } ?? false }

    func start() -> Bool {
        let mask = captured.reduce(CGEventMask(0)) { $0 | (1 << $1.rawValue) }
        guard let port = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap,
            options: .defaultTap, eventsOfInterest: mask, callback: { _, type, event, context in
                let input = Unmanaged<Keyboard>.fromOpaque(context!).takeUnretainedValue()
                if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                    DispatchQueue.main.async { input.onFailure() }
                    return nil
                }
                if type == special {
                    // Only consume media key messages, leaving unrelated system events alone.
                    guard let e = NSEvent(cgEvent: event), e.subtype.rawValue == 8 else {
                        return Unmanaged.passUnretained(event)
                    }
                    if (e.data1 >> 8) & 255 == 10 { input.onPress(256 + (e.data1 >> 16)) }
                } else if type != .keyUp {
                    input.onPress(Int(event.getIntegerValueField(.keyboardEventKeycode)))
                }
                return nil
            }, userInfo: Unmanaged.passUnretained(self).toOpaque()) else { return false }
        tap = port
        source = CFMachPortCreateRunLoopSource(nil, port, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)
        return active
    }

    func stop() {
        if let tap {
            CGEvent.tapEnable(tap: tap, enable: false)
            CFMachPortInvalidate(tap)
        }
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        source = nil
        tap = nil
    }
}

struct Hold {
    var start: Double?
    mutating func progress(now: Double, inside: Bool, pressed: Bool) -> Double {
        guard inside && pressed, let start else { self.start = nil; return 0 }
        return min(1, (now-start)/2)
    }
}

final class LearningVoice {
    private let synth = AVSpeechSynthesizer()
    private static let voices = AVSpeechSynthesisVoice.speechVoices()
    private var language: LearningLanguage = .english
    private var selectedVoice: AVSpeechSynthesisVoice?
    private var usesCroatianFallback = false
    private static func select(_ language: LearningLanguage, allowCroatian: Bool) -> (AVSpeechSynthesisVoice?, Bool) {
        let matches = voices.filter { $0.language.lowercased().split(separator:"-").first.map(String.init) == language.voicePrefix }
        let preferred = language == .english ? "en-US" : (language == .arabic ? "ar-001" : language.rawValue)
        if let voice = matches.first(where:{ $0.language.lowercased() == preferred.lowercased() }) ?? matches.first { return (voice,false) }
        if language.isSerbian && allowCroatian, let voice = voices.first(where:{ $0.language.lowercased().hasPrefix("hr-") }) { return (voice,true) }
        return (nil,false)
    }
    static func status(_ language: LearningLanguage, allowCroatian: Bool) -> String {
        let (voice,fallback) = select(language,allowCroatian:allowCroatian)
        guard let voice else { return "No matching macOS voice installed. Visual learning still works." }
        return fallback ? "No Serbian voice installed. Croatian pronunciation fallback: \(voice.name)." : "macOS voice: \(voice.name)"
    }
    func configure(language: LearningLanguage, allowCroatian: Bool) {
        self.language = language
        (selectedVoice,usesCroatianFallback) = Self.select(language,allowCroatian:allowCroatian)
    }
    var available: Bool { selectedVoice != nil }
    func say(_ text:String,volume:Float) -> Bool {
        guard !synth.isSpeaking, volume > 0, let selectedVoice else { return false }
        let utterance = AVSpeechUtterance(string:language.speechText(text,usesCroatianFallback:usesCroatianFallback))
        utterance.voice = selectedVoice
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.85
        utterance.volume = volume * 0.65
        synth.speak(utterance)
        return true
    }
    func stop() { synth.stopSpeaking(at:.immediate) }
}

final class Chimes {
    private let engine = AVAudioEngine()
    private var players = [AVAudioPlayerNode]()
    private var banks = [[AVAudioPCMBuffer]]()
    private var next = 0
    var volume: Float {
        get { engine.mainMixerNode.outputVolume }
        set { engine.mainMixerNode.outputVolume = newValue }
    }
    init() {
        let format = AVAudioFormat(standardFormatWithSampleRate:44100,channels:1)!
        for _ in 0..<8 {
            let player = AVAudioPlayerNode()
            engine.attach(player)
            engine.connect(player,to:engine.mainMixerNode,format:format)
            players.append(player)
        }
        for theme in SoundTheme.allCases {
            let count = theme == .animals ? animals.count : 10
            var notes = [AVAudioPCMBuffer]()
            for index in 0..<count {
                let duration = theme == .animals ? 0.7 : 0.5
                let note = AVAudioPCMBuffer(pcmFormat:format,frameCapacity:AVAudioFrameCount(duration*44100))!
                note.frameLength = note.frameCapacity
                let step = [0,2,4,7,9,12,14,16,19,21][index]
                let hz = 261.63 * pow(2,Double(step)/12)
                var phase = 0.0
                for i in 0..<Int(note.frameLength) {
                    let t = Double(i)/44100
                    let attack = min(1,t*170), release = min(1,(duration-t)*60)
                    var sample = 0.0
                    switch theme {
                    case .bells:
                        phase += 2 * .pi * hz/44100
                        sample = exp(-8*t)*(sin(phase)+0.22*sin(2*phase)+0.1*sin(3.7*phase))
                    case .piano:
                        phase += 2 * .pi * hz/44100
                        sample = exp(-5*t)*(sin(phase)+0.25*exp(-6*t)*sin(2*phase)+0.12*exp(-10*t)*sin(3*phase))
                    case .xylophone:
                        phase += 2 * .pi * hz/44100
                        sample = exp(-14*t)*(sin(phase)+0.28*exp(-11*t)*sin(3.99*phase))
                    case .animals:
                        // Original stylized calls; no recorded audio or network dependencies.
                        let f: Double, envelope: Double
                        switch index {
                        case 0: f = 620 - 330*t/duration; envelope = sin(.pi*t/duration) // cat
                        case 1: f = 140 + 90*exp(-22*(t.truncatingRemainder(dividingBy:0.34))); envelope = exp(-24*(t.truncatingRemainder(dividingBy:0.34))) // dog
                        case 2: f = 120 + 25*sin(2 * .pi*t/duration); envelope = sin(.pi*t/duration) // cow
                        case 3: f = 1100 + 490*sin(2 * .pi*7*t); envelope = pow(max(0,sin(2 * .pi*7*t)),2) // bird
                        case 4: f = 105 + 33*sin(2 * .pi*26*t); envelope = pow(max(0,sin(2 * .pi*4*t)),2) // frog
                        default: f = 240 - 60*t/duration; envelope = exp(-18*(t.truncatingRemainder(dividingBy:0.24))) // duck
                        }
                        phase += 2 * .pi * f/44100
                        sample = envelope*(sin(phase)+0.35*sin(2*phase)+0.15*sin(3*phase))
                    }
                    note.floatChannelData![0][i] = Float(0.075 * attack * release * sample)
                }
                notes.append(note)
            }
            banks.append(notes)
        }
    }
    func prepare() { if !engine.isRunning { engine.prepare(); try? engine.start() } }
    func play(_ key:Int,theme:SoundTheme,animal:Int? = nil) {
        prepare()
        guard engine.isRunning else { return }
        let notes = banks[theme.rawValue]
        let index = max(0,animal ?? key) % notes.count
        let player = players[next]
        next = (next+1)%players.count
        player.scheduleBuffer(notes[index],at:nil,options:.interrupts)
        if !player.isPlaying { player.play() }
    }
    func stop() { players.forEach { $0.stop() }; engine.stop() }
}
