import Cocoa

// Illustrated on a 1000 × 600 canvas. All positions are measured from the lower left.
func scenery(_ world: World, in bounds: NSRect, time: Double) {
    let ctx = NSGraphicsContext.current!.cgContext
    ctx.saveGState()
    defer { ctx.restoreGState() }
    ctx.clip(to:bounds)
    ctx.translateBy(x:bounds.minX,y:bounds.minY)
    ctx.scaleBy(x:bounds.width/1000,y:bounds.height/600)
    let frame = NSRect(x:0,y:0,width:1000,height:600)
    NSGradient(starting:NSColor(hex:world.sky),ending:NSColor(hex:world.horizon))!.draw(in:frame,angle:-90)
    let white = 0xffffff
    func oval(_ x:Double,_ y:Double,_ w:Double,_ h:Double,_ c:Int,_ alpha:Double = 1) {
        NSColor(hex:c).withAlphaComponent(alpha).set()
        ctx.fillEllipse(in:CGRect(x:x-w/2,y:y-h/2,width:w,height:h))
    }
    func disc(_ x:Double,_ y:Double,_ r:Double,_ c:Int,_ a:Double = 1) {
        oval(x,y,2*r,2*r,c,a)
    }
    func polygon(_ points:[(Double,Double)],_ c:Int,_ alpha:Double = 1) {
        ctx.beginPath()
        for (i,p) in points.enumerated() {
            let v = CGPoint(x:p.0,y:p.1)
            if i == 0 { ctx.move(to:v) } else { ctx.addLine(to:v) }
        }
        ctx.closePath()
        NSColor(hex:c).withAlphaComponent(alpha).set()
        ctx.fillPath()
    }
    func hills(_ base:Double,_ c:Int,_ offset:Double = 0) {
        for j in -1...3 {
            let x = Double(j)*410+offset
            oval(x,-50,690,base*2+100+40*sin(x),c)
        }
    }
    func cloud(_ x:Double,_ y:Double,_ s:Double) {
        oval(x,y,160*s,38*s,white)
        disc(x-35*s,y+10*s,27*s,white)
        disc(x+5*s,y+21*s,37*s,white)
        disc(x+41*s,y+8*s,24*s,white)
    }
    func face(_ x:Double,_ y:Double,_ s:Double) {
        for sign in [-1.0,1.0] {
            oval(x+sign*0.31*s,y,0.105*s,0.16*s,0x392552)
            oval(x+sign*0.5*s,y-0.16*s,0.23*s,0.12*s,0xff7490,0.75)
        }
        ctx.move(to:CGPoint(x:x-s*0.12,y:y-s*0.13))
        ctx.addQuadCurve(to:CGPoint(x:x+s*0.12,y:y-s*0.13),control:CGPoint(x:x,y:y-s*0.34))
        NSColor(hex:0x392552).setStroke()
        ctx.setLineWidth(s*0.05); ctx.setLineCap(.round); ctx.strokePath()
    }
    func rainbow(_ x:Double,_ y:Double,_ radius:Double) {
        for (i,c) in [0xff658b,0xff9e54,0xffde68,0x56dfb2,0x50b9ff,0xa491ff].enumerated() {
            NSColor(hex:c).setStroke()
            ctx.setLineWidth(radius*0.091)
            ctx.addArc(center:CGPoint(x:x,y:y),radius:radius*(1-Double(i)*0.087),
                       startAngle:0,endAngle:.pi,clockwise:false)
            ctx.strokePath()
        }
        cloud(x-radius*0.78,y,0.83); cloud(x+radius*0.78,y,0.83)
    }
    func stars() {
        for i in 1...100 {
            let x = Double(i*337%997), y = Double(i*i*71%599)
            let a = 0.65+0.32*sin(time*1.6+Double(i))
            disc(x,y,Double(i%3)+0.6,white,a)
            if i%6==0 { oval(x,y,3,17,white,a); oval(x,y,13,3,white,a) }
        }
    }
    let drift = sin(time*0.35)*24
    switch world.name {
    case "Daydream","Kawaii":
        let pink = world.name == "Kawaii"
        disc(843,480,85,0xffec89,0.32); disc(843,480,65,0xffde6a); face(843,480,65)
        rainbow(246+drift,307,190)
        cloud(655-drift,415,0.73); cloud(936+drift,282,1.1)
        hills(141,pink ? 0xffdaeb : 0x89dda9)
        hills(83,pink ? 0xfba8d0 : 0x43bc98,230)
        for i in 0..<13 {
            label(pink ? ["🍭","🍓","🌸"][i%3] : ["🌼","🌷","🌱"][i%3],Double(i*83),58+27*sin(Double(i)),40)
        }
    case "Space":
        stars()
        disc(824,446,96,0x6353c4,0.36); disc(824,446,76,0xffa06f)
        ctx.saveGState(); ctx.translateBy(x:824,y:446); ctx.rotate(by:0.32)
        NSColor(hex:0xffd582).setStroke(); ctx.setLineWidth(14)
        ctx.strokeEllipse(in:CGRect(x:-129,y:-18,width:258,height:36))
        ctx.restoreGState()
        disc(173,375,49,0x90dbff); face(173,375,46)
        oval(495,-216,1330,658,0x7775ca)
        for i in 0..<8 { oval(Double(i*139),46+30*sin(Double(i)),88,19,0x514fa3) }
    case "Bubbles","Underwater":
        let sea = world.name == "Underwater"
        if sea {
            for i in 0...5 {
                let x = Double(i)*210
                polygon([(x,600),(x+46,600),(x-125,60),(x-310,60)],white,0.07)
            }
            hills(83,0x297c93); hills(45,0xffc98a,180)
            for i in 0...9 { label(["🪸","🌿","🐚"][i%3],Double(i*112),60+25*cos(Double(i)),78) }
        }
        for i in 1...24 {
            let x = Double(i*313%997)+sin(time+Double(i))*11
            let y = (Double(i*i*53)+time*Double(9+i%9)).truncatingRemainder(dividingBy:760)-80
            let r = Double(i*i*13%61+14)*(sea ? 0.32 : 1)
            disc(x,y,r,white,0.11)
            NSColor.white.withAlphaComponent(0.48).setStroke(); ctx.setLineWidth(2)
            ctx.strokeEllipse(in:CGRect(x:x-r,y:y-r,width:r*2,height:r*2))
            oval(x-r*0.38,y+r*0.56,r*0.34,r*0.19,white,0.82)
            if !sea && i%4==0 { face(x,y,r) }
        }
    case "Confetti":
        for i in 0..<88 {
            let x = Double(i*317%997)+drift
            let y = 620-(Double(i*i*43)+time*28).truncatingRemainder(dividingBy:640)
            ctx.saveGState(); ctx.translateBy(x:x,y:y); ctx.rotate(by:time+Double(i))
            NSColor(hex:candy[i%6]).set(); ctx.fill(CGRect(x:-4,y:-9,width:8,height:18))
            ctx.restoreGState()
        }
        for i in 0..<16 {
            let x = Double(i)*67
            let y = 590-97*sin(x/1000*Double.pi)
            polygon([(x,y),(x+67,y-2),(x+32,y-64)],candy[i%6])
        }
    case "Jungle":
        hills(210,0x258a77); hills(112,0x126454,160)
        for i in 0...10 {
            let x = Double(i)*100
            oval(x,600,175,165+115*cos(Double(i)),0x107254)
            oval(x,624,160,154+100*sin(Double(i)),0x38b86b)
            label(["🌿","🌺","🌱"][i%3],x,58+24*sin(x),103)
        }
        label("🦜",160+drift,412,96); label("🐒",864,171,109)
    case "Snow Peaks","Dino Valley":
        let snow = world.name == "Snow Peaks"
        disc(768,473,68,snow ? 0xfff2cb : 0xffcb62)
        for j in 0...4 {
            let x = Double(j)*267
            let h = 299+108*sin(Double(j)*4)
            polygon([(x-303,0),(x,h),(x+303,0)],snow ? 0x718dc3 : 0xb47263)
            polygon([(x-91,h*0.7),(x,h),(x+91,h*0.7),(x+21,h*0.79),(x-12,h*0.68),(x-46,h*0.8)],snow ? white : 0xff8e47)
        }
        hills(132,snow ? 0xaad6f9 : 0x72ad69); hills(81,snow ? 0xe3f5ff : 0x458756,160)
        if snow {
            for i in 1...79 {
                disc(Double(i*317%997)+drift,610-(Double(i*i*29)+time*24).truncatingRemainder(dividingBy:620),Double(i%4+1),white,0.85)
            }
            label("⛄️",143,131,125); label("🌲",914,142,165)
        } else {
            label("🦕",149,155,153); label("🦖",858,111,107)
        }
    case "Fireflies":
        stars()
        disc(811,481,73,0xffedac); disc(837,501,63,world.sky)
        hills(231,0x175166); hills(148,0x103646,170); hills(65,0x092436)
        for i in 1...32 {
            let x = Double(i*239%997)+19*sin(time+Double(i))
            let y = Double(i*i*23%340)+12*cos(time+Double(i))
            for r in [21.0,14,9,5] { disc(x,y,r,0xffe474,r==5 ? 1 : 0.12) }
        }
    case "Balloon Ride":
        cloud(106+drift,347,1.2); cloud(756-drift,484,0.9)
        hills(116,0xc28bc1); hills(60,0x86559e,150)
        for i in 0...2 {
            let x = [235.0,595,876][i]+drift
            let y = [439.0,205,332][i]+19*sin(time+Double(i))
            let r = [76.0,43,59][i]
            polygon([(x-r*0.45,y-r*0.6),(x+r*0.45,y-r*0.6),(x+r*0.19,y-r*1.51),(x-r*0.19,y-r*1.51)],0x9c4a49)
            for j in 0...2 { oval(x,y,r*(2-Double(j)*0.65),r*2.1,[candy[i*2],0xffefc3,candy[i*2]][j]) }
            face(x,y,r)
        }
    default: // Rainbow Road
        stars()
        for (i,c) in candy.enumerated() {
            let x = Double(i)*200-100
            polygon([(500,323),(x,0),(x+202,0)],c)
        }
        rainbow(500,307,240)
        cloud(122+drift,153,1.5); cloud(856-drift,196,1.3)
    }
}
