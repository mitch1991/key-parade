import Foundation

/// Language applies to the child's learning content. Parent settings remain
/// in English, and physical keyboard positions are used without retaining text.
enum LearningLanguage: String, CaseIterable {
    case english = "en", serbianLatin = "sr-Latn", serbianCyrillic = "sr-Cyrl", arabic = "ar"

    var title: String {
        switch self {
        case .english: return "English"
        case .serbianLatin: return "Srpski (latinica)"
        case .serbianCyrillic: return "Српски (ћирилица)"
        case .arabic: return "العربية"
        }
    }
    var isSerbian: Bool { self == .serbianLatin || self == .serbianCyrillic }
    var voicePrefix: String { isSerbian ? "sr" : rawValue }
    var alphabet: [String] {
        switch self {
        case .english: return Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ").map(String.init)
        case .serbianLatin: return ["A","B","C","Č","Ć","D","DŽ","Đ","E","F","G","H","I","J","K","L","LJ","M","N","NJ","O","P","R","S","Š","T","U","V","Z","Ž"]
        case .serbianCyrillic: return "А Б В Г Д Ђ Е Ж З И Ј К Л Љ М Н Њ О П Р С Т Ћ У Ф Х Ц Ч Џ Ш".split(separator:" ").map(String.init)
        case .arabic: return "ا ب ت ث ج ح خ د ذ ر ز س ش ص ض ط ظ ع غ ف ق ك ل م ن ه و ي".split(separator:" ").map(String.init)
        }
    }
    /// Common Serbian and Arabic physical layouts. A non-letter key in Alphabet
    /// mode still reveals a random valid letter. Digraphs are one Serbian letter.
    func keyboardLetter(_ code:Int) -> String? {
        if self == .english { return keyNames[code].flatMap { alphabet.contains($0) ? $0 : nil } }
        if isSerbian {
            let map = [12:"LJ",13:"NJ",14:"E",15:"R",17:"T",16:"Z",32:"U",34:"I",31:"O",35:"P",33:"Š",30:"Đ",
                       0:"A",1:"S",2:"D",3:"F",5:"G",4:"H",38:"J",40:"K",37:"L",41:"Č",39:"Ć",42:"Ž",
                       7:"DŽ",8:"C",9:"V",11:"B",45:"N",46:"M"]
            guard let letter = map[code] else { return nil }
            return self == .serbianCyrillic ? SerbianScript.cyrillic(letter) : letter
        }
        let map = [12:"ض",13:"ص",14:"ث",15:"ق",17:"ف",16:"غ",32:"ع",34:"ه",31:"خ",35:"ح",33:"ج",30:"د",
                   0:"ش",1:"س",2:"ي",3:"ب",5:"ل",4:"ا",38:"ت",40:"ن",37:"م",41:"ك",39:"ط",
                   9:"ر",43:"و",47:"ز",44:"ظ",50:"ذ"]
        return map[code]
    }

    func letterSpeech(_ letter:String) -> String {
        switch self {
        case .english: return letterSound(letter)
        case .serbianLatin,.serbianCyrillic:
            let latin = SerbianScript.latin(letter).uppercased()
            let names = ["A":"a","B":"be","C":"ce","Č":"če","Ć":"će","D":"de","DŽ":"dže","Đ":"đe","E":"e",
                         "F":"ef","G":"ge","H":"ha","I":"i","J":"je","K":"ka","L":"el","LJ":"elj","M":"em",
                         "N":"en","NJ":"enj","O":"o","P":"pe","R":"er","S":"es","Š":"eš","T":"te","U":"u","V":"ve","Z":"ze","Ž":"že"]
            return names[latin] ?? latin.lowercased()
        case .arabic:
            let names = ["ألف","باء","تاء","ثاء","جيم","حاء","خاء","دال","ذال","راء","زاي","سين","شين","صاد","ضاد","طاء","ظاء","عين","غين","فاء","قاف","كاف","لام","ميم","نون","هاء","واو","ياء"]
            let aliases = ["أ":"ا","إ":"ا","آ":"ا","ٱ":"ا","ى":"ي","ة":"ه","ؤ":"و","ئ":"ي"]
            if letter == "ء" { return "همزة" }
            if letter == "ة" { return "تاء مربوطة" }
            let base = aliases[letter] ?? letter
            return alphabet.firstIndex(of:base).map { names[$0] } ?? letter
        }
    }
    func numberGlyph(_ number:Int) -> String {
        guard self == .arabic else { return String(number) }
        let digits = Array("٠١٢٣٤٥٦٧٨٩")
        return String(String(number).map { $0.wholeNumberValue.map{digits[$0]} ?? $0 })
    }
    func numberSpeech(_ number:Int) -> String {
        guard (0...10).contains(number) else { return numberGlyph(number) }
        switch self {
        case .english:return String(number)
        case .serbianLatin,.serbianCyrillic:
            return ["nula","jedan","dva","tri","četiri","pet","šest","sedam","osam","devet","deset"][number]
        case .arabic:
            return ["صفر","واحد","اثنان","ثلاثة","أربعة","خمسة","ستة","سبعة","ثمانية","تسعة","عشرة"][number]
        }
    }

