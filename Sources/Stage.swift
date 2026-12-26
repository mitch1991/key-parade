import Cocoa

struct World {
    let name: String
    let sky: Int
    let horizon: Int
    let friends: [String]
    init(_ name:String, _ sky:Int, _ horizon:Int, _ icons:String) {
        self.name=name; self.sky=sky; self.horizon=horizon; friends=icons.map(String.init)
    }
}
let worlds = [
    World("Daydream",0x86d7ff,0xffedd1,"🌈☁️🌻🐝🦋🐣☀️"),
    World("Confetti",0x4028a0,0x9952dc,"🎉🎈🥳🎊🎁🪩⭐️"),
    World("Bubbles",0x21b6cf,0x2661be,"🫧🫧💎🐳🫧🐬"),
    World("Space",0x101637,0x372576,"🪐🌙⭐️🚀👽☄️🛸"),
    World("Underwater",0x059db9,0x072558,"🐠🐡🐙🐋🦀🐢🪸"),
    World("Kawaii",0xff9fb9,0xb898ff,"🦄🍭💖🐰🌸🍓🐼"),
    World("Jungle",0x5ad9bd,0xf0fca2,"🐸🦁🐯🦋🐵🦜🐍"),
    World("Snow Peaks",0x779cdf,0xffd4df,"🐧❄️⛄️🦭🐻‍❄️🛷"),
    World("Dino Valley",0xff9375,0xffeea5,"🦕🦖🥚🌋🐾🌴"),
    World("Fireflies",0x161b48,0x158581,"🌙🦉🍄🐞✨🦊"),
    World("Balloon Ride",0xff9687,0xffebba,"🎈🦋🪁🛩️☁️🐦"),
    World("Rainbow Road",0x45248b,0xff83b6,"🌈🚗🚕🚙🏎️🚌🛵"),
    World("Farm",0x9cdbfa,0xffe9aa,"🐮🐷🐔🐑🐴🐥🚜"),
    World("Construction",0x8bd1f4,0xffdb99,"🚜🚧🚛🏗️👷🦺🧱"),
    World("Candyland",0xffb6cf,0xffebbd,"🍭🍬🧁🍩🍦🍓🍒"),
    World("Train Town",0x9cdaf4,0xffe2ad,"🚂🚃🚆🚉🌳🐦🚦"),
    World("Beach",0x70d9f6,0xffe5a3,"🦀🐚🐬🐠🏖️🐢⛵️"),
    World("Christmas Village",0x202f64,0x9bbbe0,"🎄⛄️🦌🎁🔔❄️🛷")
]
let candy = [0xff526e,0xffb534,0x27c9a2,0x4888ff,0xb577ee,0xf868b6]
extension NSColor {
    convenience init(hex:Int) {
        self.init(srgbRed:CGFloat(hex>>16)/255,green:CGFloat((hex>>8)&255)/255,
                  blue:CGFloat(hex&255)/255,alpha:1)
    }
}
func label(_ text:String, _ x:CGFloat, _ y:CGFloat, _ size:CGFloat, _ color:NSColor = .white, maxWidth:CGFloat? = nil) {
    func attributes(_ pointSize:CGFloat) -> [NSAttributedString.Key:Any] {
        let font = NSFont.systemFont(ofSize:pointSize,weight:.black)
        let rounded = NSFont(descriptor:font.fontDescriptor.withDesign(.rounded) ?? font.fontDescriptor,size:pointSize)!
        return [.font:rounded,.foregroundColor:color]
    }
    var attrs = attributes(size)
    var s = text.size(withAttributes:attrs)
    if let maxWidth, s.width > maxWidth {
        attrs = attributes(size * maxWidth / s.width)
        s = text.size(withAttributes:attrs)
    }
    text.draw(at:NSPoint(x:x-s.width/2,y:y-s.height/2),withAttributes:attrs)
}
struct Pop {
    let style = Int.random(in:0..<5)
    let birth:Double, point:NSPoint, glyph:String, hue:Int, tilt:Double, diameter:Double
    var caption: String? = nil
    var colorLesson = false
}
private struct TrailDot {
    let point:NSPoint, birth:Double, hue:Int
}
final class Stage: NSView {
    var world = worlds[0]
    var motion = true
    var mode = 0
    var childName = ""
    var language: LearningLanguage = .english
    var trailEnabled = true
    var friendsEnabled = true
    var celebrateEnabled = true
    var lifetime = 2.6
    var pops = [Pop]()
    var hold = Hold()
    var fraction = 0.0
    var count = 0
    var celebration:Double?
    var celebrationCount = 0
    private var trail = [TrailDot]()
    private var lastTrail:Double = 0
    private var lastTrailPoint:NSPoint?
    private var friendReaction:(point:NSPoint,birth:Double)?
    var pinHash = ""
    private(set) var pinVisible = false
    private var pinEntry = PINEntry()
    private var emergencyHold:Double?
    private var emergencyFraction = 0.0
    var onPINSuccess: ()->Void = {}
    var onClick: (NSPoint,String?)->Void = { _,_ in }
    var corner:NSRect { NSRect(x:20,y:bounds.height-76,width:56,height:56) }
    private(set) var activity:ActivityBoard?
    private var sceneStarted = ProcessInfo.processInfo.systemUptime
    var isCalm:Bool { playMode == .calm }
    var isActivity:Bool { playMode.isMiniGame }
    private var playMode:PlayMode { PlayMode(rawValue:mode) ?? .discovery }

