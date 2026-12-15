import SwiftUI
import AppKit

struct WirelessView: View {
    @State private var mode = 0
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 5) {
                Text("Wireless Transfer").font(.system(size: 31, weight: .bold))
                Text("Send and receive files without a USB cable.").foregroundStyle(.secondary)
            }
            HStack(spacing: 10) {
                method(0, "Direct Wi-Fi", "qrcode", "No phone app")
                method(1, "Quick Share", "wifi", "NearDrop")
                method(2, "LocalSend", "arrow.left.arrow.right", "Encrypted sharing")
            }
            if mode == 0 { WiFiBrowserView() }
            else { ScrollView { CompanionTransferView(kind: mode == 1 ? .nearDrop : .localSend).id(mode) } }
        }
    }
    private func method(_ value: Int, _ title: String, _ icon: String, _ subtitle: String) -> some View {
        Button { mode = value } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack { Image(systemName: icon).font(.system(size: 19, weight: .medium)); Spacer(); if mode == value { Image(systemName: "checkmark.circle.fill").font(.caption) } }
                Text(title).font(.headline).lineLimit(1)
                Text(subtitle).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }.padding(13).frame(maxWidth: .infinity, alignment: .leading)
             .foregroundStyle(mode == value ? Color.accentColor : Color.primary)
             .background(mode == value ? Color.accentColor.opacity(0.10) : Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 13))
             .overlay(RoundedRectangle(cornerRadius: 13).strokeBorder(mode == value ? Color.accentColor.opacity(0.65) : Color.primary.opacity(0.10), lineWidth: 1))
        }.buttonStyle(.plain).accessibilityAddTraits(mode == value ? .isSelected : [])
    }
}

private enum CompanionKind {
    case nearDrop, localSend
    var name: String { self == .nearDrop ? "NearDrop" : "LocalSend" }
    var download: URL { URL(string: self == .nearDrop ? "https://github.com/grishka/NearDrop/releases" : "https://localsend.org/download")! }
    var app: URL? {
        let fm = FileManager.default
        let dirs = [URL(fileURLWithPath: "/Applications", isDirectory: true), fm.homeDirectoryForCurrentUser.appendingPathComponent("Applications", isDirectory: true)]
        let names = self == .nearDrop ? ["NearDrop.app"] : ["LocalSend.app", "localsend_app.app", "localsend.app"]
        return dirs.flatMap { dir in names.map { dir.appendingPathComponent($0) } }.first { fm.fileExists(atPath: $0.path) }
    }
}

struct WirelessPanel<Content: View>: View {
    let title: String
    let icon: String
    @ViewBuilder var content: () -> Content
    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            Label(title, systemImage: icon).font(.headline)
            content()
        }.padding(16).frame(maxWidth: .infinity, alignment: .leading)
         .background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 15))
         .overlay(RoundedRectangle(cornerRadius: 15).strokeBorder(Color.primary.opacity(0.08), lineWidth: 1))
    }
}

struct WirelessFilesView: View {
    @Binding var files: [URL]
    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Button { let p = NSOpenPanel(); p.canChooseDirectories = false; p.allowsMultipleSelection = true; if p.runModal() == .OK { for url in p.urls where !files.contains(url) { files.append(url) } } } label: { Label("Add files…", systemImage: "plus") }
                Button("Clear") { files = [] }.disabled(files.isEmpty)
                Spacer(); Text("\(files.count) selected").font(.caption).foregroundStyle(.secondary)
            }
            if files.isEmpty {
                HStack { Image(systemName: "doc.badge.plus").font(.title2).foregroundStyle(.secondary); Text("Choose files from your Mac to share.").foregroundStyle(.secondary); Spacer() }.padding(13).background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 9))
            } else {
                ForEach(files, id: \.self) { url in
                    HStack(spacing: 9) {
                        Image(systemName: "doc").foregroundStyle(.teal)
                        Text(url.lastPathComponent).lineLimit(1).truncationMode(.middle)
                        Spacer()
                        if let bytes = (try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize { Text(ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file)).font(.caption).foregroundStyle(.secondary) }
                        Button { files.removeAll { $0 == url } } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary) }.buttonStyle(.borderless).help("Remove file")
                    }.padding(8).background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 8))
                }
            }
        }
    }
}

