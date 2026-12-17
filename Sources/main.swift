import SwiftUI
import ApplicationServices
import Carbon.HIToolbox

final class Settings: ObservableObject {
    @Published var theme = -1
    @Published var sound = true
    @Published var motion = !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    @Published var demo = true
    @Published var length = 0
    @Published var message = ""
    @Published var trusted = AXIsProcessTrusted()
    var world: World {
        let hour = Calendar.current.component(.hour,from:Date())
        return worlds[theme >= 0 ? theme : ((7..<19).contains(hour) ? 0 : 3)]
    }
}

struct Home: View {
    @ObservedObject var settings: Settings
    let start: ()->Void
    var body: some View {
        VStack(spacing:18) {
            HStack(spacing:11) {
                ForEach(0..<5) { i in
                    Text(["A","★","3","♥","B"][i])
                        .font(.system(size:37,weight:.black,design:.rounded))
                        .frame(width:62,height:66)
                        .background(Color(nsColor:NSColor(hex:candy[i])),in:RoundedRectangle(cornerRadius:18))
                        .shadow(color:.black.opacity(0.25),radius:0,y:5)
                        .rotationEffect(.degrees(Double([ -12,6,-5,10,-8 ][i])))
                        .offset(y:i%2==0 ? 0 : -9)
                }
            }.padding(.top,15)
            Text("Key Parade").font(.system(size:52,weight:.black,design:.rounded))
            Text("Press any key or click to make music and colorful shapes.").font(.system(size:16,weight:.medium))
            VStack(spacing:16) {
                HStack {
                    Picker("World",selection:$settings.theme) {
                        Text("Day / Night").tag(-1)
                        ForEach(worlds.indices,id:\.self) { i in Text(worlds[i].name).tag(i) }
                    }
                    Picker("Duration",selection:$settings.length) {
                        Text("Normal").tag(0)
                        Text("Longer").tag(1)
                        Text("Extra long").tag(2)
                    }
                }
                HStack(spacing:24) {
                    Toggle("Sound",isOn:$settings.sound)
                    Toggle("Motion",isOn:$settings.motion)
                    Toggle("Idle demo",isOn:$settings.demo)
                }.toggleStyle(.switch).controlSize(.small)
            }.padding(20).background(.white.opacity(0.09),in:RoundedRectangle(cornerRadius:20))
            Button(action:start) {
                Text(settings.trusted ? "▶   Start" : "Enable Accessibility")
                    .font(.system(size:21,weight:.bold,design:.rounded))
                    .foregroundStyle(Color(nsColor:NSColor(hex:0x192048)))
                    .frame(width:270,height:56)
                    .background(Color(nsColor:NSColor(hex:0xffdc69)),in:Capsule())
            }.buttonStyle(.plain)
            Text("To stop, hold the mouse on HOLD in the top-left for 2 seconds.")
                .font(.system(size:14,weight:.semibold))
            Text(settings.message.isEmpty ? (settings.trusted ?
                 "Keep an adult nearby. macOS may still handle protected shortcuts and power controls." :
                 "Allow Key Parade in System Settings → Privacy & Security → Accessibility.\nReturn here and click Start. Key presses stay on this Mac.") : settings.message)
                .font(.system(size:13)).foregroundStyle(.white.opacity(0.8))
                .multilineTextAlignment(.center).frame(height:42)
        }.padding(32).frame(width:640,height:590)
        .foregroundStyle(.white).preferredColorScheme(.dark)
        .background(LinearGradient(colors:[Color(nsColor:NSColor(hex:0x34316e)),Color(nsColor:NSColor(hex:0x121735))],startPoint:.topLeading,endPoint:.bottomTrailing))
    }
}

final class PlayWindow:NSWindow {
    override var canBecomeKey:Bool { true }
    override var canBecomeMain:Bool { true }
    override func performKeyEquivalent(with event:NSEvent) -> Bool { true }
    override func sendEvent(_ event:NSEvent) {
        switch event.type {
        case .keyDown,.keyUp,.flagsChanged: return
        default: super.sendEvent(event)
        }
    }
}
final class App:NSObject, NSApplicationDelegate {
    let settings = Settings()
    let keyboard = Keyboard()
    lazy var sounds = Chimes()
    var home:NSWindow!
    var screens = [PlayWindow]()
    var stage:Stage?
    var timer:Timer?
    var last = 0.0
    var lastAudio = 0.0
    var lastFrame = 0.0
    var now:Double { ProcessInfo.processInfo.systemUptime }

