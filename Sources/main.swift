import SwiftUI
import ApplicationServices
import Carbon.HIToolbox

final class Settings: ObservableObject {
    private static let defaults = UserDefaults.standard
    @Published var theme = max(-1, min(worlds.count - 1, defaults.object(forKey:"theme") as? Int ?? -1)) { didSet { Self.defaults.set(theme, forKey:"theme") } }
    @Published var sound = defaults.object(forKey:"sound") as? Bool ?? true { didSet { Self.defaults.set(sound, forKey:"sound") } }
    @Published var motion = defaults.object(forKey:"motion") as? Bool ?? !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion { didSet { Self.defaults.set(motion, forKey:"motion") } }
    @Published var demo = defaults.object(forKey:"demo") as? Bool ?? true { didSet { Self.defaults.set(demo, forKey:"demo") } }
    @Published var length = max(0,min(2,defaults.integer(forKey:"length"))) { didSet { Self.defaults.set(length, forKey:"length") } }
    @Published var volume = max(0,min(1,defaults.object(forKey:"volume") as? Double ?? 0.6)) { didSet { Self.defaults.set(volume, forKey:"volume") } }
    @Published var mode = max(0,min(3,defaults.integer(forKey:"playMode"))) { didSet { Self.defaults.set(mode, forKey:"playMode") } }
    @Published var session = max(0,min(3,defaults.integer(forKey:"sessionLimit"))) { didSet { Self.defaults.set(session, forKey:"sessionLimit") } }
    @Published var autoUpdate = defaults.object(forKey:"autoUpdate") as? Bool ?? true { didSet { Self.defaults.set(autoUpdate, forKey:"autoUpdate") } }
    @Published var message = ""
    @Published var trusted = AXIsProcessTrusted()
    var world: World {
        let hour = Calendar.current.component(.hour,from:Date())
        return worlds[theme >= 0 ? theme : ((7..<19).contains(hour) ? 0 : 3)]
    }
}