    func beginActivity(now:Double) {
        sceneStarted = now
        activity = isActivity ? ActivityBoard(mode:playMode,now:now,world:world,language:language) : nil
        needsDisplay = true
    }
    var activityPrompt:String? { activity?.prompt }
    func activityTick(now:Double,drawFrame:Bool) -> String? {
        guard let activity else { return nil }
        if activity.update(now:now) { needsDisplay = true; return activity.prompt }
        if drawFrame && activity.needsAnimation(now:now,motion:motion) { needsDisplay = true }
        return nil
    }
    func activityHit(_ code:Int,point:NSPoint?,now:Double) -> ActivityResponse? {
        guard let activity else { return nil }
        let response = activity.hit(code:code,point:point,bounds:bounds,now:now,motion:motion)
        needsDisplay = true
        if let response, playMode != .counting { addItem(response.item,at:response.position,now:now) }
        return response
    }
    var summary:String {
        switch playMode {
        case .findAnimal,.findShape:return "You found \(count) matches!"
        case .musician:return "You played \(count) notes!"
        case .counting:return "You counted \(count) friends!"
        case .balloons:return "You popped \(count) balloons!"
        default:return "You made \(count) pops!"
        }
    }

    @discardableResult
    func add(_ code:Int, at point:NSPoint? = nil, now:Double, friend:String? = nil) -> PlayItem {
        let item = playItem(mode:playMode,code:code,world:world,name:childName,count:max(0,count-1),friend:friend,language:language)
        addItem(item,at:point,now:now)
        return item
    }
    private func addItem(_ item:PlayItem,at point:NSPoint?,now:Double) {
        let d = min(isCalm ? 114 : 180,max(2,min(bounds.height,bounds.width)*0.22)) * Double.random(in:0.69...1)
        let p = point ?? NSPoint(x:Double.random(in:d*0.6...max(d*0.6,bounds.width-d*0.6)),
                                 y:Double.random(in:d*0.6...max(d*0.6,bounds.height-d*0.9)))
        let caption: String? = playMode == .colors || playMode == .animals ? (item.caption ?? item.pronunciation) : nil
        pops.append(Pop(birth:now,point:p,glyph:item.glyph,hue:item.hue ?? candy.randomElement()!,
                        tilt:Double.random(in:-0.3...0.3),diameter:d,caption:caption,colorLesson:playMode == .colors))
        let limit = isCalm ? 8 : 42
        if pops.count > limit { pops.removeFirst(pops.count-limit) }
        needsDisplay = true
    }