    func applicationDidFinishLaunching(_ notification:Notification) {
        NSApp.setActivationPolicy(.regular)
        let menu = NSMenu()
        let item = menu.addItem(withTitle:"Key Parade",action:nil,keyEquivalent:"")
        item.submenu = NSMenu()
        item.submenu?.addItem(withTitle:"Quit Key Parade",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        NSApp.mainMenu = menu
        home = NSWindow(contentRect:NSRect(x:0,y:0,width:640,height:590),
                        styleMask:[.titled,.closable,.miniaturizable],backing:.buffered,defer:false)
        home.title = "Key Parade"
        home.isReleasedWhenClosed = false
        home.contentView = NSHostingView(rootView:Home(settings:settings) { [weak self] in self?.start() })
        home.center()
        if CommandLine.arguments.contains("--smoke-test") {
            home.contentView?.layoutSubtreeIfNeeded()
            let preview = Stage(frame:NSRect(x:0,y:0,width:800,height:600))
            let image = NSImage(size:preview.bounds.size)
            image.lockFocus()
            for world in worlds {
                preview.world = world
                for code in 0..<100 { preview.add(code,now:now-0.4) }
                precondition(preview.pops.count == 42)
                preview.draw(preview.bounds)
            }
            image.unlockFocus()
            if CommandLine.arguments.contains("--gallery") {
                let sheet = NSImage(size:NSSize(width:1200,height:1080))
                sheet.lockFocus()
                NSColor(hex:0x191734).set()
                NSRect(x:0,y:0,width:1200,height:1080).fill()
                for (i,world) in worlds.enumerated() {
                    let x = Double(i%3)*400, y = Double(3-i/3)*270
                    scenery(world,in:NSRect(x:x+5,y:y+35,width:390,height:230),time:1.4)
                    label(world.name,x+200,y+17,16)
                }
                sheet.unlockFocus()
                let rep = NSBitmapImageRep(data:sheet.tiffRepresentation!)!
                try! rep.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"Worlds.png"))
            }
            precondition(image.tiffRepresentation != nil)
            print("Home and all 12 scenes rendered")
            exit(0)
        }
        home.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps:true)
        keyboard.onPress = { [weak self] code in
            DispatchQueue.main.async { self?.hit(code) }
        }
        keyboard.onFailure = { [weak self] in self?.stop("Keyboard interception stopped. Play ended for safety.") }
        NSWorkspace.shared.notificationCenter.addObserver(self, selector:#selector(sleeping),
            name:NSWorkspace.willSleepNotification,object:nil)
    }
    func applicationDidBecomeActive(_ notification:Notification) {
        settings.trusted = AXIsProcessTrusted()
    }
    func start() {
        guard stage == nil, let display = home.screen ?? NSScreen.main else { return }
        settings.trusted = AXIsProcessTrusted()
        if !settings.trusted {
            NSWorkspace.shared.open(URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
            _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt":true] as CFDictionary)
            return
        }
        guard !IsSecureEventInputEnabled() else {
            settings.message = "Secure keyboard entry is active. Close any password prompts and try again."
            return
        }
        guard keyboard.start() else {
            keyboard.stop()
            settings.message = "macOS denied keyboard access. Check Accessibility and relaunch Key Parade."
            return
        }
        let canvas = Stage(frame:NSRect(origin:.zero,size:display.frame.size))
        stage = canvas
        canvas.world = settings.world
        canvas.motion = settings.motion
        canvas.lifetime = [2.6,5.0,9.0][settings.length]
        canvas.onClick = { [weak self] point in self?.hit(99,point) }
        var options:NSApplication.PresentationOptions = [.hideDock,.hideMenuBar,.disableAppleMenu,
            .disableProcessSwitching,.disableForceQuit,.disableSessionTermination,.disableHideApplication]
        #if compiler(>=6.4)
        if #available(macOS 27,*) { options.insert(.disableScreenCornerInteractions) }
        #endif
        NSApp.presentationOptions = options
        for screen in NSScreen.screens {
            let w = PlayWindow(contentRect:screen.frame,styleMask:.borderless,backing:.buffered,defer:false)
            w.level = .screenSaver
            w.collectionBehavior = [.canJoinAllSpaces,.stationary,.ignoresCycle]
            w.backgroundColor = NSColor(hex:canvas.world.sky)
            w.isReleasedWhenClosed = false
            if screen == display { w.contentView = canvas }
            screens.append(w)
            w.orderFront(nil)
        }
        guard let window = canvas.window else { stop("Display unavailable."); return }
        window.makeKeyAndOrderFront(nil)
        home.orderOut(nil)
        last = now
        canvas.add(99,at:NSPoint(x:canvas.bounds.midX,y:canvas.bounds.midY),now:last)
        timer = Timer.scheduledTimer(withTimeInterval:1/60,repeats:true) { [weak self] _ in self?.tick() }
    }
    func hit(_ code:Int,_ point:NSPoint? = nil) {
        guard let stage else { return }
        last = now
        stage.count += 1
        stage.add(code,at:point,now:last)
        if settings.sound && last-lastAudio>0.035 {
            lastAudio = last
            sounds.play(point == nil ? code : Int.random(in:0..<10))
        }
    }
    func tick() {
        guard let stage,let window = stage.window else { stop("Play window unavailable."); return }
        guard keyboard.active,window.isKeyWindow,NSApp.isActive,!IsSecureEventInputEnabled() else { stop("Play ended because keyboard focus changed."); return }
        let t = now
        let p = window.mouseLocationOutsideOfEventStream
        let progress = stage.hold.progress(now:t,inside:stage.corner.contains(p),pressed:NSEvent.pressedMouseButtons & 1 != 0)
        if progress>=1 { stop("You made \(stage.count) pops!"); return }
        if progress != stage.fraction || !stage.pops.isEmpty || (stage.motion && t-lastFrame >= 1.0/30) {
            stage.needsDisplay = true
            lastFrame = t
        }
        stage.fraction = progress
        stage.pops.removeAll { t-$0.birth >= stage.lifetime }
        if settings.demo && t-last>max(4,stage.lifetime) {
            stage.add(99,now:t)
            last = t
        }
    }
    func stop(_ message:String) {
        guard stage != nil else { return }
        stage = nil
        keyboard.stop()
        timer?.invalidate()
        timer = nil
        NSApp.presentationOptions = []
        screens.forEach { $0.orderOut(nil) }
        screens.removeAll()
        if lastAudio>0 { sounds.stop() }
        settings.message = message
        home.makeKeyAndOrderFront(nil)
    }
    @objc func sleeping() { stop("Play ended because the Mac went to sleep.") }
    func applicationDidResignActive(_ notification:Notification) { stop("Play ended because the app lost focus.") }
    func applicationDidChangeScreenParameters(_ notification:Notification) {
        if let window = stage?.window, window.frame != window.screen?.frame || NSScreen.screens.count != screens.count {
            stop("Play ended because the displays changed.")
        }
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender:NSApplication)->Bool { true }
    func applicationWillTerminate(_ notification:Notification) { keyboard.stop() }
}

if CommandLine.arguments.contains("--self-test") {
    var hold = Hold(start:1)
    precondition(hold.progress(now:2.99,inside:true,pressed:true)<1)
    precondition(hold.progress(now:3,inside:true,pressed:true)==1)
    for (inside,pressed) in [(true,false),(false,true)] {
        hold.start = 1
        precondition(hold.progress(now:2,inside:inside,pressed:pressed)==0)
        precondition(hold.progress(now:4,inside:true,pressed:true)==0)
    }
    precondition(Set(captured.map(\.rawValue)) == [10,11,12,14])
    precondition(worlds.count == 12 && keyNames[0]=="A")
    print("Hold, cancellation, event mask and theme checks passed")
    exit(0)
}
let application = NSApplication.shared
let delegate = App()
application.delegate = delegate
application.run()
