import Cocoa

enum LessonShape: String, CaseIterable {
    case circle = "Circle", square = "Square", triangle = "Triangle", star = "Star"
    var glyph: String {
        switch self { case .circle:return "●"; case .square:return "■"; case .triangle:return "▲"; case .star:return "★" }
    }
}

struct MatchChoice: Equatable {
    let title: String
    let glyph: String
    let hue: Int?
    let animalCall: Int?
}
struct MatchRound {
    let choices: [MatchChoice]
    let answer: Int
    var language: LearningLanguage = .english
    var target: MatchChoice { choices[answer] }
    var prompt: String { language.matchPrompt(target.title) }
    static func make(mode: PlayMode, language: LearningLanguage = .english) -> MatchRound {
        if mode == .findAnimal {
            let choices = animals.shuffled().prefix(3).map { MatchChoice(title:language.animalName($0),glyph:$0.glyph,hue:nil,animalCall:$0.call) }
            return MatchRound(choices:choices,answer:Int.random(in:choices.indices),language:language)
        }
        let color = learningColors.randomElement()!
        let shape = LessonShape.allCases.randomElement()!
        let differentColor = learningColors.filter { $0.hex != color.hex }.randomElement()!
        let differentShape = LessonShape.allCases.filter{$0 != shape}.randomElement()!
        func choice(_ c:LearningColor,_ s:LessonShape)->MatchChoice {
            MatchChoice(title:language.shapeName(c,s),glyph:s.glyph,hue:c.hex,animalCall:nil)
        }
        let target = choice(color,shape)
        let choices = [target,choice(differentColor,shape),choice(color,differentShape)].shuffled()
        return MatchRound(choices:choices,answer:choices.firstIndex(of:target)!,language:language)
    }
}

struct MatchGame {
    let mode: PlayMode
    let language: LearningLanguage
    private(set) var round: MatchRound
    private(set) var selected: Int?
    private(set) var solvedAt: Double?
    private(set) var successes = 0
    init(mode:PlayMode,language:LearningLanguage = .english) { self.mode = mode; self.language = language; round = MatchRound.make(mode:mode,language:language) }
    mutating func choose(_ index:Int,now:Double) -> Bool {
        guard round.choices.indices.contains(index), solvedAt == nil else { return false }
        selected = index
        guard index == round.answer else { return false }
        solvedAt = now; successes += 1
        return true
    }
    mutating func advance(now:Double) -> Bool {
        guard let solvedAt, now-solvedAt >= 1.5 else { return false }
        let previous = round.target
        var candidate = MatchRound.make(mode:mode,language:language)
        for _ in 0..<6 where candidate.target == previous { candidate = MatchRound.make(mode:mode,language:language) }
        round = candidate; selected = nil; self.solvedAt = nil
        return true
    }
}

struct BalloonGame {
    private(set) var hiddenUntil = Array(repeating:0.0,count:6)
    private(set) var popped = 0
    var nextIndex = 0
    static func center(_ index:Int, in bounds:NSRect,time:Double,motion:Bool) -> NSPoint {
        let column = index % 3, row = index / 3
        let x = [0.22,0.50,0.78][column] + (motion ? 0.032*sin(time*0.43+Double(index)*1.8) : 0)
        let y = [0.33,0.63][row] + (motion ? 0.075*sin(time*0.68+Double(index)*1.25) : 0)
        return NSPoint(x:bounds.width*x,y:bounds.height*y)
    }
    func visible(_ index:Int,now:Double) -> Bool { hiddenUntil.indices.contains(index) && now >= hiddenUntil[index] }
    mutating func pop(index:Int?,now:Double) -> Int? {
        let selected: Int?
        if let index { selected = visible(index,now:now) ? index : nil }
        else { selected = (0..<hiddenUntil.count).map{(nextIndex+$0)%hiddenUntil.count}.first{visible($0,now:now)} }
        guard let selected else { return nil }
        hiddenUntil[selected] = now+0.7
        nextIndex = (selected+1)%hiddenUntil.count
        popped += 1
        return selected
    }
}

let musicianKeyCodes = [0,1,2,3,5,4,38,40,37,41]
let musicianKeyNames = ["A","S","D","F","G","H","J","K","L",";"]
let musicianNotes = ["C","D","E","G","A","C","D","E","G","A"]
func musicianNote(for code:Int) -> Int { musicianKeyCodes.firstIndex(of:code) ?? max(0,code)%musicianNotes.count }