    // Fixed, independently hit-tested world characters. In learning modes their
    // click still generates the current lesson rather than changing the mode.
    private func friends(at time:Double) -> [(glyph:String,point:NSPoint,size:CGFloat)] {
        guard friendsEnabled, !isActivity, !isCalm, bounds.width > 190, bounds.height > 150 else { return [] }
        let icons = playMode == .animals ? animals.map(\.glyph) : world.friends
        let size = min(76,max(35,min(bounds.width,bounds.height)*0.095))
        let xs = [0.16,0.50,0.84]
        return xs.enumerated().map { i,x in
            let y = max(75,bounds.height*0.19) + (motion ? 9*sin(time*1.7+Double(i)*1.8) : 0)
            return (icons[i % icons.count],NSPoint(x:bounds.width*x,y:y),size)
        }
    }
    func sampleTrail(_ point:NSPoint,now:Double) -> Bool {
        let before = trail.count
        trail.removeAll { now-$0.birth > 0.65 }
        guard motion, trailEnabled, !isCalm, bounds.contains(point), !corner.contains(point) else {
            return before != trail.count
        }
        let moved = lastTrailPoint.map { hypot(point.x-$0.x,point.y-$0.y) >= 6 } ?? true
        if moved && now-lastTrail >= 0.035 {
            trail.append(TrailDot(point:point,birth:now,hue:candy.randomElement()!))
            if trail.count > 32 { trail.removeFirst() }
            lastTrailPoint = point; lastTrail = now
        }
        return !trail.isEmpty || before != trail.count
    }

