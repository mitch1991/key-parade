import SwiftUI
import AppKit

// Draw the same scenery as the play canvas, without keyboard capture or audio.
private final class WorldPreviewView: NSView {
    var index = 0
    var time = 0.0
    override func draw(_ dirtyRect: NSRect) {
        guard bounds.width > 0, bounds.height > 0 else { return }
        scenery(worlds[index],in:bounds,time:time)
    }
}
struct WorldPreview: NSViewRepresentable {
    let index: Int
    var time = 0.0
    func makeNSView(context: Context) -> NSView {
        let view = WorldPreviewView()
        view.index = index
        view.time = time
        return view
    }
    func updateNSView(_ nsView: NSView,context: Context) {
        guard let view = nsView as? WorldPreviewView else { return }
        if view.index != index || view.time != time {
            view.index = index
            view.time = time
            view.needsDisplay = true
        }
    }
}

struct Home: View {
    @ObservedObject var settings: Settings
    @ObservedObject var updater: Updater
    let start: ()->Void
    let updatePreference: (Bool)->Void
    private let accent = Color(nsColor:NSColor(hex:0xffdc69))
    private var panel: Color { Color.white.opacity(0.075) }

    var body: some View {
        VStack(spacing:0) {
            header
            ScrollView {
                ViewThatFits(in:.horizontal) {
                    HStack(alignment:.top,spacing:20) {
                        worldSelector.frame(minWidth:430,maxWidth:.infinity)
                        preferences.frame(width:330)
                    }
                    VStack(spacing:20) {
                        worldSelector
                        preferences
                    }
                }.padding(.horizontal,24).padding(.vertical,12)
            }
            footer
        }
        .foregroundStyle(.white).preferredColorScheme(.dark)
        .background(LinearGradient(colors:[Color(nsColor:NSColor(hex:0x34316e)),Color(nsColor:NSColor(hex:0x121735))],startPoint:.topLeading,endPoint:.bottomTrailing))
        .sheet(isPresented:$settings.pinEditor,onDismiss:{ settings.pinDraft = PINEditorDraft() }) { PINEditor(settings:settings,draft:settings.pinDraft) }
    }
    private var header: some View {
        HStack(spacing:12) {
            HStack(spacing:4) {
                ForEach(0..<3) { i in
                    Text(["A","★","3"][i])
                        .font(.system(size:20,weight:.black,design:.rounded))
                        .frame(width:35,height:38)
                        .background(Color(nsColor:NSColor(hex:candy[i])),in:RoundedRectangle(cornerRadius:10))
                        .rotationEffect(.degrees(Double([-9,5,-5][i])))
                }
            }
            Text("Key Parade").font(.system(size:34,weight:.black,design:.rounded))
            Spacer()
            Text("v\(updater.version)").font(.caption).foregroundStyle(.secondary)
        }.padding(.horizontal,26).padding(.top,18).padding(.bottom,12)
    }
    private var worldSelector: some View {
        VStack(alignment:.leading,spacing:12) {
            Text("Choose your world · \(worlds.count)").font(.system(size:22,weight:.bold,design:.rounded))
            TimelineView(.animation(minimumInterval:1/15,paused:!settings.motion || settings.playing)) { context in
                let index = settings.worldIndex(at:context.date)
                WorldPreview(index:index,time:settings.motion && !settings.playing ? ProcessInfo.processInfo.systemUptime : 0)
                    .frame(height:166)
                    .clipShape(RoundedRectangle(cornerRadius:16))
                    .overlay(alignment:.bottomLeading) {
                        VStack(alignment:.leading,spacing:3) {
                            if settings.theme < 0 {
                                Text(settings.theme == -2 ? "SURPRISE ME" : "DAY / NIGHT").font(.caption2.weight(.bold)).foregroundStyle(accent)
                            }
                            Text(worlds[index].name).font(.system(size:23,weight:.black,design:.rounded))
                        }
                        .padding(10)
                        .background(.black.opacity(0.6),in:RoundedRectangle(cornerRadius:10))
                        .padding(10)
                    }
                    .overlay(RoundedRectangle(cornerRadius:16).strokeBorder(accent.opacity(0.8),lineWidth:2))
                    .accessibilityLabel("Live preview of \(worlds[index].name)")
            }
            HStack(spacing:8) {
                choiceButton("Day / Night",symbol:"sun.max.fill",value:-1)
                choiceButton("Surprise me",symbol:"shuffle",value:-2)
                if settings.theme == -2 {
                    Button { settings.reshuffle() } label: { Image(systemName:"arrow.clockwise").padding(5) }
                        .help("Preview another random world")
                }
            }
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:10),count:3),spacing:10) {
                ForEach(worlds.indices,id:\.self) { index in
                    let selected = settings.theme == index
                    Button { settings.theme = index } label: {
                        VStack(alignment:.leading,spacing:5) {
                            WorldPreview(index:index)
                                .frame(height:59)
                                .clipShape(RoundedRectangle(cornerRadius:8))
                                .allowsHitTesting(false)
                            HStack(spacing:2) {
                                Text(worlds[index].name).font(.system(size:11,weight:.semibold)).lineLimit(1)
                                Spacer(minLength:0)
                                if selected { Image(systemName:"checkmark.circle.fill").foregroundStyle(accent).font(.system(size:12)) }
                            }.padding(.horizontal,3)
                        }
                        .padding(5)
                        .background(selected ? Color.white.opacity(0.14) : panel,in:RoundedRectangle(cornerRadius:11))
                        .overlay(RoundedRectangle(cornerRadius:11).strokeBorder(selected ? accent : .clear,lineWidth:2))
                    }.buttonStyle(.plain)
                    .accessibilityLabel(worlds[index].name)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
        }
    }
    private func choiceButton(_ title:String,symbol:String,value:Int) -> some View {
        Button {
            if value == -2 && settings.theme != -2 { settings.reshuffle() }
            settings.theme = value
        } label: {
            Label(title,systemImage:symbol).font(.system(size:12,weight:.semibold))
                .padding(.horizontal,12).padding(.vertical,8)
                .background(settings.theme == value ? accent : panel,in:Capsule())
                .foregroundStyle(settings.theme == value ? Color.black : .white)
        }.buttonStyle(.plain)
        .accessibilityAddTraits(settings.theme == value ? .isSelected : [])
    }
    private var preferences: some View {
        VStack(alignment:.leading,spacing:15) {
            Text("Play & learn").font(.system(size:22,weight:.bold,design:.rounded))
            VStack(alignment:.leading,spacing:11) {
                Picker("Learning language",selection:$settings.language) {
                    ForEach(LearningLanguage.allCases,id:\.rawValue) { language in Text(language.title).tag(language) }
                }
                Picker("Play mode",selection:$settings.mode) {
                    ForEach(PlayMode.allCases,id:\.rawValue) { mode in Text(mode.title).tag(mode.rawValue) }
                }
                if let instructions = PlayMode(rawValue:settings.mode)?.instructions {
                    Text(instructions).font(.caption2).foregroundStyle(.secondary)
                }
                if settings.mode == PlayMode.name.rawValue {
                    TextField("Child’s first name or nickname",text:Binding(get:{settings.currentName},set:{settings.currentName = $0}))
                    Text(settings.language == .arabic ? "Enter the name in Arabic. Letters follow name order; saved only on this Mac." : "Letters are shown in name order. Saved only on this Mac.").font(.caption2).foregroundStyle(.secondary)
                }
                Picker("Sound theme",selection:$settings.soundTheme) {
                    ForEach(SoundTheme.allCases,id:\.rawValue) { theme in Text(theme.title).tag(theme.rawValue) }
                }.disabled(!settings.sound || [PlayMode.animals,.calm,.findAnimal].contains(PlayMode(rawValue:settings.mode) ?? .discovery))
                if settings.mode == PlayMode.animals.rawValue {
                    Text("Animals mode uses matching playful animal calls.").font(.caption2).foregroundStyle(.secondary)
                }
                Toggle("Sound",isOn:$settings.sound)
                HStack {
                    Text("Volume")
                    Slider(value:$settings.volume,in:0...1).disabled(!settings.sound)
                    Text("\(Int(settings.volume*100))%").monospacedDigit().frame(width:36)
                }
                Toggle("Voice in learning modes",isOn:$settings.pronounce).disabled(!settings.sound)
                if settings.pronounce && settings.sound {
                    if settings.language.isSerbian {
                        Toggle("Use Croatian voice if needed",isOn:$settings.croatianFallback)
                    }
                    Text(LearningVoice.status(settings.language,allowCroatian:settings.croatianFallback))
                        .font(.caption2).foregroundStyle(.secondary)
                }
                Divider()
                Picker("Shape duration",selection:$settings.length) {
                    Text("Normal").tag(0); Text("Longer").tag(1); Text("Extra long").tag(2)
                }
                Picker("Change world",selection:$settings.rotation) {
                    Text("Never").tag(0); Text("Every 30 sec").tag(1); Text("Every minute").tag(2)
                    Text("Every 2 min").tag(3); Text("Every 5 min").tag(4)
                }
                Toggle("Motion",isOn:$settings.motion)
                Toggle("Mouse sparkles",isOn:$settings.trail).disabled(!settings.motion || settings.mode == PlayMode.calm.rawValue)
                Toggle("Interactive friends",isOn:$settings.friends).disabled(PlayMode(rawValue:settings.mode)?.isMiniGame == true || settings.mode == PlayMode.calm.rawValue)
                Toggle("Celebrations",isOn:$settings.celebrate).disabled(PlayMode(rawValue:settings.mode)?.isMiniGame == true || settings.mode == PlayMode.calm.rawValue)
                Toggle("Idle demo",isOn:$settings.demo).disabled(PlayMode(rawValue:settings.mode)?.isMiniGame == true)
            }.padding(14).background(panel,in:RoundedRectangle(cornerRadius:16))
            Text("Parent controls").font(.system(size:18,weight:.bold,design:.rounded))
            VStack(alignment:.leading,spacing:9) {
                Picker("Play limit",selection:$settings.session) {
                    Text("Unlimited").tag(0); Text("5 minutes").tag(1); Text("10 minutes").tag(2); Text("20 minutes").tag(3)
                }
                HStack {
                    Image(systemName:settings.pinHash.isEmpty ? "lock.open" : "lock.fill").foregroundStyle(accent)
                    Text(settings.pinHash.isEmpty ? "Exit PIN off" : "Exit PIN enabled")
                    Spacer()
                    Button(settings.pinHash.isEmpty ? "Set PIN" : "Manage PIN") { settings.pinDraft = PINEditorDraft(); settings.pinEditor = true }
                }
                Text("An adult must supervise. Time limits and safety exits restore normal typing even with a PIN.").font(.caption2).foregroundStyle(.secondary)
            }.padding(14).background(panel,in:RoundedRectangle(cornerRadius:16))
        }.toggleStyle(.switch).controlSize(.small)
    }
    private var footer: some View {
        VStack(spacing:7) {
            HStack(spacing:12) {
                VStack(alignment:.leading,spacing:3) {
                    Text(settings.message.isEmpty ? (settings.trusted ?
                         (settings.pinHash.isEmpty ? "Hold HOLD for 2 seconds to stop." : "Hold HOLD for 2 seconds, then enter your PIN.") :
                         "Enable Key Parade in Accessibility to begin.") : settings.message)
                        .font(.system(size:12,weight:.semibold))
                    Text(settings.session > 0 ? "Normal typing resumes when the session ends." : "Key presses stay on this Mac.")
                        .font(.caption2).foregroundStyle(.secondary)
                }.frame(maxWidth:.infinity,alignment:.leading)
                Button(action:start) {
                    Text(settings.trusted ? "▶  Start playing" : "Enable Accessibility")
                        .font(.system(size:18,weight:.bold,design:.rounded))
                        .foregroundStyle(Color(nsColor:NSColor(hex:0x192048)))
                        .frame(width:224,height:47)
                        .background(accent,in:Capsule())
                }.buttonStyle(.plain)
            }
            Divider()
            HStack {
                Toggle("Automatic updates",isOn:$settings.autoUpdate).toggleStyle(.switch).controlSize(.small)
                    .onChange(of:settings.autoUpdate,perform:updatePreference)
                Spacer()
                if !updater.status.isEmpty {
                    Text(updater.status).lineLimit(2).foregroundStyle(.secondary)
                }
                Button("Check now") { updater.check(manual:true) }.disabled(updater.busy || updater.ready)
                if updater.ready { Button("Install & Quit") { NSApp.terminate(nil) } }
                Link("Releases",destination:Updater.releases)
            }.font(.caption).controlSize(.small)
        }.padding(.horizontal,24).padding(.vertical,12)
            .background(Color(nsColor:NSColor(hex:0x171b3b)))
    }
}