struct CountingGame {
    private(set) var number = 0
    mutating func advance() -> Int { number = number % 10 + 1; return number }
}
struct ActivityResponse {
    let item: PlayItem
    let position: NSPoint?
    var note: Int? = nil
    var count: Bool = true
}

// Drawing and hit testing share these normalized layouts.
final class ActivityBoard {
    let mode: PlayMode
    let started: Double
    let language: LearningLanguage
    private var match: MatchGame?
    private var balloons = BalloonGame()
    private var counting = CountingGame()
    private var note: Int?
    private var noteAt:Double = 0
    private var expiredBalloons = false
    private var countGlyph: String
    init(mode:PlayMode,now:Double,world:World,language:LearningLanguage = .english) {
        self.mode = mode; started = now; self.language = language
        countGlyph = world.friends.first ?? "★"
        if mode == .findAnimal || mode == .findShape { match = MatchGame(mode:mode,language:language) }
    }
    var prompt: String? { match?.round.prompt }
    var progressLabel: String {
        if let match { return language.translated("★  \(match.successes) found","★  \(match.successes) pronađeno","★  \(language.numberGlyph(match.successes))") }
        return mode == .counting ? "★  \(language.numberGlyph(counting.number)) / \(language.numberGlyph(10))" : ""
    }
    func update(now:Double) -> Bool {
        if var game = match, game.advance(now:now) { match = game; return true }
        return false
    }
    private func matchCards(_ bounds:NSRect) -> [NSRect] {
        let width = min(230,bounds.width*0.26), height = min(230,bounds.height*0.36)
        return (0..<3).map { NSRect(x:bounds.width*(0.21+Double($0)*0.29)-width/2,y:bounds.height*0.47-height/2,width:width,height:height) }
    }
    private func pianoKeys(_ bounds:NSRect) -> [NSRect] {
        let width = min(112,bounds.width*0.087), height = min(240,bounds.height*0.34), gap = width*0.06
        let left = bounds.midX-(width*10+gap*9)/2
        return (0..<10).map { NSRect(x:left+Double($0)*(width+gap),y:bounds.height*0.29,width:width,height:height) }
    }
    private func balloonSize(_ bounds:NSRect) -> Double { min(145,min(bounds.width*0.16,bounds.height*0.19)) }
    func hit(code:Int,point:NSPoint?,bounds:NSRect,now:Double,motion:Bool) -> ActivityResponse? {
        if var game = match {
            let cards = matchCards(bounds)
            let index = point.flatMap { p in cards.firstIndex{$0.contains(p)} } ?? (point == nil ? keyNames[code].flatMap(Int.init).map{$0-1} : nil)
            guard let index, cards.indices.contains(index), game.solvedAt == nil else { return nil }
            let correct = game.choose(index,now:now)
            match = game
            guard correct else { return nil }
            let chosen = game.round.target
            let animal = chosen.animalCall.flatMap { i in animals.first{$0.call==i} }
            return ActivityResponse(item:PlayItem(glyph:chosen.glyph,pronunciation:chosen.title,hue:chosen.hue,animal:animal),position:NSPoint(x:cards[index].midX,y:cards[index].midY))
        }
        switch mode {
        case .musician:
            let keys = pianoKeys(bounds)
            let index = point.flatMap{ p in keys.firstIndex{$0.contains(p)} } ?? (point == nil ? musicianNote(for:code) : nil)
            guard let index else { return nil }
            note = index; noteAt = now
            return ActivityResponse(item:PlayItem(glyph:["♫","♪","♬"][index%3],hue:candy[index%candy.count]),position:NSPoint(x:keys[index].midX,y:keys[index].maxY+50),note:index)
        case .balloons:
            let time = now-started, size = balloonSize(bounds)
            let index = point.flatMap { p in (0..<6).first {
                let c = BalloonGame.center($0,in:bounds,time:time,motion:motion)
                return balloons.visible($0,now:now) && hypot(p.x-c.x,(p.y-c.y)*0.83)<=size*0.54
            } }
            if point != nil && index == nil { return nil }
            guard let popped = balloons.pop(index:index,now:now) else { return nil }
            expiredBalloons = true
            return ActivityResponse(item:PlayItem(glyph:"✦",hue:candy[popped%candy.count]),position:BalloonGame.center(popped,in:bounds,time:time,motion:motion),note:popped)
        case .counting:
            let n = counting.advance()
            return ActivityResponse(item:PlayItem(glyph:language.numberGlyph(n),pronunciation:language.numberSpeech(n),hue:candy[(n-1)%candy.count]),position:NSPoint(x:bounds.midX,y:bounds.height*0.78),note:(n-1)%10)
        default:return nil
        }
    }
    func needsAnimation(now:Double,motion:Bool) -> Bool {
        if mode == .balloons {
            let hidden = (0..<6).contains{ !balloons.visible($0,now:now) }
            let needs = hidden || expiredBalloons || motion
            expiredBalloons = hidden
            return needs
        }
        return mode == .musician && note != nil && now-noteAt < 0.35
    }

