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
    World("Rainbow Road",0x45248b,0xff83b6,"🌈🚗🚕🚙🏎️🚌🛵")
]
let candy = [0xff526e,0xffb534,0x27c9a2,0x4888ff,0xb577ee,0xf868b6]
extension NSColor {
    convenience init(hex:Int) {
        self.init(srgbRed:CGFloat(hex>>16)/255,green:CGFloat((hex>>8)&255)/255,
                  blue:CGFloat(hex&255)/255,alpha:1)
    }
}
func label(_ text:String, _ x:CGFloat, _ y:CGFloat, _ size:CGFloat, _ color:NSColor = .white) {
    let font = NSFont.systemFont(ofSize:size,weight:.black)
    let rounded = NSFont(descriptor:font.fontDescriptor.withDesign(.rounded) ?? font.fontDescriptor,size:size)!
    let attrs:[NSAttributedString.Key:Any] = [.font:rounded,.foregroundColor:color]
    let s = text.size(withAttributes:attrs)
    text.draw(at:NSPoint(x:x-s.width/2,y:y-s.height/2),withAttributes:attrs)
}
struct Pop {
    let style = Int.random(in:0..<5)
    let birth:Double, point:NSPoint, glyph:String, hue:Int, tilt:Double, diameter:Double
}
final class Stage: NSView {
    var world = worlds[0]
    var motion = true
    var mode = 0
    var lifetime = 2.6
    var pops = [Pop]()
    var hold = Hold()
    var fraction = 0.0
    var count = 0
    var onClick: (NSPoint)->Void = { _ in }
    var corner:NSRect { NSRect(x:20,y:bounds.height-76,width:56,height:56) }
    func add(_ code:Int, at point:NSPoint? = nil, now:Double) {
        let d = min(180,min(bounds.height,bounds.width)*0.22) * Double.random(in:0.69...1)
        let p = point ?? NSPoint(x:Double.random(in:d*0.6...bounds.width-d*0.6),
                                 y:Double.random(in:d*0.6...bounds.height-d*0.9))
        let mapped = keyNames[code]
        let glyph: String
        switch mode {
        case 1: glyph = mapped.flatMap { $0.allSatisfy(\.isLetter) ? $0 : nil } ?? String("ABCDEFGHIJKLMNOPQRSTUVWXYZ".randomElement()!)
        case 2: glyph = mapped.flatMap { $0.allSatisfy(\.isNumber) ? $0 : nil } ?? String(Int.random(in:0...9))
        case 3: glyph = world.friends.randomElement()!
        default: glyph = mapped ?? world.friends.randomElement()!
        }
        pops.append(Pop(birth:now,point:p,glyph:glyph,hue:candy.randomElement()!,
                        tilt:Double.random(in:-0.3...0.3),diameter:d))
        if pops.count > 42 { pops.removeFirst() }
        needsDisplay = true
    }
    override func mouseDown(with event:NSEvent) {
        let p = convert(event.locationInWindow,from:nil)
        if corner.contains(p) { hold.start = ProcessInfo.processInfo.systemUptime }
        else { onClick(p) }
    }
    override func mouseUp(with event:NSEvent) { hold.start = nil }
    override func mouseDragged(with event:NSEvent) {
        if !corner.contains(convert(event.locationInWindow,from:nil)) { hold.start = nil }
    }
    override func rightMouseDown(with event:NSEvent) { onClick(convert(event.locationInWindow,from:nil)) }
    override func draw(_ dirtyRect:NSRect) {
        let now = ProcessInfo.processInfo.systemUptime
        scenery(world,in:bounds,time:motion ? now : 0)
        for pop in pops {
            let t = max(0,min(1,(now-pop.birth)/lifetime))
            let scale = motion ? min(1,t*17)+0.13*sin(min(1,t*6)*Double.pi) : 1
            let d = pop.diameter*scale
            if d<2 { continue }
            NSGraphicsContext.saveGraphicsState()
            let ctx = NSGraphicsContext.current!.cgContext
            ctx.translateBy(x:pop.point.x,y:pop.point.y+(motion ? t*64 : 0))
            ctx.rotate(by:motion ? pop.tilt * (1 + sin(t * 5)) : 0)
            ctx.setAlpha(min(1,(1-t)*5))
            let color = NSColor(hex:pop.hue)
            for i in 0..<8 {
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
            label(pop.glyph,0,0,d*(pop.style >= 2 ? 0.51 : 0.63))
            NSGraphicsContext.restoreGraphicsState()
        }
        NSColor(hex:0x192048).withAlphaComponent(0.86).set()
        NSBezierPath(roundedRect:NSRect(x:bounds.midX-55,y:14,width:110,height:36),xRadius:18,yRadius:18).fill()
        NSBezierPath(ovalIn:corner).fill()
        label("HOLD",corner.midX,corner.midY,11)
        let ring = NSBezierPath()
        ring.appendArc(withCenter:NSPoint(x:corner.midX,y:corner.midY),radius:25,
                       startAngle:90,endAngle:90-360*fraction,clockwise:true)
        NSColor.white.set(); ring.lineWidth=4
        if fraction>0 { ring.stroke() }
        label("✦  \(count)",bounds.midX,32,18)
    }
}


private func ovalSpark(_ x:Double,_ y:Double,_ r:Double,_ ctx:CGContext) {
    ctx.fillEllipse(in:CGRect(x:x-0.45*r,y:y-1.7*r,width:0.9*r,height:3.4*r))
    ctx.fillEllipse(in:CGRect(x:x-1.7*r,y:y-0.45*r,width:3.4*r,height:0.9*r))
}
