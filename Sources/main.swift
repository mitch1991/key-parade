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
    @Published var language = LearningLanguage(rawValue:defaults.string(forKey:"learningLanguage") ?? "") ?? .english { didSet { Self.defaults.set(language.rawValue,forKey:"learningLanguage") } }
    @Published var croatianFallback = defaults.object(forKey:"croatianFallback") as? Bool ?? true { didSet { Self.defaults.set(croatianFallback,forKey:"croatianFallback") } }
    @Published private var localizedNames = defaults.dictionary(forKey:"localizedNames") as? [String:String] ?? [:] { didSet { Self.defaults.set(localizedNames,forKey:"localizedNames") } }
    var currentName: String {
        get {
            if language == .english { return childName }
            if let name = localizedNames[language.rawValue] { return name }
            if language == .serbianLatin { return SerbianScript.latin(childName) }
            if language == .serbianCyrillic { return SerbianScript.cyrillic(childName) }
            return ""
        }
        set {
            let value = String(newValue.prefix(32))
            if language == .english { childName = value } else { localizedNames[language.rawValue] = value }
        }
    }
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
    var pendingPrompt:String?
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
            for mode in PlayMode.allCases {
                preview.mode = mode.rawValue
                preview.pops.removeAll()
                preview.beginActivity(now:now)
                if mode.isMiniGame {
                    for code in 0..<15 { _ = preview.activityHit(code,point:nil,now:now) }
                } else {
                    for code in 0..<100 { preview.add(code,now:now) }
                    precondition(preview.pops.count == (mode == .calm ? 8 : 42))
                }
                preview.draw(preview.bounds)
            }
            // Exercise localized glyphs, long captions, and Arabic shaping in all activities.
            for language in LearningLanguage.allCases {
                preview.language = language
                preview.childName = language == .arabic ? "ليلى" : "Ljubica"
                for mode in PlayMode.allCases {
                    preview.mode = mode.rawValue
                    preview.pops.removeAll()
                    preview.beginActivity(now:now)
                    if mode.isMiniGame {
                        for code in 0..<15 { _ = preview.activityHit(code,point:nil,now:now) }
                    } else {
                        for code in 0..<60 { preview.add(code,now:now) }
                    }
                    preview.draw(preview.bounds)
                }
            }
            preview.showPIN()
            preview.draw(preview.bounds)
            image.unlockFocus()
            // The graphical release runner checks actual pixel changes for every
            // scene. Time zero is also the permanent reduced-motion frame.
            func framePixels(_ world:World,time:Double) -> Data {
                let bitmap = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:400,pixelsHigh:240,
                    bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,
                    colorSpaceName:.deviceRGB,bytesPerRow:1600,bitsPerPixel:32)!
                let context = NSGraphicsContext(bitmapImageRep:bitmap)!
                NSGraphicsContext.saveGraphicsState()
                NSGraphicsContext.current = context
                scenery(world,in:NSRect(x:0,y:0,width:400,height:240),time:time)
                NSGraphicsContext.restoreGraphicsState()
                return Data(bytes:bitmap.bitmapData!,count:bitmap.bytesPerRow*bitmap.pixelsHigh)
            }
            for world in worlds {
                let still = framePixels(world,time:0)
                precondition(still == framePixels(world,time:0),"Non-deterministic static frame: \(world.name)")
                precondition(still != framePixels(world,time:3.5),"Missing animation: \(world.name)")
            }
            if CommandLine.arguments.contains("--gallery") {
                let rows = (worlds.count+2)/3
                let sheet = NSImage(size:NSSize(width:1200,height:rows*270))
                sheet.lockFocus()
                NSColor(hex:0x191734).set()
                NSRect(x:0,y:0,width:1200,height:rows*270).fill()
                for (i,world) in worlds.enumerated() {
                    let x = Double(i%3)*400, y = Double(rows-1-i/3)*270
                    scenery(world,in:NSRect(x:x+5,y:y+35,width:390,height:230),time:1.4)
                    label(world.name,x+200,y+17,16)
                }
                sheet.unlockFocus()
                let rep = NSBitmapImageRep(data:sheet.tiffRepresentation!)!
                try! rep.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"Worlds.png"))
            }
            precondition(image.tiffRepresentation != nil)
            print("Home, all \(worlds.count) scenes and activity boards rendered")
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
        if settings.mode == PlayMode.name.rawValue && settings.language.nicknameLetters(settings.currentName).isEmpty {
            settings.message = settings.language == .arabic ? "Enter a name with Arabic letters to start My name mode." : "Enter a name with at least one letter to start My name mode."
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
            if settings.pronounce { voice.configure(language:settings.language,allowCroatian:settings.croatianFallback) }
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
        canvas.language = settings.language
        canvas.childName = settings.currentName
        canvas.trailEnabled = settings.trail
        canvas.friendsEnabled = settings.friends
        canvas.celebrateEnabled = settings.celebrate
        canvas.pinHash = settings.pinHash
        canvas.onPINSuccess = { [weak self] in
            guard let self, let stage = self.stage else { return }
            self.stop(stage.summary)
        }
        sessionStarted = now
        worldChanged = sessionStarted
        lastSpeech = 0
        canvas.motion = settings.motion
        canvas.lifetime = canvas.isCalm ? max(6,[2.6,5.0,9.0][settings.length]) : [2.6,5.0,9.0][settings.length]
        canvas.beginActivity(now:sessionStarted)
        pendingPrompt = canvas.activityPrompt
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
        if !canvas.isActivity { canvas.add(99,at:NSPoint(x:canvas.bounds.midX,y:canvas.bounds.midY),now:last) }
        timer = Timer.scheduledTimer(withTimeInterval:1/60,repeats:true) { [weak self] _ in self?.tick() }
    }
    func hit(_ code:Int,_ point:NSPoint? = nil,friend:String? = nil) {
        guard let stage, !stage.pinVisible else { return }
        last = now
        let item:PlayItem
        var note:Int?
        if stage.isActivity {
            guard let response = stage.activityHit(code,point:point,now:last) else { return }
            if response.count { stage.count += 1 }
            if stage.activityPrompt != nil { pendingPrompt = nil }
            item = response.item
            note = response.note
        } else {
            stage.count += 1
            item = stage.add(code,at:point,now:last,friend:friend)
        }
        if settings.celebrate && stage.count % 25 == 0 { stage.celebration = last; stage.celebrationCount = stage.count }
        let volume = Float(stage.isCalm ? min(settings.volume,0.25) : settings.volume)
        if settings.sound && settings.pronounce && voice.available, let spoken = item.pronunciation {
            if stage.mode == PlayMode.counting.rawValue { pendingPrompt = spoken }
            if last-lastSpeech > 0.5, voice.say(spoken,volume:volume) {
                lastSpeech = last
                if stage.mode == PlayMode.counting.rawValue { pendingPrompt = nil }
            }
        }
        if settings.sound && last-lastAudio>(stage.isCalm ? 0.15 : 0.035) {
            lastAudio = last
            sounds.volume = volume
            let selected = SoundTheme(rawValue:settings.soundTheme) ?? .bells
            let mode = PlayMode(rawValue:stage.mode) ?? .discovery
            let theme:SoundTheme = stage.isCalm ? .bells : (item.animal != nil ? .animals : (mode == .musician && selected == .animals ? .piano : selected))
            sounds.play(note ?? (point == nil ? code : Int.random(in:0..<10)),theme:theme,animal:item.animal?.call)
        }
    }
    func tick() {
        guard let stage,let window = stage.window else { stop("Play window unavailable."); return }
        guard keyboard.active,window.isKeyWindow,NSApp.isActive,!IsSecureEventInputEnabled() else { stop("Play ended because keyboard focus changed."); return }
        let t = now
        if settings.session > 0 && t-sessionStarted >= [0.0,300,600,1200][settings.session] {
            stop("Play time is up! "+stage.summary)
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
            if stage.pinHash.isEmpty { stop(stage.summary); return }
            if lastSpeech > 0 { voice.stop() }
            if settings.sound { sounds.stop() }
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
        let drawFrame = t-lastFrame >= 1.0/30
        if let prompt = stage.activityTick(now:t,drawFrame:drawFrame) { pendingPrompt = prompt }
        if settings.sound && settings.pronounce && settings.volume > 0 && voice.available, let prompt = pendingPrompt, t-lastSpeech > 0.5 {
            if voice.say(prompt,volume:Float(settings.volume)) { lastSpeech = t; pendingPrompt = nil }
        }
        let hasTrail = stage.sampleTrail(p,now:t)
        let before = stage.pops.count
        stage.pops.removeAll { t-$0.birth >= stage.lifetime }
        if progress != stage.fraction || before != stage.pops.count ||
            (drawFrame && (hasTrail || !stage.pops.isEmpty || stage.motion)) {
            stage.needsDisplay = true
        }
        if drawFrame { lastFrame = t }
        stage.fraction = progress
        if settings.demo && !stage.isActivity && t-last>max(stage.isCalm ? 9 : 4,stage.lifetime) {
            stage.add(99,now:t)
            last = t
        }
    }
    func stop(_ message:String) {
        guard stage != nil else { return }
        stage = nil
        keyboard.stop()
        settings.playing = false
        pendingPrompt = nil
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
    precondition(worlds.count == 18 && keyNames[0]=="A")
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
    for mode in [PlayMode.findAnimal,.findShape] {
        for _ in 0..<100 {
            let round = MatchRound.make(mode:mode)
            precondition(round.choices.count == 3 && round.choices.filter{$0 == round.target}.count == 1)
            precondition(round.choices.allSatisfy{!$0.title.isEmpty && !$0.glyph.isEmpty})
            var game = MatchGame(mode:mode)
            let wrong = (game.round.answer+1)%3
            precondition(!game.choose(wrong,now:1) && game.successes == 0)
            precondition(game.choose(game.round.answer,now:2) && game.successes == 1)
            precondition(!game.choose(game.round.answer,now:2.1))
            precondition(!game.advance(now:3.49) && game.advance(now:3.5))
            precondition(game.successes == 1 && game.solvedAt == nil)
        }
    }
    for language in LearningLanguage.allCases {
        let expectedCount = language == .english ? 26 : (language.isSerbian ? 30 : 28)
        precondition(language.alphabet.count == expectedCount)
        let mapped = (0..<128).compactMap(language.keyboardLetter)
        precondition(Set(mapped) == Set(language.alphabet))
        for code in 0..<128 {
            let item = playItem(mode:.alphabet,code:code,world:worlds[0],name:"",count:0,language:language)
            precondition(language.alphabet.contains(item.glyph) && item.pronunciation == language.letterSpeech(item.glyph))
            if let expected = language.keyboardLetter(code) { precondition(item.glyph == expected) }
        }
        for (i,code) in [29,18,19,20,21,23,22,26,28,25].enumerated() {
            let item = playItem(mode:.numbers,code:code,world:worlds[0],name:"",count:0,language:language)
            precondition(item.glyph == language.numberGlyph(i) && item.pronunciation == language.numberSpeech(i))
        }
        for animal in animals {
            let item = playItem(mode:.animals,code:99,world:worlds[0],name:"",count:0,friend:animal.glyph,language:language)
            precondition(item.caption == language.animalName(animal) && item.pronunciation == item.caption)
        }
        for mode in [PlayMode.findAnimal,.findShape] {
            let validTitles = mode == .findAnimal ? animals.map(language.animalName) : learningColors.flatMap { color in LessonShape.allCases.map{language.shapeName(color,$0)} }
            for _ in 0..<40 {
                var game = MatchGame(mode:mode,language:language)
                precondition(game.round.choices.allSatisfy{validTitles.contains($0.title)})
                precondition(game.round.prompt == language.matchPrompt(game.round.target.title))
                precondition(game.choose(game.round.answer,now:1) && game.advance(now:3))
                precondition(game.round.language == language && validTitles.contains(game.round.target.title))
            }
        }
        let board = ActivityBoard(mode:.counting,now:1,world:worlds[0],language:language)
        for n in 1...11 {
            let response = board.hit(code:0,point:nil,bounds:NSRect(x:0,y:0,width:800,height:600),now:2,motion:false)!
            precondition(response.item.glyph == language.numberGlyph((n-1)%10+1))
            precondition(response.item.pronunciation == language.numberSpeech((n-1)%10+1))
        }
    }
    precondition(LearningLanguage.serbianLatin.nicknameLetters("Ljubica Džonjić") == ["LJ","U","B","I","C","A","DŽ","O","NJ","I","Ć"])
    precondition(LearningLanguage.serbianCyrillic.nicknameLetters("Љубица") == ["Љ","У","Б","И","Ц","А"])
    precondition(SerbianScript.latin("Љубичаста") == "Ljubičasta")
    precondition(SerbianScript.cyrillic("Pronađi: žutu zvezdu") == "Пронађи: жуту звезду")
    precondition(LearningLanguage.serbianCyrillic.speechText("Љубичаста",usesCroatianFallback:true) == "Ljubičasta")
    precondition(LearningLanguage.arabic.nicknameLetters("ليلى ١٢٣") == ["ل","ي","ل","ى"])
    precondition(LearningLanguage.arabic.nicknameLetters("Layla").isEmpty)
    precondition(LearningLanguage.arabic.numberGlyph(10) == "١٠")
    precondition(LearningLanguage.arabic.letterSpeech("أ") == "ألف")
    precondition(LearningLanguage.arabic.animalName(animals[0]) == "قطة")
    precondition(LearningLanguage.serbianCyrillic.colorName(learningColors[0]) == "Црвена")
    var balloon = BalloonGame()
    for i in 0..<6 { precondition(balloon.pop(index:nil,now:1) == i) }
    precondition(balloon.pop(index:nil,now:1.5) == nil && balloon.pop(index:0,now:1.7) == 0 && balloon.popped == 7)
    let area = NSRect(x:0,y:0,width:800,height:600)
    for i in 0..<6 {
        precondition(BalloonGame.center(i,in:area,time:1,motion:false) == BalloonGame.center(i,in:area,time:9,motion:false))
        precondition(area.contains(BalloonGame.center(i,in:area,time:100,motion:true)))
    }
    for (i,code) in musicianKeyCodes.enumerated() { precondition(musicianNote(for:code) == i) }
    var counting = CountingGame()
    for i in 1...20 { precondition(counting.advance() == (i-1)%10+1) }
    precondition(Set(worlds.map(\.name)).count == worlds.count && worlds.allSatisfy{!$0.friends.isEmpty})
    print("Hold, event mask, 18 worlds, all four language variants, learning modes, mini-games, random worlds, PIN and updater checks passed")
    exit(0)
}
let application = NSApplication.shared
let delegate = App()
application.delegate = delegate
application.run()
