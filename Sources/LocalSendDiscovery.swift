import Foundation
import Combine

struct LocalSendPeer: Decodable, Identifiable {
    let id: String
    let alias: String
    let ip: String
    let model: String
}

/// Listens for LocalSend announcements while the phone's device list is refreshed.
/// Discovery is informational; the CLI still probes the selected IP before sending.
final class LocalSendDiscovery: ObservableObject {
    @Published private(set) var peers: [LocalSendPeer] = []
    @Published private(set) var scanning = false
    @Published private(set) var status = "Refresh LocalSend on your phone while scanning."
    private var process: Process?
    private var generation = UUID()
    func scan() {
        guard !scanning else { return }
        guard let python = ["/opt/homebrew/bin/python3", "/usr/local/bin/python3", "/usr/bin/python3"].first(where: { FileManager.default.isExecutableFile(atPath: $0) }),
              let script = Bundle.main.url(forResource: "localsend-discover", withExtension: "py") else { status = "Discovery requires Python 3 and the bundled listener."; return }
        let p = Process(), stdout = Pipe(), stderr = Pipe(), id = UUID()
        generation = id; peers = []; scanning = true; status = "Listening for 10 seconds. Refresh LocalSend on Android now."
        p.executableURL = URL(fileURLWithPath: python); p.arguments = [script.path, "--seconds", "10"]
        p.standardOutput = stdout; p.standardError = stderr; p.standardInput = FileHandle.nullDevice
        process = p
        do { try p.run() } catch { scanning = false; process = nil; status = error.localizedDescription; return }
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let data = stdout.fileHandleForReading.readDataToEndOfFile()
            let errors = stderr.fileHandleForReading.readDataToEndOfFile()
            p.waitUntilExit()
            let result = try? JSONDecoder().decode([LocalSendPeer].self, from: data)
            DispatchQueue.main.async { [weak self] in
                guard let self = self, self.generation == id else { return }
                self.scanning = false; self.process = nil
                if p.terminationStatus == 0, let result = result {
                    self.peers = result; self.status = result.isEmpty ? "No announcements received. Refresh on Android again or enter its IP manually." : "Select a device below. Confirm its identity on your phone."
                } else { self.status = "Discovery failed: " + String(decoding: errors.suffix(1000), as: UTF8.self) }
            }
        }
    }
    func cancel() {
        generation = UUID(); if let p = process, p.isRunning { p.terminate() }; process = nil; scanning = false; status = "Discovery stopped."
    }
    deinit { if let p = process, p.isRunning { p.terminate() } }
}
