import AVFoundation
import EventKit
import ServiceManagement
import SwiftUI
import UserNotifications

let version =
  Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.4.1"
let sections = [
  "Général", "Apparence", "Widgets", "Musique", "Audio", "Calendrier", "Fichiers", "Productivité",
  "Activités", "Agents", "Permissions", "Raccourcis", "Connexion", "Mise à jour", "Diagnostic",
  "Réinitialisation",
]
let sectionIcons = [
  "gearshape", "paintbrush", "rectangle.3.group", "music.note", "speaker.wave.2", "calendar",
  "folder", "timer", "bolt", "sparkles", "hand.raised", "keyboard", "power", "arrow.down.circle",
  "stethoscope", "arrow.counterclockwise",
]
let widgetNames = [
  "Aucun", "Musique", "Agenda", "Tâches", "Notes", "Fichiers", "Minuteur", "Processeur et batterie",
  "Raccourcis",
]
struct Preferences: View {
  @ObservedObject var m: Model
  @ObservedObject var media: Media
  @ViewState var selection: Int?
  @AppStorage("display") var display = ""
  @AppStorage("allScreens") var all = false
  @AppStorage("hover") var hover = true
  @AppStorage("openDelay") var openDelay = 0.18
  @AppStorage("closeDelay") var closeDelay = 0.52
  @AppStorage("glass") var glass = false
  @AppStorage("tint") var tint = 0
  @AppStorage("width") var width = 720.0
  @AppStorage("depth") var depth = 314.0
  @AppStorage("gestures") var gestures = true
  @AppStorage("hotkeys") var hotkeys = false
  @AppStorage("clips") var clips = false
  @AppStorage("sound") var sound = true
  @AppStorage("notify") var notify = false
  @AppStorage("watchDownloads") var download = false
  @AppStorage("watchBT") var bluetooth = false
  @AppStorage("quiet") var quiet = false
  @AppStorage("workMinutes") var work = 25
  @AppStorage("shortMinutes") var short = 5
  @AppStorage("longMinutes") var long = 15
  @AppStorage("rounds") var rounds = 4
  @AppStorage("trayTab") var trayTab = 0
  @AppStorage("speed") var speed = 25.0
  @ViewState var status = ""
  @ViewState var reset = false
  @ViewState var startup = !testing && SMAppService.mainApp.status == .enabled
  var index: Int { selection ?? 0 }
  var body: some View {
    HStack(spacing: 0) {
      ScrollView {
        VStack(alignment: .leading, spacing: 3) {
          HStack {
            Image(systemName: "eye.fill").foregroundStyle(.mint)
            Text("Titt").font(.title2.bold())
            Spacer()
            Text(version).foregroundStyle(.secondary).font(.caption)
          }.padding(.horizontal, 10).padding(.bottom, 9)
          ForEach(sections.indices, id: \.self) { i in
            Button {
              selection = i
            } label: {
              HStack(spacing: 9) {
                Image(systemName: sectionIcons[i]).frame(width: 22).foregroundStyle(
                  index == i ? Color.white : Color.accentColor)
                Text(sections[i])
                Spacer()
              }.padding(.horizontal, 8).frame(height: 30).contentShape(Rectangle())
                .background(
                  index == i ? Color.accentColor : Color.clear,
                  in: RoundedRectangle(cornerRadius: 7)
                )
                .foregroundStyle(index == i ? Color.white : Color.primary)
            }.buttonStyle(.plain)
          }
        }.padding(11)
      }.frame(width: 195).background(.bar)
      Divider()
      VStack(alignment: .leading, spacing: 0) {
        Text(sections[index]).font(.title2.bold()).padding(.horizontal, 22).padding(.top, 18)
        Form { detail }.formStyle(.grouped)
      }
    }.background(Color(nsColor: .windowBackgroundColor)).frame(minWidth: 730, minHeight: 550)
      .onChange(of: selection) { status = "" }
  }
  @ViewBuilder var detail: some View {
    switch index {
    case 0:
      Section("Encoche") {
        Toggle("Ouverture au survol", isOn: $hover)
        Slider(value: $openDelay, in: 0.05...1, step: 0.05) {
          Text("Ouverture · \(Int(openDelay*1000)) ms")
        }
        Slider(value: $closeDelay, in: 0.15...2, step: 0.05) {
          Text("Fermeture · \(Int(closeDelay*1000)) ms")
        }
        Toggle("Poignée sur chaque écran", isOn: $all).onChange(of: all) { m.resize() }
        Picker("Écran principal", selection: $display) {
          Text("Automatique").tag("")
          ForEach(NSScreen.screens, id: \.self) { s in Text(s.localizedName).tag(s.localizedName) }
        }.onChange(of: display) { m.resize() }
        Text("Un seul panneau développé à la fois. Les écrans secondaires peuvent le rappeler.")
          .foregroundStyle(.secondary)
      }
      Button("Quitter Titt") { NSApp.terminate(nil) }
    case 1:
      Picker("Surface", selection: $glass) {
        Text("Noir").tag(false)
        Text("Liquid Glass").tag(true)
      }.pickerStyle(.segmented)
      HStack {
        Text("Accent")
        Spacer()
        ForEach(colors.indices, id: \.self) { i in
          Button {
            tint = i
          } label: {
            Circle().fill(colors[i]).frame(width: 24, height: 24).overlay {
              if tint == i { Image(systemName: "checkmark").foregroundStyle(.black) }
            }
          }.buttonStyle(.plain)
        }
      }
      Slider(value: $width, in: 680...980, step: 10) { Text("Largeur · \(Int(width)) pt") }
        .onChange(of: width) { m.resize() }
      Slider(value: $depth, in: 300...540, step: 10) { Text("Hauteur · \(Int(depth)) pt") }
        .onChange(of: depth) { m.resize() }
      Text(
        "L’accueil s’adapte aux widgets. Le lecteur se compacte quand les options sont fermées. Les réglages de mouvement et de transparence de macOS sont respectés."
      )
    case 2: WidgetSettings(m: m)
    case 3:
      Picker("Lecteur", selection: $media.source) {
        ForEach(Player.allCases, id: \.self) { Text($0.rawValue).tag($0) }
      }
      Toggle("Suivi du lecteur", isOn: $media.enabled)
      if media.source == .desktop {
        Toggle("Cibler uniquement Deezer via Accessibilité", isOn: $media.desktopControls)
        Text(
          "Recherche le titre et les contrôles dans la barre du lecteur. Si elle est inaccessible, aucune touche globale ne sera envoyée."
        )
      }
      Toggle("Accès avancé à Deezer dans Chrome et Safari", isOn: $media.browserDetails)
      Text(
        "Avec plusieurs onglets Deezer, une seule lecture doit être active et les autres en pause. L’accès avancé nécessite le JavaScript via événements Apple du navigateur. Les commandes du mode système ciblent le lecteur actif du Mac."
      )
      Button("Ouvrir Musique et les playlists") {
        m.musicDetail = .options
        m.page = 1
        m.show(true)
        m.pinned = true
      }
    case 4: AudioControls()
    case 5: CalendarFilter(m: m)
    case 6:
      Picker("Dépôt des fichiers", selection: $trayTab) {
        Text("Poche persistante").tag(0)
        Text("Session temporaire").tag(1)
        Text("Favoris").tag(2)
        Text("Téléchargements").tag(3)
      }
      Text(
        "La poche ne conserve que des chemins. Un dépôt depuis Favoris ou Téléchargements rejoint la poche."
      )
      Toggle("Historique du presse-papiers en mémoire", isOn: $clips).onChange(of: clips) {
        if !clips { m.clips = [] }
      }
      Text("Un texte ordinaire peut contenir un secret. L’historique disparaît en quittant Titt.")
      Button("Effacer les extraits") { m.clips = [] }
    case 7:
      FocusAudioOptions(audio: m.focusAudio, model: m)
      Section("Prochain Pomodoro") {
        Stepper("Travail · \(work) min", value: $work, in: 1...180)
        Stepper("Pause · \(short) min", value: $short, in: 1...60)
        Stepper("Pause longue · \(long) min", value: $long, in: 1...120)
        Stepper("Cycles · \(rounds)", value: $rounds, in: 1...12)
        Toggle("Son de fin", isOn: $sound)
        Toggle(
          "Notifications quand Titt fonctionne",
          isOn: Binding(
            get: { notify },
            set: { on in
              if !on {
                notify = false
                return
              }
              UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) {
                ok, _ in
                DispatchQueue.main.async {
                  notify = ok
                  status = ok ? "" : "Notifications refusées."
                }
              }
            }))
        if !status.isEmpty { Text(status) }
      }
      Slider(value: $speed, in: 6...85) { Text("Vitesse du prompteur") }
      Button("Bibliothèque de scripts") { m.openEditor(true) }
    case 8:
      Toggle("Suivre les téléchargements", isOn: $download).onChange(of: download) {
        m.activity.update()
      }
      Toggle("Surveiller les appareils Bluetooth", isOn: $bluetooth).onChange(of: bluetooth) {
        m.activity.update()
      }
      Toggle("Masquer les alertes dans l’encoche", isOn: $quiet)
      Text(
        "L’activité prioritaire passe en premier. Chaque message apparaît pendant quatre secondes.")
    case 9:
      Text(
        "Les hooks sont facultatifs. Copie la configuration dans le panneau Agents. Les décisions restent explicites."
      )
      Button("Afficher les agents") {
        m.page = 12
        m.show(true)
        m.pinned = true
      }
    case 10:
      LabeledContent(
        "Calendrier",
        value: EKEventStore.authorizationStatus(for: .event) == .fullAccess
          ? "Autorisé" : "Sans accès complet")
      LabeledContent("Caméra", value: access(.video))
      LabeledContent("Microphone", value: access(.audio))
      LabeledContent("Accessibilité", value: AXIsProcessTrusted() ? "Autorisée" : "Non autorisée")
      Text(
        "L’accès aux Messages est à la demande. Les commandes des lecteurs peuvent nécessiter Automatisation. Titt ne change aucune permission."
      )
      Button("Confidentialité et sécurité") {
        NSWorkspace.shared.open(
          URL(string: "x-apple.systempreferences:com.apple.preference.security")!)
      }
    case 11:
      Toggle("Raccourcis globaux", isOn: $hotkeys).onChange(of: hotkeys) { m.refreshKeys() }
      Text(
        "⌃⌥T ouvre ou replie Titt. ⌃⌥1 à ⌃⌥9 ouvrent les neuf premiers panneaux dans l’ordre d’origine. Avec ⌃⌥, utilise 0 pour Activités, K pour Terminal, M pour Messages, A pour Agents et V pour le presse-papiers. Échap replie le panneau actif."
      )
      Text(m.keyStatus).foregroundStyle(.secondary)
      Toggle(
        "Glisser sur le bord supérieur pour ouvrir, replier ou changer de piste", isOn: $gestures)
    case 12:
      Toggle(
        "Ouvrir à la connexion",
        isOn: Binding(
          get: { startup },
          set: { on in
            do {
              if on {
                try SMAppService.mainApp.register()
              } else {
                try SMAppService.mainApp.unregister()
              }
              status =
                SMAppService.mainApp.status == .requiresApproval
                ? "Confirme dans les éléments d’ouverture." : ""
            } catch { status = "Vérifie les éléments d’ouverture de macOS." }
            startup = SMAppService.mainApp.status == .enabled
          }))
      if !status.isEmpty { Text(status) }
      Button("Éléments d’ouverture") { SMAppService.openSystemSettingsLoginItems() }
    case 13:
      Text("Titt \(version) · Préversion pour Apple Silicon")
      Text(
        "Les mises à jour sont manuelles. Quitte Titt et exécute Installer.command depuis la nouvelle archive. L’ancienne application reste disponible en sauvegarde."
      )
      Link(
        "Consulter les versions GitHub",
        destination: URL(string: "https://github.com/maissoumaboudrare/Titt/releases")!)
    case 14:
      LabeledContent("Version", value: version)
      LabeledContent("macOS", value: ProcessInfo.processInfo.operatingSystemVersionString)
      LabeledContent("Écrans", value: String(NSScreen.screens.count))
      LabeledContent("Espace caméra", value: "\(Int(m.gap)) × \(Int(m.top)) pt")
      LabeledContent("Lecteur", value: media.source.rawValue)
      Button("Actualiser l’écran et les sources") {
        m.resize()
        m.updatePower()
        m.reload()
        media.retry()
        m.activity.update()
      }
    default:
      Text("Conserve les notes, les tâches, les minuteurs, les fichiers et les autorisations.")
      Button("Réinitialiser la disposition et l’apparence…") { reset = true }
        .confirmationDialog("Rétablir les réglages visuels ?", isPresented: $reset) {
          Button("Réinitialiser", role: .destructive) {
            for key in [
              "display", "allScreens", "glass", "tint", "width", "depth", "left", "right", "third",
              "fourth", "split", "widgetSizes", "hidden", "order", "hover", "openDelay",
              "closeDelay",
            ] { prefs.removeObject(forKey: key) }
            m.resize()
          }
        }
    }
  }
  func access(_ type: AVMediaType) -> String {
    switch AVCaptureDevice.authorizationStatus(for: type) {
    case .authorized: return "Autorisé"
    case .notDetermined: return "Non demandé"
    default: return "Indisponible ou refusé"
    }
  }
}
struct WidgetSettings: View {
  @ObservedObject var m: Model
  @AppStorage("left") var left = 1
  @AppStorage("right") var right = 7
  @AppStorage("third") var third = 6
  @AppStorage("fourth") var fourth = 3
  @AppStorage("split") var split = 0.5
  @AppStorage("hidden") var hidden = ""
  var body: some View {
    Section("Accueil") {
      Text(
        "Dans l’encoche, fais un clic droit puis choisis Modifier les widgets pour les déplacer et régler leurs proportions."
      )
      let bindings = [$left, $right, $third, $fourth]
      ForEach(0..<4, id: \.self) { n in
        Picker("Colonne \(n+1)", selection: bindings[n]) {
          ForEach(widgetNames.indices, id: \.self) { i in Text(widgetNames[i]).tag(i) }
        }.onChange(of: bindings[n].wrappedValue) { m.resize() }
      }
      if [left, right, third, fourth].filter({ $0 != 0 }).count == 2 {
        Slider(value: $split, in: 0.38...0.62) { Text("Largeur relative") }
      }
    }
    Section("Barre flottante · glisse les icônes pour les déplacer") {
      ForEach(labels.indices.filter { $0 != 8 && $0 != 0 }, id: \.self) { i in
        Toggle(
          labels[i],
          isOn: Binding(
            get: { !hidden.split(separator: ",").contains(Substring(String(i))) },
            set: { on in
              var ids = Set(hidden.split(separator: ",").compactMap { Int($0) })
              if on { ids.remove(i) } else { ids.insert(i) }
              hidden = ids.sorted().map(String.init).joined(separator: ",")
            }))
      }
    }
  }
}
