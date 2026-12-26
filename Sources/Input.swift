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

final class Chimes {
    private let engine = AVAudioEngine()
    private var players = [AVAudioPlayerNode]()
    private var notes = [AVAudioPCMBuffer]()
    private var next = 0
    var volume: Float {
        get { engine.mainMixerNode.outputVolume }
        set { engine.mainMixerNode.outputVolume = newValue }
    }
    init() {
        let format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1)!
        for _ in 0..<8 {
            let player = AVAudioPlayerNode()
            engine.attach(player)
            engine.connect(player, to: engine.mainMixerNode, format: format)
            players.append(player)
        }
        for step in [0,2,4,7,9,12,14,16,19,21] {
            let note = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 22050)!
            note.frameLength = note.frameCapacity
            let hz = 261.63 * pow(2, Double(step)/12)
            for i in 0..<Int(note.frameLength) {
                let t = Double(i)/44100
                let phase = 2 * Double.pi * hz * t
                let envelope = min(1,t*200) * exp(-10*t) * min(1,(0.5-t)*50)
                note.floatChannelData![0][i] = Float(0.085 * envelope * (sin(phase)+0.22*sin(phase*2)))
            }
            notes.append(note)
        }
    }
    func play(_ key: Int) {
        if !engine.isRunning { try? engine.start() }
        guard engine.isRunning else { return }
        let player = players[next]
        next = (next+1)%players.count
        player.scheduleBuffer(notes[key%notes.count], at:nil, options:.interrupts)
        if !player.isPlaying { player.play() }
    }
    func stop() { players.forEach { $0.stop() }; engine.stop() }
}