    private func plate(_ rect:NSRect,fill:Int=0x22294c,alpha:Double=0.92,radius:Double=24) {
        NSColor(hex:fill).withAlphaComponent(alpha).set()
        NSBezierPath(roundedRect:rect,xRadius:radius,yRadius:radius).fill()
    }
    private func headline(_ text:String,subtitle:String,bounds:NSRect) {
        let width = min(570,bounds.width*0.7)
        let rect = NSRect(x:bounds.midX-width/2,y:bounds.height*0.82,width:width,height:min(83,bounds.height*0.14))
        plate(rect)
        label(text,rect.midX,rect.midY+rect.height*0.17,min(31,width*0.051),maxWidth:width-24)
        label(subtitle,rect.midX,rect.midY-rect.height*0.21,min(15,width*0.03),NSColor(hex:0xffdc69),maxWidth:width-24)
    }
    func draw(in bounds:NSRect,now:Double,motion:Bool) {
        if let game = match {
            NSColor.black.withAlphaComponent(0.22).set(); bounds.fill()
            let target = game.round.target
            let text = game.solvedAt != nil ? language.translated("Wonderful!","Bravo!","رائع!") : game.round.prompt
            let detail = game.solvedAt != nil ? language.translated("You found the \(target.title.lowercased())!","Tačno!","أحسنت!") : (game.selected != nil ? language.translated("Try another one!","Pokušaj ponovo!","جرب مرة أخرى!") : language.translated("Click a card or press 1, 2 or 3","Klikni na karticu ili pritisni 1, 2 ili 3","اختر بطاقة أو اضغط ١ أو ٢ أو ٣"))
            headline(text,subtitle:detail,bounds:bounds)
            // Keep a visible sample for pre-readers even if voice is disabled.
            let hintSize = min(62,bounds.height*0.094)
            plate(NSRect(x:bounds.midX-hintSize*0.75,y:bounds.height*0.70-hintSize*0.5,width:hintSize*1.5,height:hintSize),fill:0xffffff,alpha:0.92,radius:15)
            label(target.glyph,bounds.midX,bounds.height*0.70,hintSize*0.75,target.hue.map{NSColor(hex:$0)} ?? .black)
            let cards = matchCards(bounds)
            for (i,card) in cards.enumerated() {
                let option = game.round.choices[i]
                let correct = game.solvedAt != nil && i==game.round.answer
                let tried = game.selected == i && game.solvedAt == nil
                plate(card,fill:correct ? 0xc7f9d8 : 0xfffbef,alpha:0.96,radius:22)
                NSColor(hex:correct ? 0x2bbf78 : (tried ? 0xffc766 : 0xffffff)).setStroke()
                let border = NSBezierPath(roundedRect:card,xRadius:22,yRadius:22)
                border.lineWidth = correct || tried ? 5 : 2; border.stroke()
                label(option.glyph,card.midX,card.midY+card.height*0.05,min(card.width*0.56,card.height*0.61),option.hue.map{NSColor(hex:$0)} ?? .black)
                label(option.title,card.midX,card.minY+card.height*0.17,min(20,card.width*0.095),NSColor(hex:0x252b53),maxWidth:card.width-16)
                plate(NSRect(x:card.minX+9,y:card.maxY-31,width:25,height:23),fill:0x252b53,alpha:1,radius:7)
                label(language.numberGlyph(i+1),card.minX+21.5,card.maxY-19.5,13)
                if correct { label("✓",card.maxX-23,card.maxY-22,24,NSColor(hex:0x198c55)) }
            }
        } else if mode == .musician {
            headline(language.translated("Little musician","Mali muzičar","الموسيقار الصغير"),subtitle:language.translated("Tap a piano key or play your keyboard","Dodirni dirku ili pritisni taster","المس مفتاح البيانو أو اضغط على لوحة المفاتيح"),bounds:bounds)
            let keys = pianoKeys(bounds)
            for (i,rect) in keys.enumerated() {
                let active = note==i && now-noteAt < 0.35
                plate(rect,fill:active ? candy[i%candy.count] : 0xfffbef,alpha:0.98,radius:13)
                plate(NSRect(x:rect.minX+4,y:rect.minY+4,width:rect.width-8,height:rect.height*0.18),fill:candy[i%candy.count],alpha:0.97,radius:9)
                label(language == .arabic ? ["دو","ري","مي","صول","لا"][i%5] : musicianNotes[i],rect.midX,rect.midY,min(30,rect.width*0.45),NSColor(hex:0x242947))
                label(language.keyboardLetter(musicianKeyCodes[i]) ?? musicianKeyNames[i],rect.midX,rect.minY+rect.height*0.095,min(17,rect.width*0.27))
            }
        } else if mode == .balloons {
            headline(language.translated("Balloon pop","Pucanje balona","فرقعة البالونات"),subtitle:language.translated("Click a balloon or press any key","Klikni na balon ili pritisni taster","اضغط على بالون أو أي مفتاح"),bounds:bounds)
            let size = balloonSize(bounds), ctx = NSGraphicsContext.current!.cgContext
            for i in 0..<6 where balloons.visible(i,now:now) {
                let p = BalloonGame.center(i,in:bounds,time:now-started,motion:motion)
                ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.8).cgColor); ctx.setLineWidth(2)
                ctx.move(to:CGPoint(x:p.x,y:p.y-size*0.48))
                ctx.addQuadCurve(to:CGPoint(x:p.x+size*0.12,y:p.y-size*0.85),control:CGPoint(x:p.x-size*0.18,y:p.y-size*0.7)); ctx.strokePath()
                let rect = NSRect(x:p.x-size*0.46,y:p.y-size*0.54,width:size*0.92,height:size*1.08)
                let path = NSBezierPath(ovalIn:rect)
                NSGradient(starting:NSColor(hex:candy[i%candy.count]).highlight(withLevel:0.45) ?? .white,ending:NSColor(hex:candy[i%candy.count]))?.draw(in:path,angle:-60)
                NSColor.white.withAlphaComponent(0.7).set(); NSBezierPath(ovalIn:NSRect(x:p.x-size*0.25,y:p.y+size*0.15,width:size*0.15,height:size*0.24)).fill()
                NSColor(hex:candy[i%candy.count]).set()
                let knot = NSBezierPath(); knot.move(to:NSPoint(x:p.x,y:rect.minY+3)); knot.line(to:NSPoint(x:p.x-8,y:rect.minY-11)); knot.line(to:NSPoint(x:p.x+8,y:rect.minY-11)); knot.close(); knot.fill()
            }
        } else if mode == .counting {
            headline(counting.number == 0 ? language.translated("Let's count","Hajde da brojimo","هيا نعد") : language.numberGlyph(counting.number),subtitle:language.translated("Press a key or click to add a friend","Pritisni taster ili klikni za još jednog druga","اضغط على مفتاح أو انقر لإضافة صديق"),bounds:bounds)
            let size = min(86,min(bounds.width*0.11,bounds.height*0.13)), gap = size*1.2
            for i in 0..<10 {
                let x = bounds.midX+Double(i%5-2)*gap, y = bounds.height*0.56-Double(i/5)*gap
                let filled = i<counting.number
                plate(NSRect(x:x-size/2,y:y-size/2,width:size,height:size),fill:filled ? 0xfffbef : 0x252b53,alpha:filled ? 0.93 : 0.63,radius:size*0.24)
                label(filled ? countGlyph : "·",x,y,size*0.65,filled ? .black : NSColor.white.withAlphaComponent(0.3))
            }
            if counting.number == 10 { label(language.translated("Ten! Great job!","Deset! Bravo!","عشرة! أحسنت!"),bounds.midX,bounds.height*0.23,26,NSColor(hex:0xffdc69),maxWidth:bounds.width*0.8) }
        }
    }
}
