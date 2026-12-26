import Foundation
import CryptoKit

enum PlayMode: Int, CaseIterable {
    case discovery, alphabet, numbers, shapes, animals, colors, name, findAnimal, findShape, musician, balloons, calm, counting
    var title: String {
        ["Discovery", "Alphabet", "Numbers", "Shapes & friends", "Animals", "Colors", "My name", "Find the animal", "Find the color & shape", "Little musician", "Balloon pop", "Calm mode", "Counting"][rawValue]
    }
    var isMiniGame: Bool { [.findAnimal,.findShape,.musician,.balloons,.counting].contains(self) }
    var instructions: String? {
        switch self {
        case .findAnimal: return "Match the animal using the mouse or keys 1–3. No penalty for mistakes."
        case .findShape: return "Match both the color and shape using the mouse or keys 1–3."
        case .musician: return "Play the on-screen piano or press any key to make a note."
        case .balloons: return "Click a floating balloon or press any key to pop one."
        case .calm: return "Gentle motion, soft colors, fewer effects and quieter sound."
        case .counting: return "Each press adds an object. Count from one to ten, then start again."
        default: return nil
        }
    }
}
enum SoundTheme: Int, CaseIterable {
    case bells, piano, xylophone, animals
    var title: String { ["Bells", "Piano", "Xylophone", "Animal calls"][rawValue] }
}

struct Animal {
    let glyph: String
    let name: String
    let call: Int
}
let animals = [
    Animal(glyph:"🐱",name:"Cat",call:0), Animal(glyph:"🐶",name:"Dog",call:1),
    Animal(glyph:"🐮",name:"Cow",call:2), Animal(glyph:"🐦",name:"Bird",call:3),
    Animal(glyph:"🐸",name:"Frog",call:4), Animal(glyph:"🦆",name:"Duck",call:5)
]
struct LearningColor {
    let name: String
    let hex: Int
}
let learningColors = [
    LearningColor(name:"Red",hex:0xe53a46), LearningColor(name:"Orange",hex:0xf78630),
    LearningColor(name:"Yellow",hex:0xffd747), LearningColor(name:"Green",hex:0x2eab65),
    LearningColor(name:"Blue",hex:0x398af0), LearningColor(name:"Purple",hex:0x995ee3),
    LearningColor(name:"Pink",hex:0xf66ba8), LearningColor(name:"Brown",hex:0x966244)
]
struct PlayItem {
    let glyph: String
    var pronunciation: String? = nil
    var hue: Int? = nil
    var animal: Animal? = nil
    var caption: String? = nil
}
let alphabet = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ").map(String.init)
func letterSound(_ letter: String) -> String {
    let sounds = ["ay","bee","see","dee","ee","eff","jee","aitch","eye","jay","kay","el","em","en","oh","pee","cue","ar","ess","tee","you","vee","double you","ex","why","zee"]
    return alphabet.firstIndex(of:letter).map { sounds[$0] } ?? letter
}
func nameLetters(_ name: String) -> [String] {
    Array(name.uppercased().filter(\.isLetter).prefix(32)).map(String.init)
}

func playItem(mode: PlayMode, code: Int, world: World, name: String, count: Int, friend: String? = nil, language: LearningLanguage = .english) -> PlayItem {
    let mapped = keyNames[code]
    switch mode {
    case .discovery:
        let localized = language.keyboardLetter(code) ?? mapped.flatMap { Int($0).map(language.numberGlyph) }
        let other = mapped.flatMap { alphabet.contains($0) ? nil : $0 }
        return PlayItem(glyph:friend ?? localized ?? other ?? world.friends.randomElement()!)
    case .alphabet:
        let letter = language.keyboardLetter(code) ?? language.alphabet.randomElement()!
        return PlayItem(glyph:letter,pronunciation:language.letterSpeech(letter))
    case .numbers:
        let number = mapped.flatMap(Int.init) ?? Int.random(in:0...9)
        return PlayItem(glyph:language.numberGlyph(number),pronunciation:language.numberSpeech(number))
    case .shapes: return PlayItem(glyph:friend ?? world.friends.randomElement()!)
    case .animals:
        let animal = animals.first { $0.glyph == friend } ?? animals.randomElement()!
        return PlayItem(glyph:animal.glyph,pronunciation:language.animalName(animal),animal:animal,caption:language.animalName(animal))
    case .colors:
        let color = learningColors[Int.random(in:0..<learningColors.count)]
        return PlayItem(glyph:"●",pronunciation:language.colorName(color),hue:color.hex,caption:language.colorName(color))
    case .calm: return PlayItem(glyph:["☁️","✦","🌙","♡","✧"].randomElement()!,hue:[0x7898b9,0x9b94bb,0x78b6af].randomElement()!)
    case .findAnimal,.findShape,.musician,.balloons,.counting: return PlayItem(glyph:"✦") // Dedicated activity board handles input.
    case .name:
        let letters = language.nicknameLetters(name)
        let letter = letters.isEmpty ? language.alphabet.randomElement()! : letters[max(0,count) % letters.count]
        return PlayItem(glyph:letter,pronunciation:language.letterSpeech(letter))
    }
}

func nextWorldIndex(excluding previous: Int, choice: Int = Int.random(in:0..<Int.max)) -> Int {
    guard worlds.count > 1 else { return 0 }
    let choices = worlds.indices.filter { $0 != previous }
    return choices[choice % choices.count]
}

// A local convenience PIN, not an authentication/security boundary.
enum ParentPIN {
    static func valid(_ value: String) -> Bool {
        value.count == 4 && value.allSatisfy { $0.isASCII && $0.isNumber }
    }
    static func make(_ value: String) -> String? {
        guard valid(value) else { return nil }
        let salt = UUID().uuidString
        return salt + ":" + digest(value, salt:salt)
    }
    static func matches(_ value: String, stored: String) -> Bool {
        let fields = stored.split(separator:":",omittingEmptySubsequences:false)
        guard valid(value), fields.count == 2 else { return false }
        return digest(value,salt:String(fields[0])) == String(fields[1])
    }
    private static func digest(_ value: String, salt: String) -> String {
        SHA256.hash(data:Data((salt+value).utf8)).map { String(format:"%02x",$0) }.joined()
    }
}

struct PINEntry {
    var value = ""
    var failed = false
    mutating func press(_ digit: String, stored: String) -> Bool {
        guard digit.count == 1, digit.allSatisfy({ $0.isASCII && $0.isNumber }) else { return false }
        failed = false
        value += digit
        guard value.count == 4 else { return false }
        if ParentPIN.matches(value,stored:stored) { value = ""; return true }
        value = ""; failed = true
        return false
    }
}