final class PINEditorDraft: ObservableObject {
    @Published var current = ""
    @Published var pin = ""
    @Published var confirmation = ""
    @Published var error = ""
}
private struct PINEditor: View {
    @ObservedObject var settings: Settings
    @ObservedObject var draft: PINEditorDraft
    private var authorized: Bool { settings.pinHash.isEmpty || ParentPIN.matches(draft.current,stored:settings.pinHash) }
    var body: some View {
        VStack(alignment:.leading,spacing:14) {
            Text("Parent exit PIN").font(.title2.weight(.bold))
            Text("Hold the exit button to reveal a mouse-operated keypad. This is a convenience control, not a secure lock. Safety exits remain available, including a ten-second emergency hold if you forget the PIN.")
                .font(.callout).foregroundStyle(.secondary)
            if !settings.pinHash.isEmpty { SecureField("Current PIN",text:$draft.current) }
            SecureField("New 4-digit PIN",text:$draft.pin)
            SecureField("Confirm new PIN",text:$draft.confirmation)
            if !draft.error.isEmpty { Text(draft.error).foregroundStyle(.red).font(.caption) }
            HStack {
                if !settings.pinHash.isEmpty {
                    Button("Remove PIN") {
                        guard authorized else { draft.error = "Enter the current PIN."; return }
                        settings.pinHash = ""; settings.pinEditor = false
                    }
                }
                Spacer()
                Button("Cancel") { settings.pinEditor = false }
                Button("Save PIN") {
                    guard authorized else { draft.error = "Enter the current PIN."; return }
                    guard draft.pin == draft.confirmation, let hash = ParentPIN.make(draft.pin) else { draft.error = "Enter matching four-digit PINs."; return }
                    settings.pinHash = hash; settings.pinEditor = false
                }.keyboardShortcut(.defaultAction)
            }
        }.padding(24).frame(width:390)
    }
}