    func showPIN() {
        hold.start = nil; fraction = 0
        pinEntry = PINEntry()
        emergencyHold = nil; emergencyFraction = 0
        pinVisible = true
        needsDisplay = true
    }
    private func pinButtons() -> [(String,NSRect)] {
        let side = min(66,max(25,(bounds.height-130)/5))
        let gap = side*0.12
        let total = side*3+gap*2
        let left = bounds.midX-total/2
        let top = bounds.midY+side*1.35
        let keys = ["1","2","3","4","5","6","7","8","9","Cancel","0","⌫"]
        return keys.enumerated().map { i,key in
            let x = left+Double(i%3)*(side+gap)
            let y = top-Double(i/3)*(side+gap)
            return (key,NSRect(x:x,y:y,width:side,height:side))
        }
    }
    private var emergencyRect:NSRect {
        let bottom = pinButtons().last?.1.minY ?? bounds.midY
        return NSRect(x:bounds.midX-125,y:bottom-47,width:250,height:36)
    }
    func emergencyExit(now:Double,point:NSPoint,pressed:Bool) -> Bool {
        let previous = emergencyFraction
        if pressed && emergencyRect.contains(point), let start = emergencyHold {
            emergencyFraction = min(1,(now-start)/10)
        } else { emergencyHold = nil; emergencyFraction = 0 }
        if previous != emergencyFraction { needsDisplay = true }
        return emergencyFraction >= 1
    }
    private func pinClick(_ point:NSPoint) {
        if emergencyRect.contains(point) {
            emergencyHold = ProcessInfo.processInfo.systemUptime
            return
        }
        guard let key = pinButtons().first(where:{$0.1.contains(point)})?.0 else { return }
        switch key {
        case "Cancel": pinVisible = false; pinEntry = PINEntry(); emergencyHold = nil; emergencyFraction = 0
        case "⌫": if !pinEntry.value.isEmpty { pinEntry.value.removeLast() }; pinEntry.failed = false
        default: if pinEntry.press(key,stored:pinHash) { onPINSuccess(); return }
        }
        needsDisplay = true
    }
    private func click(_ p:NSPoint, primary:Bool) {
        if pinVisible { if primary { pinClick(p) }; return }
        if corner.contains(p) {
            if primary { hold.start = ProcessInfo.processInfo.systemUptime }
            return
        }
        if isActivity { onClick(p,nil); return }
        let friend = friends(at:ProcessInfo.processInfo.systemUptime).first {
            hypot($0.point.x-p.x,$0.point.y-p.y) <= $0.size*0.65
        }
        if let friend { friendReaction = (friend.point,ProcessInfo.processInfo.systemUptime) }
        onClick(friend?.point ?? p,friend?.glyph)
    }
    override func mouseDown(with event:NSEvent) { click(convert(event.locationInWindow,from:nil),primary:true) }
    override func mouseUp(with event:NSEvent) { hold.start = nil; emergencyHold = nil }
    override func mouseDragged(with event:NSEvent) {
        let point = convert(event.locationInWindow,from:nil)
        if !corner.contains(point) { hold.start = nil }
        if !emergencyRect.contains(point) { emergencyHold = nil }
    }
    override func rightMouseDown(with event:NSEvent) { click(convert(event.locationInWindow,from:nil),primary:false) }
    private func drawPIN() {
        NSColor.black.withAlphaComponent(0.76).set(); bounds.fill()
        let buttons = pinButtons()
        guard let top = buttons.first?.1.maxY, let bottom = buttons.last?.1.minY else { return }
        let panel = NSRect(x:bounds.midX-180,y:bottom-60,width:360,height:top-bottom+158)
        NSColor(hex:0x252b53).set(); NSBezierPath(roundedRect:panel,xRadius:23,yRadius:23).fill()
        label("Parent exit",bounds.midX,top+71,26)
        label(pinEntry.failed ? "Incorrect PIN. Try again." : String(repeating:"● ",count:pinEntry.value.count)+String(repeating:"○ ",count:4-pinEntry.value.count),
              bounds.midX,top+32,pinEntry.failed ? 15 : 22,pinEntry.failed ? NSColor(hex:0xff91a8) : .white)
        for (key,rect) in buttons {
            NSColor(hex:key == "Cancel" ? 0x555e86 : 0x434d86).set()
            NSBezierPath(roundedRect:rect,xRadius:12,yRadius:12).fill()
            label(key,rect.midX,rect.midY,key == "Cancel" ? min(12,rect.width*0.22) : min(28,rect.width*0.43))
        }
        let emergency = emergencyRect
        NSColor(hex:0x373e61).set(); NSBezierPath(roundedRect:emergency,xRadius:10,yRadius:10).fill()
        if emergencyFraction > 0 {
            let progress = NSRect(x:emergency.minX,y:emergency.minY,width:emergency.width*emergencyFraction,height:emergency.height)
            NSColor(hex:0x766643).set(); NSBezierPath(roundedRect:progress,xRadius:10,yRadius:10).fill()
        }
        label("Forgot PIN? Hold 10 sec to exit",emergency.midX,emergency.midY,12)
    }
    override func draw(_ dirtyRect:NSRect) {
        let now = ProcessInfo.processInfo.systemUptime
        let sceneTime = motion ? max(0,now-sceneStarted)*(isCalm ? 0.22 : 1) : 0
        scenery(world,in:bounds,time:sceneTime)
        if isCalm {
            NSColor(hex:0x31435c).withAlphaComponent(0.23).set(); bounds.fill()
        }
        activity?.draw(in:bounds,now:now,motion:motion)
        for friend in friends(at:now) {
            let reacted = friendReaction.map { abs($0.point.x-friend.point.x) < 1 && now-$0.birth < 0.55 } ?? false
            let bounce = reacted && motion ? 12*sin(max(0,1-(now-(friendReaction?.birth ?? now))/0.55)*Double.pi) : 0
            NSColor.white.withAlphaComponent(reacted ? 0.75 : 0.27).set()
            NSBezierPath(ovalIn:NSRect(x:friend.point.x-friend.size*0.62,y:friend.point.y-friend.size*0.62+bounce,width:friend.size*1.24,height:friend.size*1.24)).fill()
            label(friend.glyph,friend.point.x,friend.point.y+bounce,friend.size)
        }
        for dot in trail {
            let fade = max(0,1-(now-dot.birth)/0.65)
            let radius = 8*fade
            if radius > 0 {
                NSColor(hex:dot.hue).withAlphaComponent(fade*0.9).set()
                ovalSpark(dot.point.x,dot.point.y,radius,NSGraphicsContext.current!.cgContext)
            }
        }
        for pop in pops {
            let t = max(0,min(1,(now-pop.birth)/lifetime))
            let scale = motion ? (isCalm ? 0.78+0.22*min(1,t*2) : min(1,t*17)+0.13*sin(min(1,t*6)*Double.pi)) : 1
            let d = pop.diameter*scale
            if d<2 { continue }
            NSGraphicsContext.saveGraphicsState()
            let ctx = NSGraphicsContext.current!.cgContext
            ctx.translateBy(x:pop.point.x,y:pop.point.y+(motion ? t*(isCalm ? 24 : 64) : 0))
            ctx.rotate(by:motion && !isCalm ? pop.tilt * (1 + sin(t * 5)) : 0)
            ctx.setAlpha(min(1,(1-t)*5))
            let color = NSColor(hex:pop.hue)
            for i in 0..<(isCalm ? 0 : 8) {
                let angle = Double(i)*Double.pi/4 + (motion ? t*1.6 : 0)
                let r = d*(motion ? 0.55+0.32*min(1,t*4) : 0.63)
                let a = d*0.046*(1-t)
                NSColor(hex:candy[i%candy.count]).set()
                let x = r*cos(angle), y = r*sin(angle)
                if pop.style == 2 || pop.style == 4 {
                    ovalSpark(x,y,a,ctx)
                } else if pop.style == 3 {
                    ctx.fill(CGRect(x:x-a,y:y-a,width:a*1.4,height:a*3))
                } else {
                    ctx.fillEllipse(in:CGRect(x:x-a,y:y-a,width:2*a,height:2*a))
                }
            }
            let rect = NSRect(x:-d/2,y:-d/2,width:d,height:d)
            let radius = pop.style == 1 ? d*0.24 : d/2
            let tile = NSBezierPath(roundedRect:rect,xRadius:radius,yRadius:radius)
            if pop.style >= 2 {
                tile.removeAllPoints()
                let petals = [0,0,5,8,12][pop.style]
                for i in 0..<petals*2 {
                    let angle = Double(i)*Double.pi/Double(petals)+Double.pi/2
                    let radius = d * (i%2 == 0 ? 0.62 : 0.43)
                    let point = NSPoint(x:cos(angle)*radius,y:sin(angle)*radius)
                    if i==0 { tile.move(to:point) } else { tile.line(to:point) }
                }
                tile.close()
                tile.lineJoinStyle = .round
            }
            color.set(); tile.fill()
            NSGradient(starting:.white.withAlphaComponent(0.38),ending:.black.withAlphaComponent(0.08))!.draw(in:tile,angle:-90)
            NSColor.white.withAlphaComponent(0.8).set(); tile.lineWidth=d*0.045; tile.stroke()
            if pop.colorLesson,let caption = pop.caption {
                // Solid swatch with a readable color name rather than a random hue.
                NSColor(hex:pop.hue).set(); tile.fill()
                NSColor.white.setStroke(); tile.stroke()
                label(caption,0,0,d*0.22,[0xffd747,0xf78630,0xf66ba8].contains(pop.hue) ? NSColor(hex:0x252038) : .white,maxWidth:d*0.8)
            } else {
                label(pop.glyph,0,pop.caption == nil ? 0 : d*0.09,d*(pop.style >= 2 ? 0.51 : 0.63),maxWidth:d*0.83)
                if let caption = pop.caption { label(caption,0,-d*0.29,d*0.17,maxWidth:d*0.8) }
            }
            NSGraphicsContext.restoreGraphicsState()
        }
        NSColor(hex:0x192048).withAlphaComponent(0.86).set()
        NSBezierPath(roundedRect:NSRect(x:bounds.midX-83,y:14,width:166,height:36),xRadius:18,yRadius:18).fill()
        NSBezierPath(ovalIn:corner).fill()
        label("HOLD",corner.midX,corner.midY,11)
        let ring = NSBezierPath()
        ring.appendArc(withCenter:NSPoint(x:corner.midX,y:corner.midY),radius:25,
                       startAngle:90,endAngle:90-360*fraction,clockwise:true)
        NSColor.white.set(); ring.lineWidth=4
        if fraction>0 { ring.stroke() }
        let score = activity?.progressLabel ?? ""
        label(score.isEmpty ? "✦  \(language.numberGlyph(count))" : score,bounds.midX,32,score.isEmpty ? 18 : 14)
        if celebrateEnabled, !isCalm, !isActivity, let celebration, now-celebration < 2.1 {
            let rect = NSRect(x:bounds.midX-130,y:bounds.height*0.75,width:260,height:70)
            NSColor(hex:0x252b53).withAlphaComponent(0.93).set()
            NSBezierPath(roundedRect:rect,xRadius:28,yRadius:28).fill()
            label(language.translated("★  \(celebrationCount) pops!  ★","★  \(celebrationCount) pogodaka!  ★","★  \(language.numberGlyph(celebrationCount))  ★"),rect.midX,rect.midY+10,25,NSColor(hex:0xffdc69),maxWidth:240)
            label(language.translated("Wonderful!","Bravo!","رائع!"),rect.midX,rect.midY-17,16)
        }
        if pinVisible { drawPIN() }
    }
}


private func ovalSpark(_ x:Double,_ y:Double,_ r:Double,_ ctx:CGContext) {
    ctx.fillEllipse(in:CGRect(x:x-0.45*r,y:y-1.7*r,width:0.9*r,height:3.4*r))
    ctx.fillEllipse(in:CGRect(x:x-1.7*r,y:y-0.45*r,width:3.4*r,height:0.9*r))
}
