import SwiftUI
import AppKit
import Sparkle

@main struct AndroidConnectApp: App {
    @StateObject private var model = BrowserModel()
    private let updater: SPUStandardUpdaterController? = {
        guard let feed = Bundle.main.object(forInfoDictionaryKey: "SUFeedURL") as? String, !feed.isEmpty,
              let key = Bundle.main.object(forInfoDictionaryKey: "SUPublicEDKey") as? String, !key.isEmpty else { return nil }
        let controller = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil)
        // Sparkle recommends initiating an extra launch check immediately after startup.
        if controller.updater.automaticallyChecksForUpdates {
            controller.updater.checkForUpdatesInBackground()
        }
        return controller
    }()
    var body: some Scene {
        WindowGroup { MainView(model: model, updater: updater).frame(minWidth: 900, minHeight: 610) }
            .windowStyle(.titleBar)
            .commands {
                CommandGroup(after: .appInfo) { Button("Check for Updates…") { updater?.checkForUpdates(nil) }.disabled(updater == nil || model.busy) }
                CommandGroup(after: .appInfo) { Button("About SARVS Technologies") { NSApp.orderFrontStandardAboutPanel(options: [.applicationName: "Android Connect", .applicationVersion: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.1.10", .credits: NSAttributedString(string: "Developed by SARVS Technologies")]) } }
            }
    }
}

@MainActor final class BrowserModel: ObservableObject {
    let mtp = MTP()
    @Published var phone: Phone?
    @Published var store: Store?
    @Published var trail: [RemoteFile] = []
    @Published var files: [RemoteFile] = []
    @Published var selected: Set<UInt32> = []
    @Published var busy = false
    @Published var status = "Connect your Android phone to begin."
    @Published var error: String?
    @Published var history: [String] = []
    var parent: UInt32 { trail.last?.id ?? MTP.root }
    func work(_ label: String, _ operation: @escaping @MainActor () async throws -> Void) {
        guard !busy else { return }; busy = true; error = nil; status = label
        Task { defer { busy = false }; do { try await operation(); status = "Ready" } catch { if !(await mtp.isConnected()) { self.clearConnection() }; self.error = error.localizedDescription; status = "Operation failed" } }
    }
    func clearConnection() { phone = nil; store = nil; files = []; trail = []; selected = [] }
    func disconnect() { work("Disconnecting…") { await self.mtp.disconnect(); self.clearConnection() } }
    func connect() {
        work("Detecting phone and opening MTP session…") {
            self.clearConnection()
            let p = try await self.mtp.info()
            guard let s = p.stores.first else { await self.mtp.disconnect(); throw MTPError(message: "Phone detected, but storage is locked or unavailable. Unlock Android and allow access to phone data.") }
            self.phone = p; self.store = s
            self.status = "Phone detected · reading root folder…"
            do { try await self.reload() } catch {
                await self.mtp.disconnect(); self.clearConnection()
                throw error
            }
        }
    }
    func reload() async throws { guard let store else { return }; let data = try await mtp.list(store.id, parent); files = data.sorted { a,b in a.folder != b.folder ? a.folder : a.name.localizedStandardCompare(b.name) == .orderedAscending }; selected = [] }
    func refresh() { work("Refreshing…") { try await self.reload() } }
    func choose(_ s: Store) { work("Opening storage…") { self.store = s; self.trail = []; self.files = []; try await self.reload() } }
    func open(_ file: RemoteFile) { guard file.folder else { return }; work("Opening folder…") { self.trail.append(file); do { try await self.reload() } catch { self.trail.removeLast(); throw error } } }
    func back() { guard !trail.isEmpty else { return }; work("Opening parent…") { let removed = self.trail.removeLast(); do { try await self.reload() } catch { self.trail.append(removed); throw error } } }
    func upload() { guard let store, !busy else { return }; let panel = NSOpenPanel(); panel.canChooseFiles = true; panel.allowsMultipleSelection = true; panel.canChooseDirectories = false; guard panel.runModal() == .OK else { return }; let urls = panel.urls; let parent = self.parent
        work("Uploading…") { for url in urls { self.status = "Sending \(url.lastPathComponent)…"; try await self.mtp.upload(url, store: store.id, parent: parent); self.history.insert("Sent · \(url.lastPathComponent)", at: 0) }; try await self.reload() }
    }
    func download() { guard let store, !busy else { return }; let items = files.filter { selected.contains($0.id) && !$0.folder }; guard !items.isEmpty else { return }; let panel = NSOpenPanel(); panel.canChooseFiles = false; panel.canChooseDirectories = true; panel.canCreateDirectories = true; panel.prompt = "Save here"; guard panel.runModal() == .OK, let directory = panel.url else { return }
        work("Downloading…") { for file in items { self.status = "Receiving \(file.name)…"; try await self.mtp.download(file, store: store.id, to: directory); self.history.insert("Received · \(file.name)", at: 0) } }
    }
}

enum Section: String, CaseIterable, Identifiable { case usb = "USB Transfer", wireless = "Wireless Transfer", activity = "Activity", settings = "Settings", about = "About"; var id: String { rawValue }; var icon: String { switch self { case .usb: return "cable.connector"; case .wireless: return "wifi"; case .activity: return "clock.arrow.circlepath"; case .settings: return "gearshape"; case .about: return "info.circle" } } }
struct MainView: View {
    @ObservedObject var model: BrowserModel
    let updater: SPUStandardUpdaterController?
    @State private var section: Section = .usb
    @State private var query = ""
    @State private var automaticChecks = true
    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) { BrandIcon(size: 42); VStack(alignment: .leading, spacing: 2) { Text("Android Connect").font(.headline); Text("SARVS Technologies").font(.caption).foregroundStyle(.secondary) } }.padding(.bottom, 23)
                Text("WORKSPACE").font(.caption2.weight(.semibold)).foregroundStyle(.secondary).padding(.leading, 10)
                ForEach(Section.allCases) { item in Button { section = item } label: { HStack { Label(item.rawValue, systemImage: item.icon); Spacer() }.padding(11).background(section == item ? Color.accentColor.opacity(0.16) : .clear, in: RoundedRectangle(cornerRadius: 9)).foregroundStyle(section == item ? Color.accentColor : Color.primary) }.buttonStyle(.plain) }
                Spacer(); HStack(spacing: 8) { Circle().fill(model.phone == nil ? Color.gray : .green).frame(width: 8, height: 8); Text(model.phone?.name ?? "No USB device").font(.caption).lineLimit(1) }; Text("v\(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.1.10") · Developer preview").font(.caption2).foregroundStyle(.secondary)
            }.padding(18).frame(width: 223).background(.regularMaterial)
            Divider()
            VStack(alignment: .leading, spacing: 18) {
                switch section { case .usb: usb; case .wireless: WirelessView(); case .activity: activity; case .settings: settings; case .about: about }
            }.padding(26).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }.alert("Android Connect", isPresented: Binding(get: { model.error != nil }, set: { if !$0 { model.error = nil } })) { Button("OK") { model.error = nil } } message: { Text(model.error ?? "") }
    }
    func heading(_ title: String, _ subtitle: String) -> some View { VStack(alignment: .leading, spacing: 5) { Text(title).font(.system(size: 31, weight: .bold)); Text(subtitle).foregroundStyle(.secondary) } }
    var filtered: [RemoteFile] { model.files.filter { query.isEmpty || $0.name.localizedCaseInsensitiveContains(query) } }
    var usb: some View { VStack(alignment: .leading, spacing: 16) {
        HStack { heading("USB Transfer", "Browse and move files directly from your Android device."); Spacer(); if model.phone != nil { Button("Disconnect") { model.disconnect() }.disabled(model.busy) }; Button { model.connect() } label: { Label(model.phone == nil ? "Connect" : "Reconnect", systemImage: "cable.connector") }.buttonStyle(.borderedProminent).disabled(model.busy) }
        if let phone = model.phone, let store = model.store {
            HStack(spacing: 14) { Image(systemName: "iphone").font(.system(size: 36)).foregroundStyle(.teal); VStack(alignment: .leading) { Text(phone.name).font(.headline); Text("USB · MTP").foregroundStyle(.secondary).font(.caption) }; Spacer(); VStack(alignment: .trailing) { Text(ByteCountFormatter.string(fromByteCount: Int64(clamping: store.free), countStyle: .file) + " available").font(.caption); ProgressView(value: store.capacity == 0 ? 0 : Double(store.capacity - min(store.capacity,store.free))/Double(store.capacity)).frame(width: 140) }; Menu(store.name) { ForEach(phone.stores) { s in Button(s.name) { model.choose(s) } } }.disabled(model.busy) }.padding(15).background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 14))
            HStack { Button { model.back() } label: { Image(systemName: "chevron.left") }.disabled(model.trail.isEmpty || model.busy); Text(([store.name] + model.trail.map(\.name)).joined(separator: " / ")).font(.callout).lineLimit(1); Spacer(); TextField("Search this folder", text: $query).textFieldStyle(.roundedBorder).frame(maxWidth: 180); Button { model.refresh() } label: { Image(systemName: "arrow.clockwise") }.disabled(model.busy) }
            Table(filtered, selection: $model.selected) { TableColumn("Name") { file in HStack { Image(systemName: file.folder ? "folder.fill" : "doc").foregroundStyle(file.folder ? Color.teal : Color.secondary); Text(file.name); Spacer(); if file.folder { Button { model.open(file) } label: { Image(systemName: "chevron.right") }.buttonStyle(.borderless).disabled(model.busy) } }.onTapGesture(count: 2) { model.open(file) } }.width(min: 220, ideal: 400); TableColumn("Size") { file in Text(file.folder ? "—" : ByteCountFormatter.string(fromByteCount: Int64(clamping: file.size), countStyle: .file)) }.width(min: 90, ideal: 110); TableColumn("Type") { file in Text(file.folder ? "Folder" : "File") }.width(min: 60, ideal: 75) }.disabled(model.busy)
            HStack { Button { model.upload() } label: { Label("Send to Android", systemImage: "arrow.up.circle") }.buttonStyle(.borderedProminent); Button { model.download() } label: { Label("Save to Mac", systemImage: "arrow.down.circle") }.disabled(!model.files.contains { model.selected.contains($0.id) && !$0.folder }); Spacer(); Text("\(filtered.count) items").font(.caption).foregroundStyle(.secondary) }.disabled(model.busy)
        } else { VStack(spacing: 17) { Image(systemName: "iphone.and.arrow.forward").font(.system(size: 64, weight: .light)).foregroundStyle(.teal); Text("Connect your Android").font(.title2.bold()); Text("Unlock your phone, connect a data-capable USB cable,\nand select File transfer / Android Auto in USB preferences.").multilineTextAlignment(.center).foregroundStyle(.secondary); Button("Connect device") { model.connect() }.buttonStyle(.borderedProminent).disabled(model.busy) }.frame(maxWidth: .infinity, maxHeight: .infinity).background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 20)) }
        HStack { if model.busy { ProgressView().controlSize(.small) }; Text(model.status).font(.caption).foregroundStyle(.secondary); Spacer() }
    } }
    var activity: some View { VStack(alignment: .leading, spacing: 18) { heading("Activity", "Successful USB transfers in this session."); if model.history.isEmpty { Text("No transfers yet.").foregroundStyle(.secondary).frame(maxWidth: .infinity, maxHeight: .infinity) } else { List(Array(model.history.enumerated()), id: \.offset) { item in Label(item.element, systemImage: "checkmark.circle.fill").foregroundStyle(.primary) } } } }
    var settings: some View { ScrollView { VStack(alignment: .leading, spacing: 18) {
        heading("Settings", "Manage your application and updates.")
        GroupBox("Software updates") {
            VStack(alignment: .leading, spacing: 12) {
                HStack { Circle().fill(updater == nil ? Color.orange : Color.green).frame(width: 8, height: 8); Text(updater == nil ? "GitHub updates not configured" : "GitHub updates configured").font(.headline); Spacer(); Text("v" + (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.1.10")).foregroundStyle(.secondary) }
                Text(updater == nil ? "The GitHub address is configured. Add your Sparkle public key using scripts/setup-github-updates.sh and rebuild to enable signed updates." : "Android Connect checks GitHub at launch and periodically while open. New releases show a native update window with release notes and installation controls.").foregroundStyle(.secondary)
                if let updater {
                    Toggle("Automatically check for updates", isOn: $automaticChecks)
                        .onAppear { automaticChecks = updater.updater.automaticallyChecksForUpdates }
                        .onChange(of: automaticChecks) { value in
                            if updater.updater.automaticallyChecksForUpdates != value { updater.updater.automaticallyChecksForUpdates = value }
                        }
                }
                if let feed = Bundle.main.object(forInfoDictionaryKey: "SUFeedURL") as? String, !feed.isEmpty { Text(feed).font(.caption).textSelection(.enabled).foregroundStyle(.secondary) }
                HStack { Button("Check for Updates…") { updater?.checkForUpdates(nil) }.buttonStyle(.borderedProminent).disabled(updater == nil || model.busy); if let feed = Bundle.main.object(forInfoDictionaryKey: "SUFeedURL") as? String, feed.hasSuffix("/latest/download/appcast.xml"), let url = URL(string: String(feed.dropLast("/latest/download/appcast.xml".count))) { Link("View GitHub Releases", destination: url) } }
                Divider()
                Label("How to install", systemImage: "arrow.down.app").font(.headline)
                Text("1. Finish USB and wireless transfers, then stop any sharing sessions.\n2. In the update window, read the changes and choose Install Update.\n3. Wait for the signed download to be verified and follow the installation or relaunch prompt.\n4. Check About for the new version. Sparkle manages temporary update files.").font(.callout).foregroundStyle(.secondary)
                Text("Install Android Connect in Applications. Updates require your approval; no silent installation is enabled.").font(.caption).foregroundStyle(.secondary)
            }.frame(maxWidth: .infinity, alignment: .leading).padding(10)
        }
        GroupBox("What's new in this version") {
            VStack(alignment: .leading, spacing: 12) {
                ReleaseNotesView()
                Link("All release notes on GitHub", destination: URL(string: "https://github.com/Sarwesvaran/AndroidConnect/releases")!)
            }.padding(10).frame(maxWidth: .infinity, alignment: .leading)
        }
        GroupBox("Storage") { Button("Open Downloads") { NSWorkspace.shared.open(FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask)[0]) }.padding(10).frame(maxWidth: .infinity, alignment: .leading) }
    }.frame(maxWidth: .infinity, alignment: .leading) } }
    var about: some View { VStack(spacing: 16) { BrandIcon(size: 152); Text("Android Connect").font(.largeTitle.bold()); Text("Developed by SARVS Technologies").font(.headline); Text("Version \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.1.10")").foregroundStyle(.secondary); Text("Independent macOS application. Not affiliated with Google or Apple.\nUSB powered by libmtp; wireless sharing uses Direct Wi-Fi, NearDrop or LocalSend; updates use Sparkle.").font(.caption).multilineTextAlignment(.center).foregroundStyle(.secondary) }.frame(maxWidth: .infinity, maxHeight: .infinity) }
}
