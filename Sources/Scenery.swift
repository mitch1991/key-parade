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
    // Every moving prop uses the same scene clock. Passing zero freezes all
    // motion, including the small ambient characters, in a repeatable frame.
    func travel(_ speed:Double,_ offset:Double,_ span:Double = 1200) -> Double {
        (time*speed+offset).truncatingRemainder(dividingBy:span)-100
    }
    func sprite(_ glyph:String,_ x:Double,_ y:Double,_ size:Double,_ phase:Double = 0,_ tilt:Double = 0.1) {
        ctx.saveGState()
        ctx.translateBy(x:x,y:y+sin(time*1.45+phase)*8)
        ctx.rotate(by:sin(time*1.2+phase)*tilt)
        label(glyph,0,0,size)
        ctx.restoreGState()
    }
    func box(_ x:Double,_ y:Double,_ w:Double,_ h:Double,_ color:Int,_ radius:Double = 5) {
        NSColor(hex:color).set()
        NSBezierPath(roundedRect:NSRect(x:x,y:y,width:w,height:h),xRadius:radius,yRadius:radius).fill()
    }
    func line(_ a:CGPoint,_ b:CGPoint,_ color:Int,_ width:Double) {
        ctx.setStrokeColor(NSColor(hex:color).cgColor); ctx.setLineWidth(width); ctx.setLineCap(.round)
        ctx.move(to:a); ctx.addLine(to:b); ctx.strokePath()
    }
    let drift = sin(time*0.35)*24
    switch world.name {
    case "Daydream","Kawaii":
        let pink = world.name == "Kawaii"
        for i in 0..<12 {
            let a = Double(i)*Double.pi/6+time*0.085
            line(CGPoint(x:843+76*cos(a),y:480+76*sin(a)),CGPoint(x:843+94*cos(a),y:480+94*sin(a)),0xffdf74,5)
        }
        disc(843,480,85,0xffec89,0.32); disc(843,480,65,0xffde6a); face(843,480,65)
        rainbow(246+drift,307,190)
        cloud(655-drift,415,0.73); cloud(936+drift,282,1.1)
        hills(141,pink ? 0xffdaeb : 0x89dda9)
        hills(83,pink ? 0xfba8d0 : 0x43bc98,230)
        for i in 0..<13 {
            sprite(pink ? ["🍭","🍓","🌸"][i%3] : ["🌼","🌷","🌱"][i%3],Double(i*83),58+27*sin(Double(i)),40,Double(i),0.16)
        }
        sprite(pink ? "🦄" : "🐝",travel(23,160),180+32*sin(time*0.7),pink ? 88 : 54,1.2)
        sprite(pink ? "💖" : "🦋",travel(17,750),365+35*sin(time*0.92),54,2.8)
        sprite("🐦",travel(13,390),525,45,3)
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
        sprite("🚀",travel(34,390),230+66*sin(time*0.44),82,0,0.24)
        sprite("🛸",travel(20,830),365+40*sin(time*0.56),74,2)
        let cometX = travel(55,280)
        line(CGPoint(x:cometX-72,y:515),CGPoint(x:cometX,y:490),0xb8c9ff,6)
        sprite("☄️",cometX,490,51,1)
        sprite("👨‍🚀",610+35*sin(time*0.51),160,75,2.6,0.2)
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
        if sea {
            for (i,fish) in ["🐠","🐟","🐬","🐢","🐡"].enumerated() {
                sprite(fish,travel(22+Double(i)*5,Double(i*233)),140+Double(i%3)*102+23*sin(time*0.8+Double(i)),[76.0,60,100,72,58][i],Double(i),0.12)
            }
            sprite("🦀",170+48*sin(time*0.66),85,64,2)
        } else {
            sprite("🫧",travel(18,190),270+55*sin(time*0.6),100,1)
            sprite("🐳",travel(13,650),170,85,2)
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
            polygon([(x,y),(x+67,y-2),(x+32,y-64+6*sin(time+Double(i)))],candy[i%6])
        }
        for i in 0..<5 {
            sprite(["🎈","🎁","⭐️","🎈","🪩"][i],120+Double(i)*190+18*sin(time*0.6+Double(i)),180+Double(i%2)*135,78,Double(i),0.23)
        }
    case "Jungle":
        hills(210,0x258a77); hills(112,0x126454,160)
        for i in 0...10 {
            let x = Double(i)*100
            oval(x,600,175,165+115*cos(Double(i)),0x107254)
            oval(x,624,160,154+100*sin(Double(i)),0x38b86b)
            label(["🌿","🌺","🌱"][i%3],x,58+24*sin(x),103)
        }
        sprite("🦜",travel(24,260),412+44*sin(time*0.57),96,2,0.18)
        sprite("🐒",864+30*sin(time*0.65),171,109,0.7,0.22)
        sprite("🦋",travel(29,690),305+55*sin(time*0.8),55,1.2)
        sprite("🐯",travel(12,100),122,87,0.5,0.05)
        sprite("🐸",475,138,62,1.5)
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
            sprite("⛄️",143,131,125,0.7,0.07); sprite("🌲",914,142,165,2,0.03)
            sprite("🐧",travel(17,320),119,82,1.2,0.18)
            sprite("🛷",travel(31,730),174+27*sin(time*0.7),68,2.7,0.15)
        } else {
            sprite("🦕",travel(11,250),155,153,1,0.06)
            sprite("🦖",travel(15,850),111,107,3,0.08)
            sprite("🦋",travel(26,520),320+45*sin(time*0.9),50,1.3)
            for i in 0..<5 {
                let a = (time*0.25+Double(i)*0.2).truncatingRemainder(dividingBy:1)
                disc(565+20*sin(a*5),355+a*70,8+a*14,0xffecd2,(1-a)*0.35)
            }
        }
    case "Fireflies":
        stars()
        disc(811,481,73,0xffedac); disc(837,501,63,world.sky)
        hills(231,0x175166); hills(148,0x103646,170); hills(65,0x092436)
        for i in 1...32 {
            let x = Double(i*239%997)+19*sin(time+Double(i))
            let y = Double(i*i*23%340)+12*cos(time+Double(i))
            for r in [21.0,14,9,5] { disc(x,y,r,0xffe474,r==5 ? 0.9 : 0.12) }
        }
        sprite("🦉",685+18*sin(time*0.5),300,75,2,0.1)
        sprite("🦊",travel(12,220),107,70,1,0.07)
        sprite("🦋",travel(19,750),210+30*sin(time*0.7),52,3)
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
        sprite("🦅",travel(26,410),540+20*sin(time*0.6),64,2)
        sprite("🪁",travel(17,880),390+42*sin(time*0.7),62,3,0.22)
    case "Farm":
        disc(828,479,66,0xffd469); face(828,479,58)
        cloud(travel(8,300),478,0.82); cloud(travel(10,830),395,1.05)
        hills(206,0x8dcc69); hills(112,0x53a65e,190)
        box(280,142,260,181,0xda5658,9)
        polygon([(248,315),(410,438),(572,315)],0x873b54)
        box(372,142,76,109,0xfde0b4,8); box(305,252,49,45,0xffd389,5); box(468,252,49,45,0xffd389,5)
        line(CGPoint(x:372,y:142),CGPoint(x:448,y:251),0xc18c62,5)
        line(CGPoint(x:448,y:142),CGPoint(x:372,y:251),0xc18c62,5)
        for x in stride(from:20.0,to:990,by:57) { box(x,106,13,62,0xffe6b4,3) }
        line(CGPoint(x:0,y:131),CGPoint(x:1000,y:131),0xffe6b4,9)
        sprite("🐮",travel(12,180),105,90,1,0.06)
        sprite("🐑",travel(16,690),145,75,2,0.1)
        sprite("🐔",travel(20,510),78,64,3,0.14)
        sprite("🚜",travel(19,910),75,85,0.4,0.03)
        sprite("🐦",travel(30,410),520,45,1.6)
    case "Construction":
        cloud(travel(9,260),490,1.0); cloud(travel(11,780),435,0.8)
        hills(142,0xd4ba88); hills(75,0xc79863,180)
        for i in 0..<4 {
            let x = 535+Double(i)*105, h = 130+Double(i%3)*44
            box(x,120,84,h,0xb0a6a6,3)
            for row in 0..<3 where Double(row)*35+35<h { box(x+15,140+Double(row)*35,54,21,0xf8da85,3) }
        }
        box(188,105,23,374,0xf3b537,4); box(180,469,460,15,0xf3b537,4)
        for y in stride(from:124.0,to:460,by:43) { line(CGPoint(x:188,y:y),CGPoint(x:211,y:y+37),0xaa7632,3) }
        let hook = 438+120*sin(time*0.3)
        let lower = 312+53*sin(time*0.7)
        line(CGPoint(x:hook,y:468),CGPoint(x:hook,y:lower),0x544e5f,3)
        box(hook-31,lower-34,62,30,0xf8a745,4); line(CGPoint(x:hook,y:lower),CGPoint(x:hook-23,y:lower-6),0x544e5f,3)
        for i in 0..<7 { sprite("🚧",70+Double(i)*143,42,54,Double(i),0.03) }
        sprite("🚛",travel(22,170),104,104,0.4,0.03)
        sprite("🚜",travel(14,760),128,108,1.8,0.04)
    case "Candyland":
        disc(810,489,72,0xffde86); face(810,489,65)
        cloud(travel(10,250),495,0.94); cloud(travel(12,880),376,1.1)
        hills(194,0xe5a3e9); hills(100,0xff8fba,220)
        for i in 0..<7 {
            let x = 80+Double(i)*146, y = 144+Double(i%3)*40
            line(CGPoint(x:x,y:y-85),CGPoint(x:x,y:y),0xfff0c8,12)
            disc(x,y,52,candy[i%candy.count]); disc(x,y,35,0xfff1d5); disc(x,y,20,candy[i%candy.count])
            let a = time*0.53+Double(i)
            disc(x+28*cos(a),y+28*sin(a),7,0xffffff)
        }
        sprite("🧁",travel(14,260),96,85,1)
        sprite("🍩",travel(19,780),145,79,2,0.2)
        sprite("🍬",travel(26,450),416+28*sin(time*0.65),59,3,0.27)
        sprite("🍦",830,92,83,2,0.16)
    case "Train Town":
        cloud(travel(10,230),470,1.0); cloud(travel(7,850),415,0.7)
        hills(207,0x82c88e); hills(121,0x51a97e,160)
        for i in 0..<4 {
            let x = 90+Double(i)*218
            box(x,178,121,101,[0xf8cb83,0xffc0b1,0x9fd2df,0xf5d5a2][i],5)
            polygon([(x-13,279),(x+61,337+Double(i%2)*20),(x+134,279)],0x8c6271)
            box(x+49,178,27,57,0x8c6271,3); box(x+13,242,30,27,0xfff2c6,3)
        }
        box(0,55,1000,47,0x87665a,0)
        for x in stride(from:0.0,to:1000,by:46) { box(x,42,16,73,0x654e53,3) }
        line(CGPoint(x:0,y:57),CGPoint(x:1000,y:57),0xece0da,6)
        line(CGPoint(x:0,y:99),CGPoint(x:1000,y:99),0xece0da,6)
        let train = travel(34,480,1500)
        for i in 0..<3 {
            let x = train-Double(i)*116
            box(x,113,101,72,candy[(i+2)%candy.count],10)
            box(x+12,139,34,32,0xffefc6,5)
            if i == 0 { box(x+59,185,23,29,0x3d465f,2) }
            else { box(x+53,139,34,32,0xffefc6,5) }
            for wheel in [x+23,x+78] {
                disc(wheel,109,17,0x3c4255)
                let angle = time*1.7
                line(CGPoint(x:wheel-11*cos(angle),y:109-11*sin(angle)),CGPoint(x:wheel+11*cos(angle),y:109+11*sin(angle)),0xffd7a2,4)
            }
        }
        for i in 0..<5 {
            let t = (time*0.4+Double(i)*0.2).truncatingRemainder(dividingBy:1)
            disc(train+70-47*t,223+t*80,8+14*t,0xffffff,(1-t)*0.62)
        }
        sprite("🐦",travel(28,220),517,46,1)
    case "Beach":
        disc(827,490,70,0xffd763); face(827,490,64)
        cloud(travel(10,250),487,0.9); cloud(travel(13,740),426,0.72)
        box(0,138,1000,237,0x36c5d7,0)
        for row in 0..<5 {
            let y = 155+Double(row)*45
            for i in 0..<10 { oval(Double(i*112)+21*sin(time*0.9+Double(row)),y+6*sin(time*1.2+Double(i)),78,5,white,0.48) }
        }
        hills(97,0xffdf9b)
        for i in 0..<5 { sprite(["🐚","⭐️","🐚","🪸","🐚"][i],85+Double(i)*195,32,37,Double(i),0.025) }
        sprite("⛵️",travel(12,820),317+14*sin(time*0.9),92,1.2,0.17)
        sprite("🐬",travel(25,250),235+38*sin(time*0.8),87,2,0.18)
        sprite("🦀",travel(17,390),94,75,1,0.1)
        sprite("🏖️",830,105,121,3,0.04)
        sprite("🐦",travel(37,100),521,48,2.5)
    case "Christmas Village":
        stars(); disc(824,486,62,0xffebbe); disc(847,507,54,world.sky)
        hills(190,0x718ebf); hills(99,0xe0eeff,180)
        for i in 0..<4 {
            let x = 80+Double(i)*230
            box(x,132,145,121,[0xae6376,0x7f86b2,0x9e789c,0x678d9b][i],6)
            polygon([(x-17,253),(x+72,326),(x+162,253)],0xf7faff)
            for j in 0..<2 { box(x+25+Double(j)*70,195,30,31,0xffda82,4) }
            box(x+61,132,27,49,0x574967,4)
        }
        for i in 0..<8 {
            let x = 38+Double(i)*135
            sprite("🎄",x,91+Double(i%2)*24,87,Double(i),0.04)
            disc(x,116+Double(i%2)*24,5,0xffe076,0.72+0.17*sin(time*0.65+Double(i)))
        }
        for i in 0..<68 {
            let x = Double(i*337%997)+18*sin(time*0.5+Double(i))
            let y = 620-(Double(i*i*43)+time*18).truncatingRemainder(dividingBy:640)
            disc(x,y,Double(i%3+1),white,0.87)
        }
        sprite("🛷",travel(23,380),380+30*sin(time*0.6),86,1,0.12)
        sprite("🦌",travel(14,840),146,81,2,0.08)
        sprite("⛄️",445,83,80,3,0.04)
    case "Rainbow Road":
        stars()
        for (i,c) in candy.enumerated() {
            let x = Double(i)*200-100
            polygon([(500,323),(x,0),(x+202,0)],c)
        }
        rainbow(500,307,240)
        cloud(122+drift,153,1.5); cloud(856-drift,196,1.3)
        for i in 0..<4 {
            let z = (time*0.1+Double(i)*0.25).truncatingRemainder(dividingBy:1)
            let x = 500+(Double(i)-1.5)*135*z
            sprite(["🚗","🚕","🏎️","🚌"][i],x,305-285*z,36+84*z,Double(i),0.06)
        }
        sprite("🛸",travel(24,730),490,68,2)
    default: break
    }
}
