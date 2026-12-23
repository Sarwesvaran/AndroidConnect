import SwiftUI
import AppKit
import CoreImage

final class WiFiBrowserSession: ObservableObject {
    @Published private(set) var address = ""
    @Published private(set) var running = false
    @Published private(set) var transfers: [TransferMeter] = []
    @Published private(set) var message = "Start a temporary session on a trusted Wi-Fi network."
    private var process: Process?
    private var sessionID = UUID()

    func start(files: [URL], receive: URL, ip: String) {
        guard !running else { return }
        let candidates = ["/opt/homebrew/bin/python3", "/usr/local/bin/python3", "/usr/bin/python3"]
        guard let python = candidates.first(where: { FileManager.default.isExecutableFile(atPath: $0) }),
              let script = Bundle.main.url(forResource: "wifi-transfer", withExtension: "py") else {
            message = "Python 3 or the bundled Wi-Fi helper is missing. Install Python 3 with Homebrew and rebuild."; return
        }
        let p = Process(); let output = Pipe(); let id = UUID(); sessionID = id
        p.executableURL = URL(fileURLWithPath: python)
        var args = ["-u", script.path, "--receive", receive.path, "--parent", String(ProcessInfo.processInfo.processIdentifier)]
        let host = ip.trimmingCharacters(in: .whitespacesAndNewlines)
        if !host.isEmpty { args += ["--ip", host] }
        args += ["--"] + files.map(\.path)
        p.arguments = args; p.standardOutput = output; p.standardError = output
        do {
            running = true; address = ""; transfers = []; message = "Starting Wi-Fi session…"
            process = p; try p.run()
            try? output.fileHandleForWriting.close()
            DispatchQueue.global(qos: .utility).async { [weak self] in
                // Read complete UTF-8 lines across pipe chunk boundaries. Transfers can
                // run concurrently; each JSON record carries its own identifier.
                let handle = output.fileHandleForReading
                var buffer = Data()
                while true {
                    let data = handle.availableData
                    if data.isEmpty { break }
                    buffer.append(data)
                    while let end = buffer.firstIndex(of: 10) {
                        let record = Data(buffer[..<end]); buffer.removeSubrange(...end)
                        let line = String(decoding: record, as: UTF8.self)
                        let event = try? JSONDecoder().decode(TransferEvent.self, from: record)
                        DispatchQueue.main.async {
                            guard let self, self.sessionID == id else { return }
                            if let event { self.record(event) }
                            else if line.hasPrefix("http://"), self.running, self.address.isEmpty {
                                self.address = line; self.message = "Ready · scan the QR code or open the link on Android."
                            } else if !line.isEmpty, self.address.isEmpty { self.message = String(line.prefix(1000)) }
                        }
                    }
                    // Unexpected diagnostics must not grow the buffer without bound.
                    if buffer.count > 65536 { buffer.removeAll() }
                }
                try? handle.close()
                p.waitUntilExit()
                let status = p.terminationStatus
                DispatchQueue.main.async {
                    guard let self, self.sessionID == id else { return }
                    self.process = nil; self.running = false; self.address = ""
                    self.markInterrupted()
                    if status != 0 { self.message = self.message == "Starting Wi-Fi session…" ? "Wi-Fi helper exited (\(status)). Check Python and the selected local IPv4 address." : "Wi-Fi session ended (\(status)). " + self.message }
                    else { self.message = "Session ended." }
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 10) { [weak self] in
                guard let self = self, self.sessionID == id, self.running, self.address.isEmpty else { return }
                self.stop(); self.message = "Wi-Fi helper did not start. Verify Python 3 and the Mac's local IPv4 address."
            }
        } catch {
            process = nil; running = false; message = error.localizedDescription
        }
    }
    private func record(_ event: TransferEvent) {
        if let index = transfers.firstIndex(where: { $0.id == event.id }) {
            transfers[index].update(event)
        } else if event.state == .start {
            transfers.insert(TransferMeter(event), at: 0)
        }
        // Keep every active transfer and the three most recent finished records.
        var finished = 0
        transfers = transfers.filter {
            if $0.active { return true }
            finished += 1
            return finished <= 3
        }
    }
    private func markInterrupted() {
        for i in transfers.indices { transfers[i].fail() }
    }
    func stop() {
        sessionID = UUID()
        markInterrupted()
        if let p = process, p.isRunning { p.terminate() }
        process = nil; address = ""; running = false; message = "Session stopped. The old link is no longer valid."
    }
    deinit { if let p = process, p.isRunning { p.terminate() } }
}

struct WiFiBrowserView: View {
    @StateObject private var session = WiFiBrowserSession()
    @State private var files: [URL] = []
    @State private var receive = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Downloads/Android Connect", isDirectory: true)
    @State private var ip = ""
    private func qr(_ text: String) -> NSImage? {
        guard let filter = CIFilter(name: "CIQRCodeGenerator") else { return nil }
        filter.setValue(Data(text.utf8), forKey: "inputMessage")
        guard let output = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 7, y: 7)),
              let cg = CIContext().createCGImage(output, from: output.extent) else { return nil }
        return NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                WirelessPanel(title: "Session status", icon: "wifi") {
                    HStack(spacing: 10) {
                        Circle().fill(session.address.isEmpty ? (session.running ? Color.orange : Color.gray) : Color.green).frame(width: 10, height: 10)
                        Text(session.address.isEmpty ? (session.running ? "Starting…" : "Not sharing") : "Ready to transfer").font(.headline)
                        Spacer()
                        if session.running { Button("Stop sharing") { session.stop() }.buttonStyle(.borderedProminent).tint(.red) }
                        else { Button("Start Wi-Fi session") { session.start(files: files, receive: receive, ip: ip) }.buttonStyle(.borderedProminent) }
                    }
                    Text(session.message).font(.callout).foregroundStyle(.secondary).textSelection(.enabled)
                    if !session.address.isEmpty {
                        HStack(alignment: .center, spacing: 20) {
                            if let code = qr(session.address) { Image(nsImage: code).interpolation(.none).resizable().scaledToFit().frame(width: 145, height: 145).padding(12).background(Color.white, in: RoundedRectangle(cornerRadius: 10)) }
                            VStack(alignment: .leading, spacing: 10) {
                                Text("Scan to connect").font(.title3.bold())
                                Text("Open your Android camera or paste the link into its browser.").foregroundStyle(.secondary)
                                Text(session.address).textSelection(.enabled).font(.system(.caption, design: .monospaced))
                                Button { NSPasteboard.general.clearContents(); NSPasteboard.general.setString(session.address, forType: .string) } label: { Label("Copy link", systemImage: "link") }
                            }
                        }
                    }
                }
                if !session.transfers.isEmpty {
                    WirelessPanel(title: "Live transfers", icon: "arrow.up.arrow.down") {
                        ForEach(session.transfers) { item in TransferStatusView(meter: item) }
                        Text("Speed is measured on the Mac. Sending completes when the file is written to the HTTP connection; Android may still be saving it.").font(.caption).foregroundStyle(.secondary)
                    }
                }
                WirelessPanel(title: "Send to Android", icon: "arrow.up.circle") {
                    WirelessFilesView(files: $files).disabled(session.running)
                    Text("Selected files appear in the phone browser when the session starts. Stop the session to change the list.").font(.caption).foregroundStyle(.secondary)
                }
                WirelessPanel(title: "Receive from Android", icon: "arrow.down.circle") {
                    Text("Choose files on the Android browser and tap Send to Mac.").foregroundStyle(.secondary)
                    HStack {
                        Image(systemName: "folder.fill").foregroundStyle(.teal)
                        Text(receive.path).lineLimit(1).truncationMode(.middle).font(.caption)
                        Spacer()
                        Button("Change…") { let p = NSOpenPanel(); p.canChooseFiles = false; p.canChooseDirectories = true; p.canCreateDirectories = true; if p.runModal() == .OK, let url = p.url { receive = url } }.disabled(session.running)
                        Button("Open") { try? FileManager.default.createDirectory(at: receive, withIntermediateDirectories: true); NSWorkspace.shared.open(receive) }
                    }
                }
                DisclosureGroup("Advanced network settings") {
                    TextField("Mac local IPv4 address (optional)", text: $ip).textFieldStyle(.roundedBorder).disabled(session.running)
                }.padding(10)
                Label("Private trusted Wi-Fi only. HTTP is not encrypted; anyone with the link can transfer files. Leaving this screen stops the session.", systemImage: "exclamationmark.shield").font(.caption).foregroundStyle(.secondary)
            }.frame(maxWidth: .infinity, alignment: .leading)
        }.onDisappear { session.stop() }
    }
}