private struct CompanionTransferView: View {
    let kind: CompanionKind
    @State private var files: [URL] = []
    @State private var message = ""
    @State private var refresh = 0
    @StateObject private var cli = LocalSendCLI()
    @StateObject private var discovery = LocalSendDiscovery()
    @State private var destination = ""
    private var version: String? { kind.app.flatMap { Bundle(url: $0)?.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String } }
    private var oldNearDrop: Bool { kind == .nearDrop && version.map { $0.compare("2.2.2", options: .numeric) == .orderedAscending } == true }
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            WirelessPanel(title: kind.name + " connection", icon: "antenna.radiowaves.left.and.right") {
                HStack {
                    Circle().fill(kind.app == nil ? Color.orange : Color.green).frame(width: 9, height: 9)
                    Text(kind.app == nil ? "Not found in Applications" : "Installed · \(version ?? "version unavailable")").font(.callout)
                    Spacer()
                    Button { refresh += 1 } label: { Image(systemName: "arrow.clockwise") }.help("Refresh installation status")
                    Button(kind.app == nil ? "Get \(kind.name)" : "Open \(kind.name)") { launch() }.buttonStyle(.borderedProminent)
                }
                if kind == .nearDrop {
                    Text(oldNearDrop ? "Update required: NearDrop 2.2.2 fixes a known unclickable-device bug." : "If a phone is visible but cannot be selected, check NearDrop 2.2.2 or later, or use its QR code.").foregroundStyle(oldNearDrop ? Color.orange : Color.secondary).font(.callout)
                    Link("NearDrop releases & updates", destination: kind.download)
                } else {
                    Text("Install LocalSend on both devices and keep encryption enabled. The official app handles discovery, approval, transfer and progress.").foregroundStyle(.secondary)
                    Link("Get LocalSend for Mac or Android", destination: kind.download)
                }
                if !message.isEmpty { Text(message).font(.caption).foregroundStyle(.secondary).textSelection(.enabled) }
            }.id(refresh)
            WirelessPanel(title: "Send to Android", icon: "arrow.up.circle") {
                WirelessFilesView(files: $files).disabled(cli.running)
                HStack {
                    Text("Choose \(kind.name) in the macOS share menu.").font(.caption).foregroundStyle(.secondary)
                    Spacer(); ShareButton(files: files).frame(width: 145, height: 30).disabled(files.isEmpty || kind.app == nil || cli.running)
                }
                Text(kind == .nearDrop ? "In NearDrop, select your phone or click Use QR code… and scan it with Android. Set Quick Share visibility to Everyone temporarily." : "In LocalSend, choose the Android device and approve on the phone. If the share target is missing, open LocalSend and add the files there.").font(.callout).foregroundStyle(.secondary)
            }
            if kind == .localSend {
                WirelessPanel(title: "Nearby LocalSend devices", icon: "dot.radiowaves.left.and.right") {
                    HStack {
                        Text(discovery.status).font(.callout).foregroundStyle(.secondary)
                        Spacer()
                        if discovery.scanning { ProgressView().controlSize(.small); Button("Stop") { discovery.cancel() } }
                        else { Button("Find devices") { discovery.scan() }.disabled(cli.running) }
                    }
                    ForEach(discovery.peers) { peer in
                        Button { destination = peer.ip } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "iphone").font(.title2).foregroundStyle(Color.accentColor)
                                VStack(alignment: .leading, spacing: 3) { Text(peer.alias).font(.headline); Text([peer.model, peer.ip].filter { !$0.isEmpty }.joined(separator: " · ")).font(.caption).foregroundStyle(.secondary) }
                                Spacer(); Image(systemName: destination == peer.ip ? "checkmark.circle.fill" : "chevron.right").foregroundStyle(Color.accentColor)
                            }.padding(12).background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 10))
                        }.buttonStyle(.plain).disabled(cli.running)
                    }
                    Text("Discovery listens for LAN announcements from encrypted LocalSend devices on port 53317. If none appear, open LocalSend and refresh its Send tab on Android, or use manual IP below. Only send to a device you recognize.").font(.caption).foregroundStyle(.secondary)
                }
                WirelessPanel(title: "Direct send with LocalSend CLI", icon: "paperplane") {
                    Text("Send selected files from this window using the official LocalSend protocol engine. Install LocalSend on Android and open its Receive tab.").foregroundStyle(.secondary)
                    if LocalSendCLI.executable == nil {
                        Text("Optional Mac dependency:").font(.caption).foregroundStyle(.secondary)
                        HStack {
                            Text("brew install localsend-cli").font(.system(.callout, design: .monospaced)).textSelection(.enabled)
                            Spacer(); Button("Copy command") { NSPasteboard.general.clearContents(); NSPasteboard.general.setString("brew install localsend-cli", forType: .string) }
                            Button("Refresh") { refresh += 1 }
                        }
                    }
                    HStack {
                        TextField("Exact LocalSend device name or IPv4 address", text: $destination).textFieldStyle(.roundedBorder).disabled(cli.running)
                        if cli.running { Button("Stop") { cli.cancel() } }
                        else { Button("Send") { cli.send(files: files, destination: destination) }.buttonStyle(.borderedProminent).disabled(files.isEmpty || destination.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || LocalSendCLI.executable == nil) }
                    }
                    HStack { if cli.running { ProgressView().controlSize(.small) }; Text(cli.status).font(.callout).foregroundStyle(.secondary) }
                    if !cli.output.isEmpty {
                        ScrollView { Text(cli.output).font(.system(.caption, design: .monospaced)).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading) }.frame(maxHeight: 130)
                    }
                    Text("For incoming transfers, use the Mac LocalSend app below. If the phone requires a PIN or the CLI cannot connect, use the companion app instead.").font(.caption).foregroundStyle(.secondary)
                }
            }
            WirelessPanel(title: "Receive from Android", icon: "arrow.down.circle") {
                Text(kind == .nearDrop ? "Open NearDrop, share from Android using Quick Share and accept the notification on your Mac." : "Open LocalSend on the Mac. On Android, share via LocalSend, choose this Mac and approve the incoming transfer in LocalSend.").foregroundStyle(.secondary)
                HStack { Button("Open \(kind.name)") { launch() }; Button("Open Downloads") { NSWorkspace.shared.open(FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Downloads")) }; Spacer() }
                if kind == .localSend { Text("Received files use LocalSend’s configured destination.").font(.caption).foregroundStyle(.secondary) }
            }
            Label("Same Wi-Fi network required. Transfer progress and permissions are handled by the companion app, not Android Connect.", systemImage: "info.circle").font(.caption).foregroundStyle(.secondary)
        }.frame(maxWidth: .infinity, alignment: .leading).onDisappear { cli.cancel(); discovery.cancel() }
    }
    private func launch() {
        guard let url = kind.app else { NSWorkspace.shared.open(kind.download); return }
        NSWorkspace.shared.openApplication(at: url, configuration: .init()) { _, error in
            DispatchQueue.main.async { message = error.map { "Could not open: \($0.localizedDescription)" } ?? "Companion opened. Keep it running while sharing." }
        }
    }
}

struct ShareButton: NSViewRepresentable {
    let files: [URL]
    func makeCoordinator() -> Coordinator { Coordinator() }
    func makeNSView(context: Context) -> NSButton { let b = NSButton(title: "Share selected…", target: context.coordinator, action: #selector(Coordinator.share(_:))); b.bezelStyle = .rounded; return b }
    func updateNSView(_ nsView: NSButton, context: Context) { context.coordinator.files = files; nsView.isEnabled = !files.isEmpty }
    final class Coordinator: NSObject { var files: [URL] = []; var picker: NSSharingServicePicker?; @objc func share(_ sender: NSButton) { guard !files.isEmpty else { return }; let p = NSSharingServicePicker(items: files); picker = p; p.show(relativeTo: sender.bounds, of: sender, preferredEdge: .minY) } }
}