    func animalName(_ animal:Animal) -> String {
        let sr = ["Mačka","Pas","Krava","Ptica","Žaba","Patka"]
        let ar = ["قطة","كلب","بقرة","عصفور","ضفدع","بطة"]
        guard sr.indices.contains(animal.call) else { return animal.name }
        return translated(animal.name,sr[animal.call],ar[animal.call])
    }
    func colorName(_ color:LearningColor) -> String {
        let sr = ["Crvena","Narandžasta","Žuta","Zelena","Plava","Ljubičasta","Roze","Braon"]
        let ar = ["أحمر","برتقالي","أصفر","أخضر","أزرق","بنفسجي","وردي","بني"]
        guard let i = learningColors.firstIndex(where:{$0.hex == color.hex}) else { return color.name }
        return translated(color.name,sr[i],ar[i])
    }
    func shapeName(_ color:LearningColor,_ shape:LessonShape) -> String {
        guard let i = learningColors.firstIndex(where:{$0.hex == color.hex}) else { return color.name+" "+shape.rawValue.lowercased() }
        let j = LessonShape.allCases.firstIndex(of:shape)!
        let serbianShapes = ["krug","kvadrat","trougao","zvezda"]
        let serbianMasc = ["Crveni","Narandžasti","Žuti","Zeleni","Plavi","Ljubičasti","Roze","Braon"]
        let serbianFem = ["Crvena","Narandžasta","Žuta","Zelena","Plava","Ljubičasta","Roze","Braon"]
        let arabicShapes = ["دائرة","مربع","مثلث","نجمة"]
        let arabicMasc = ["أحمر","برتقالي","أصفر","أخضر","أزرق","بنفسجي","وردي","بني"]
        let arabicFem = ["حمراء","برتقالية","صفراء","خضراء","زرقاء","بنفسجية","وردية","بنية"]
        return translated(color.name+" "+shape.rawValue.lowercased(),
                          (shape == .star ? serbianFem[i] : serbianMasc[i])+" "+serbianShapes[j],
                          arabicShapes[j]+" "+((shape == .circle || shape == .star) ? arabicFem[i] : arabicMasc[i]))
    }
    func translated(_ en:String,_ sr:String,_ ar:String) -> String {
        switch self {
        case .english:return en
        case .serbianLatin:return sr
        case .serbianCyrillic:return SerbianScript.cyrillic(sr)
        case .arabic:return ar
        }
    }
    func speechText(_ text:String,usesCroatianFallback:Bool) -> String {
        // The fallback voice reads Serbian Latin text. Cyrillic text is
        // transliterated without replacing the Serbian vocabulary or grammar.
        usesCroatianFallback && isSerbian ? SerbianScript.latin(text) : text
    }
    func matchPrompt(_ title:String) -> String {
        switch self {
        case .english:return "Find the "+title.lowercased()
        case .serbianLatin:return "Pronađi: "+title.lowercased()
        case .serbianCyrillic:return "Пронађи: "+title.lowercased()
        case .arabic:return "اعثر على: "+title
        }
    }
    func nicknameLetters(_ nickname:String) -> [String] {
        let normalized = nickname.precomposedStringWithCanonicalMapping
        if isSerbian {
            let latin = SerbianScript.latin(normalized).uppercased()
            var result = [String]()
            let chars = Array(latin)
            var i = 0
            while i < chars.count && result.count < 32 {
                if i+1 < chars.count {
                    let pair = String(chars[i...i+1])
                    if ["LJ","NJ","DŽ"].contains(pair) {
                        result.append(self == .serbianCyrillic ? SerbianScript.cyrillic(pair) : pair)
                        i += 2; continue
                    }
                }
                if chars[i].isLetter {
                    let char = String(chars[i])
                    // Serbian Cyrillic cannot represent foreign Q/W/X/Y as a
                    // single letter; retain them rather than changing a name.
                    result.append(self == .serbianCyrillic ? SerbianScript.cyrillic(char) : char)
                }
                i += 1
            }
            return result
        }
        if self == .arabic {
            return normalized.compactMap { char -> String? in
                guard char.isLetter, char.unicodeScalars.contains(where:{(0x0600...0x06FF).contains($0.value)}) else { return nil }
                return String(char)
            }.prefix(32).map{$0}
        }
        return nameLetters(nickname)
    }
}

enum SerbianScript {
    private static let pairs = [("A","А"),("B","Б"),("C","Ц"),("Č","Ч"),("Ć","Ћ"),("D","Д"),("DŽ","Џ"),("Đ","Ђ"),("E","Е"),("F","Ф"),("G","Г"),("H","Х"),("I","И"),("J","Ј"),("K","К"),("L","Л"),("LJ","Љ"),("M","М"),("N","Н"),("NJ","Њ"),("O","О"),("P","П"),("R","Р"),("S","С"),("Š","Ш"),("T","Т"),("U","У"),("V","В"),("Z","З"),("Ž","Ж")]
    private static let toCyrillic = Dictionary(uniqueKeysWithValues:pairs)
    private static let toLatin = Dictionary(uniqueKeysWithValues:pairs.map{($0.1,$0.0)})
    static func cyrillic(_ text:String) -> String {
        let chars = Array(text.precomposedStringWithCanonicalMapping)
        var i = 0, result = ""
        while i<chars.count {
            let char = String(chars[i])
            if i+1<chars.count {
                let digraph = String(chars[i...i+1])
                if ["DŽ","LJ","NJ"].contains(digraph.uppercased()), let glyph = toCyrillic[digraph.uppercased()] {
                    result += char == char.uppercased() ? glyph : glyph.lowercased(); i += 2; continue
                }
            }
            if let glyph = toCyrillic[char.uppercased()] { result += char == char.uppercased() ? glyph : glyph.lowercased() }
            else { result += char }
            i += 1
        }
        return result
    }
    static func latin(_ text:String) -> String {
        let chars = Array(text)
        return chars.enumerated().map { i,char -> String in
            let value = String(char)
            guard let glyph = toLatin[value.uppercased()] else { return value }
            if value != value.uppercased() { return glyph.lowercased() }
            if glyph.count > 1, i+1<chars.count, chars[i+1].isLowercase {
                return String(glyph.prefix(1))+glyph.dropFirst().lowercased()
            }
            return glyph
        }.joined()
    }
}
