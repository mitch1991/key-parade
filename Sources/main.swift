import SwiftUI
import ApplicationServices
import Carbon.HIToolbox

final class Settings: ObservableObject {
    private static let defaults = UserDefaults.standard
    @Published var theme = max(-2, min(worlds.count - 1, defaults.object(forKey:"theme") as? Int ?? -1)) { didSet { Self.defaults.set(theme, forKey:"theme") } }
    @Published var sound = defaults.object(forKey:"sound") as? Bool ?? true { didSet { Self.defaults.set(sound, forKey:"sound") } }
    @Published var motion = defaults.object(forKey:"motion") as? Bool ?? !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion { didSet { Self.defaults.set(motion, forKey:"motion") } }
    @Published var demo = defaults.object(forKey:"demo") as? Bool ?? true { didSet { Self.defaults.set(demo, forKey:"demo") } }
    @Published var length = max(0,min(2,defaults.integer(forKey:"length"))) { didSet { Self.defaults.set(length, forKey:"length") } }
    @Published var volume = max(0,min(1,defaults.object(forKey:"volume") as? Double ?? 0.6)) { didSet { Self.defaults.set(volume, forKey:"volume") } }
    @Published var mode = max(0,min(PlayMode.allCases.count-1,defaults.integer(forKey:"playMode"))) { didSet { Self.defaults.set(mode, forKey:"playMode") } }
    @Published var session = max(0,min(3,defaults.integer(forKey:"sessionLimit"))) { didSet { Self.defaults.set(session, forKey:"sessionLimit") } }
    @Published var autoUpdate = defaults.object(forKey:"autoUpdate") as? Bool ?? true { didSet { Self.defaults.set(autoUpdate, forKey:"autoUpdate") } }
    @Published var soundTheme = max(0,min(SoundTheme.allCases.count-1,defaults.integer(forKey:"soundTheme"))) { didSet { Self.defaults.set(soundTheme,forKey:"soundTheme") } }
    @Published var pronounce = defaults.object(forKey:"pronounce") as? Bool ?? true { didSet { Self.defaults.set(pronounce,forKey:"pronounce") } }
    @Published var trail = defaults.object(forKey:"mouseTrail") as? Bool ?? true { didSet { Self.defaults.set(trail,forKey:"mouseTrail") } }
    @Published var friends = defaults.object(forKey:"interactiveFriends") as? Bool ?? true { didSet { Self.defaults.set(friends,forKey:"interactiveFriends") } }
    @Published var celebrate = defaults.object(forKey:"celebrate") as? Bool ?? true { didSet { Self.defaults.set(celebrate,forKey:"celebrate") } }
    @Published var rotation = max(0,min(4,defaults.integer(forKey:"worldRotation"))) { didSet { Self.defaults.set(rotation,forKey:"worldRotation") } }
    @Published var childName = String((defaults.string(forKey:"childName") ?? "").prefix(32)) { didSet { Self.defaults.set(childName,forKey:"childName") } }
    @Published var pinHash = defaults.string(forKey:"parentPIN") ?? "" { didSet { Self.defaults.set(pinHash,forKey:"parentPIN") } }
    @Published var surpriseIndex = Int.random(in:worlds.indices)
    @Published var playing = false
    @Published var pinEditor = false
    var pinDraft = PINEditorDraft()
    @Published var message = ""
    @Published var trusted = AXIsProcessTrusted()
    var worldIndex: Int { worldIndex(at:Date()) }
    func worldIndex(at date: Date) -> Int {
        if theme == -2 { return surpriseIndex }
        let hour = Calendar.current.component(.hour,from:date)
        return theme >= 0 ? theme : ((7..<19).contains(hour) ? 0 : 3)
    }
    var world: World { worlds[worldIndex] }
    func reshuffle() { surpriseIndex = nextWorldIndex(excluding:surpriseIndex) }
    var rotationSeconds: Double { [0,30,60,120,300][rotation] }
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
    var worldChanged = 0.0
    var activeWorldIndex = 0
    var lastSpeech = 0.0
    lazy var voice = LearningVoice()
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
        home = NSWindow(contentRect:NSRect(x:0,y:0,width:1000,height:760),
                        styleMask:[.titled,.closable,.miniaturizable,.resizable],backing:.buffered,defer:false)
        home.title = "Key Parade"
        home.contentMinSize = NSSize(width:760,height:550)
        if let available = NSScreen.main?.visibleFrame {
            home.setContentSize(NSSize(width:max(760,min(1000,available.width-32)),
                                       height:max(550,min(760,available.height-54))))
        }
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
            for mode in PlayMode.allCases.map(\.rawValue) {
                preview.mode = mode
                preview.pops.removeAll()
                for code in 0..<100 { preview.add(code,now:now) }
                precondition(preview.pops.count == 42)
                preview.draw(preview.bounds)
            }
            preview.showPIN()
            preview.draw(preview.bounds)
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
        if settings.mode == PlayMode.name.rawValue && nameLetters(settings.childName).isEmpty {
            settings.message = "Enter a name with at least one letter to start My name mode."
            return
        }
        if !settings.trusted {
            NSWorkspace.shared.open(URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
            _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt":true] as CFDictionary)
            return
        }
        guard !IsSecureEventInputEnabled() else {
            settings.message = "Secure keyboard entry is active. Close any password prompts and try again."
            return
        }
        // Build the audio bank before intercepting keys, so the first press
        // cannot spend time synthesizing buffers inside a play session.
        if settings.sound {
            sounds.volume = Float(settings.volume)
            sounds.prepare()
            if settings.pronounce { _ = voice }
        }
        guard keyboard.start() else {
            keyboard.stop()
            if settings.sound { sounds.stop() }
            settings.message = "macOS denied keyboard access. Check Accessibility and relaunch Key Parade."
            return
        }
        updater.pause()
        let canvas = Stage(frame:NSRect(origin:.zero,size:display.frame.size))
        stage = canvas
        settings.playing = true
        activeWorldIndex = settings.worldIndex
        canvas.world = worlds[activeWorldIndex]
        canvas.mode = settings.mode
        canvas.childName = settings.childName
        canvas.trailEnabled = settings.trail
        canvas.friendsEnabled = settings.friends
        canvas.celebrateEnabled = settings.celebrate
        canvas.pinHash = settings.pinHash
        canvas.onPINSuccess = { [weak self] in
            guard let self, let stage = self.stage else { return }
            self.stop("You made \(stage.count) pops!")
        }
        sessionStarted = now
        worldChanged = sessionStarted
        lastSpeech = 0
        canvas.motion = settings.motion
        canvas.lifetime = [2.6,5.0,9.0][settings.length]
        canvas.onClick = { [weak self] point, friend in self?.hit(99,point,friend:friend) }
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
    func hit(_ code:Int,_ point:NSPoint? = nil,friend:String? = nil) {
        guard let stage, !stage.pinVisible else { return }
        last = now
        stage.count += 1
        let item = stage.add(code,at:point,now:last,friend:friend)
        if settings.celebrate && stage.count % 25 == 0 { stage.celebration = last; stage.celebrationCount = stage.count }
        if settings.sound && settings.pronounce, let spoken = item.pronunciation, last-lastSpeech > 0.5 {
            if voice.say(spoken,volume:Float(settings.volume)) { lastSpeech = last }
        }
        if settings.sound && last-lastAudio>0.035 {
            lastAudio = last
            sounds.volume = Float(settings.volume)
            let theme = item.animal == nil ? (SoundTheme(rawValue:settings.soundTheme) ?? .bells) : .animals
            sounds.play(point == nil ? code : Int.random(in:0..<10),theme:theme,animal:item.animal?.call)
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
        if stage.pinVisible {
            if stage.emergencyExit(now:t,point:p,pressed:NSEvent.pressedMouseButtons & 1 != 0) {
                stop("Play ended using the emergency exit.")
            }
            return
        }
        let progress = stage.hold.progress(now:t,inside:stage.corner.contains(p),pressed:NSEvent.pressedMouseButtons & 1 != 0)
        if progress>=1 {
            if stage.pinHash.isEmpty { stop("You made \(stage.count) pops!"); return }
            if lastSpeech > 0 { voice.stop() }
            if lastAudio > 0 { sounds.stop() }
            stage.showPIN()
        }
        if stage.pinVisible { return }
        if settings.rotationSeconds > 0 && t-worldChanged >= settings.rotationSeconds {
            activeWorldIndex = nextWorldIndex(excluding:activeWorldIndex)
            stage.world = worlds[activeWorldIndex]
            screens.forEach { $0.backgroundColor = NSColor(hex:stage.world.sky) }
            worldChanged = t
            stage.needsDisplay = true
        }
        if stage.sampleTrail(p,now:t) { stage.needsDisplay = true }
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
        settings.playing = false
        if settings.theme == -2 { settings.reshuffle() }
        if lastSpeech > 0 { voice.stop() }
        timer?.invalidate()
        timer = nil
        NSApp.presentationOptions = []
        screens.forEach { $0.orderOut(nil) }
        screens.removeAll()
        if settings.sound { sounds.stop() }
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
    let pin = ParentPIN.make("0427")!
    precondition(ParentPIN.valid("0427") && !ParentPIN.valid("１２３４") && ParentPIN.make("123") == nil)
    precondition(ParentPIN.matches("0427",stored:pin) && !ParentPIN.matches("0428",stored:pin))
    precondition(ParentPIN.make("0427") != pin)
    var entry = PINEntry()
    for digit in ["0","4","2"] { precondition(!entry.press(digit,stored:pin)) }
    precondition(entry.press("7",stored:pin) && entry.value.isEmpty)
    for digit in ["1","1","1","1"] { precondition(!entry.press(digit,stored:pin)) }
    precondition(entry.failed && entry.value.isEmpty)
    for start in worlds.indices {
        for choice in 0..<worlds.count*2 {
            let next = nextWorldIndex(excluding:start,choice:choice)
            precondition(worlds.indices.contains(next) && next != start)
        }
    }
    for code in 0..<140 {
        let letter = playItem(mode:.alphabet,code:code,world:worlds[0],name:"",count:0)
        precondition(alphabet.contains(letter.glyph) && letter.pronunciation != nil)
        let number = playItem(mode:.numbers,code:code,world:worlds[0],name:"",count:0)
        precondition(Int(number.glyph) != nil && number.pronunciation == number.glyph)
        let animal = playItem(mode:.animals,code:code,world:worlds[0],name:"",count:0)
        precondition(animal.animal?.glyph == animal.glyph && animal.pronunciation == animal.animal?.name)
        let color = playItem(mode:.colors,code:code,world:worlds[0],name:"",count:0)
        precondition(learningColors.contains(where:{ $0.name == color.pronunciation && $0.hex == color.hue }))
    }
    precondition(nameLetters("Ana-Maria 123") == ["A","N","A","M","A","R","I","A"])
    precondition((0..<6).map { playItem(mode:.name,code:99,world:worlds[0],name:"Ana",count:$0).glyph } == ["A","N","A","A","N","A"])
    precondition(playItem(mode:.animals,code:99,world:worlds[0],name:"",count:0,friend:"🐶").animal?.name == "Dog")
    precondition(playItem(mode:.discovery,code:99,world:worlds[0],name:"",count:0,friend:"🌈").glyph == "🌈")
    print("Hold, event mask, themes, learning modes, random worlds, PIN and update version checks passed")
    exit(0)
}
let application = NSApplication.shared
let delegate = App()
application.delegate = delegate
application.run()