struct Home: View {
    @ObservedObject var settings: Settings
    @ObservedObject var updater: Updater
    let start: ()->Void
    let updatePreference: (Bool)->Void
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
                HStack {
                    Picker("Play mode",selection:$settings.mode) {
                        Text("Everything").tag(0)
                        Text("Letters").tag(1)
                        Text("Numbers").tag(2)
                        Text("Shapes & friends").tag(3)
                    }
                    Picker("Play limit",selection:$settings.session) {
                        Text("Unlimited").tag(0)
                        Text("5 minutes").tag(1)
                        Text("10 minutes").tag(2)
                        Text("20 minutes").tag(3)
                    }
                }
                HStack {
                    Text("Volume")
                    Slider(value:$settings.volume,in:0...1).disabled(!settings.sound)
                    Text("\(Int(settings.volume*100))%").monospacedDigit().frame(width:45)
                }
            }.padding(20).background(.white.opacity(0.09),in:RoundedRectangle(cornerRadius:20))
            Button(action:start) {
                Text(settings.trusted ? "▶   Start" : "Enable Accessibility")
                    .font(.system(size:21,weight:.bold,design:.rounded))
                    .foregroundStyle(Color(nsColor:NSColor(hex:0x192048)))
                    .frame(width:270,height:56)
                    .background(Color(nsColor:NSColor(hex:0xffdc69)),in:Capsule())
            }.buttonStyle(.plain)
            Text(settings.session == 0 ? "To stop, hold the mouse on HOLD in the top-left for 2 seconds." : "Play ends at the time limit, or hold HOLD for 2 seconds. Normal typing resumes.")
                .font(.system(size:14,weight:.semibold)).multilineTextAlignment(.center)
            Text(settings.message.isEmpty ? (settings.trusted ?
                 "Keep an adult nearby. macOS may still handle protected shortcuts and power controls." :
                 "Allow Key Parade in System Settings → Privacy & Security → Accessibility.\nReturn here and click Start. Key presses stay on this Mac.") : settings.message)
                .font(.system(size:13)).foregroundStyle(.white.opacity(0.8))
                .multilineTextAlignment(.center).frame(height:42)
            VStack(spacing:6) {
                HStack {
                    Text("v\(updater.version)").foregroundStyle(.secondary)
                    Toggle("Automatic updates",isOn:$settings.autoUpdate).toggleStyle(.switch).controlSize(.small)
                        .onChange(of:settings.autoUpdate,perform:updatePreference)
                    Spacer()
                    Button("Check now") { updater.check(manual:true) }.disabled(updater.busy || updater.ready)
                    if updater.ready {
                        Button("Install & Quit") { NSApp.terminate(nil) }
                    }
                    Link("Releases",destination:Updater.releases)
                }
                if !updater.status.isEmpty {
                    Text(updater.status).font(.caption).multilineTextAlignment(.center)
                }
            }.font(.caption).frame(minHeight:44)
        }.padding(26).frame(width:670,height:700)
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
    let updater = Updater()
    var updateTimer: Timer?
    var sessionStarted = 0.0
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
        let check = NSMenuItem(title:"Check for Updates…",action:#selector(checkUpdates),keyEquivalent:"")
        check.target = self
        item.submenu?.addItem(check)
        item.submenu?.addItem(.separator())
        item.submenu?.addItem(withTitle:"Quit Key Parade",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        NSApp.mainMenu = menu
        home = NSWindow(contentRect:NSRect(x:0,y:0,width:670,height:700),
                        styleMask:[.titled,.closable,.miniaturizable],backing:.buffered,defer:false)
        home.title = "Key Parade"
        home.isReleasedWhenClosed = false
        home.contentView = NSHostingView(rootView:Home(settings:settings, updater:updater, start:{ [weak self] in self?.start() }, updatePreference:{ [weak self] enabled in if enabled { self?.checkAutomatically() } else { self?.updater.cancel() } }))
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
            for mode in 1...3 {
                preview.mode = mode
                preview.pops.removeAll()
                for code in 0..<100 { preview.add(code,now:now) }
                precondition(preview.pops.allSatisfy { pop in
                    mode == 1 ? pop.glyph.allSatisfy(\.isLetter) :
                    mode == 2 ? pop.glyph.allSatisfy(\.isNumber) : preview.world.friends.contains(pop.glyph)
                })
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
        if settings.autoUpdate { checkAutomatically() }
        updateTimer = Timer.scheduledTimer(withTimeInterval: 60,repeats:true) { [weak self] _ in self?.checkAutomatically() }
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
    @objc func checkUpdates() { if stage == nil { updater.check(manual:true) } }
    func checkAutomatically() { if stage == nil && settings.autoUpdate { updater.check() } }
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
        updater.pause()
        let canvas = Stage(frame:NSRect(origin:.zero,size:display.frame.size))
        stage = canvas
        canvas.world = settings.world
        canvas.mode = settings.mode
        sessionStarted = now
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
            sounds.volume = Float(settings.volume)
            sounds.play(point == nil ? code : Int.random(in:0..<10))
        }
    }
    func tick() {
        guard let stage,let window = stage.window else { stop("Play window unavailable."); return }
        guard keyboard.active,window.isKeyWindow,NSApp.isActive,!IsSecureEventInputEnabled() else { stop("Play ended because keyboard focus changed."); return }
        let t = now
        if settings.session > 0 && t-sessionStarted >= [0.0,300,600,1200][settings.session] {
            stop("Play time is up! You made \(stage.count) pops.")
            return
        }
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
        checkAutomatically()
    }
    @objc func sleeping() { stop("Play ended because the Mac went to sleep.") }
    func applicationDidResignActive(_ notification:Notification) { stop("Play ended because the app lost focus.") }
    func applicationDidChangeScreenParameters(_ notification:Notification) {
        if let window = stage?.window, window.frame != window.screen?.frame || NSScreen.screens.count != screens.count {
            stop("Play ended because the displays changed.")
        }
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender:NSApplication)->Bool { true }
    func applicationShouldTerminate(_ sender:NSApplication) -> NSApplication.TerminateReply {
        if stage != nil { stop("Play ended.") }
        if updater.ready {
            do { try updater.installOnQuit() }
            catch {
                let alert = NSAlert()
                alert.messageText = "Could not install update"
                alert.informativeText = error.localizedDescription
                alert.addButton(withTitle:"Quit Without Updating")
                alert.addButton(withTitle:"Cancel")
                if alert.runModal() == .alertSecondButtonReturn { return .terminateCancel }
            }
        }
        updater.cancel()
        return .terminateNow
    }
    func applicationWillTerminate(_ notification:Notification) { keyboard.stop(); updateTimer?.invalidate() }
}

if let index = CommandLine.arguments.firstIndex(of:"--verify-update-archive") {
    guard index + 1 < CommandLine.arguments.count else { exit(2) }
    do {
        try Updater.verifyReleaseArchive(URL(fileURLWithPath:CommandLine.arguments[index + 1]))
        print("Signed update archive passed extraction, signature and Gatekeeper checks")
        exit(0)
    } catch {
        fputs("Update verification failed: \(error.localizedDescription)\n", stderr)
        exit(1)
    }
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
    precondition(ReleaseVersion("v1.10.0")! > ReleaseVersion("1.9.9")!)
    precondition(ReleaseVersion("1.2") == nil && ReleaseVersion("1.2.3-beta") == nil)
    precondition(ReleaseVersion("1.2.3") == ReleaseVersion("v1.2.3"))
    let fixture = GitHubRelease(tag_name:"v1.2.0", draft:false, prerelease:false, assets:[
        .init(name:"Key-Parade-1.2.0-universal.zip",browser_download_url:URL(string:"https://github.com/mitch1991/key-parade/releases/download/v1.2.0/Key-Parade-1.2.0-universal.zip")!,size:100),
        .init(name:"Key-Parade-1.2.0-universal.zip.sha256",browser_download_url:URL(string:"https://github.com/mitch1991/key-parade/releases/download/v1.2.0/Key-Parade-1.2.0-universal.zip.sha256")!,size:100)
    ])
    precondition(fixture.archive(after:ReleaseVersion("1.1.0")!) != nil)
    precondition(fixture.archive(after:ReleaseVersion("1.2.0")!) == nil)
    print("Hold, cancellation, event mask, themes and update version checks passed")
    exit(0)
}
let application = NSApplication.shared
let delegate = App()
application.delegate = delegate
application.run()
