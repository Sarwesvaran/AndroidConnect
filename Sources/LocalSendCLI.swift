import Foundation
import Combine

/// Optional integration with the official LocalSend v2 command-line engine.
/// No shell invocation, auto-install, or automatic retries.
final class LocalSendCLI: ObservableObject {
    @Published private(set) var running = false
    @Published private(set) var status = "Ready to send using the official LocalSend CLI."
    @Published private(set) var output = ""
    private var process: Process?
    private var token = UUID()
    static var executable: URL? {
        ["/opt/homebrew/bin/localsend-cli", "/usr/local/bin/localsend-cli"].first { FileManager.default.isExecutableFile(atPath: $0) }.map { URL(fileURLWithPath: $0) }
    }
    func send(files: [URL], destination: String) {
        guard !running else { return }
        let target = destination.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !target.isEmpty, !target.hasPrefix("-"), !files.isEmpty else { status = "Select files and enter the exact device name or IP address."; return }
        guard let exe = Self.executable else { status = "Install localsend-cli using Homebrew first."; return }
        guard files.allSatisfy({ $0.isFileURL && FileManager.default.isReadableFile(atPath: $0.path) }) else { status = "One or more selected files are no longer readable."; return }
        let p = Process(), pipe = Pipe(), id = UUID()
        token = id; output = ""; status = "Sending request to \(target)…"; running = true
        p.executableURL = exe
        p.arguments = ["send", "--to", target] + files.map(\.path)
        p.standardInput = FileHandle.nullDevice; p.standardOutput = pipe; p.standardError = pipe
        process = p
        do { try p.run() } catch { running = false; process = nil; status = error.localizedDescription; return }
        // Drain continuously. Do not block the UI or hold the full output in memory.
        DispatchQueue.global(qos: .utility).async { [weak self] in
            var tail = Data()
            while true {
                let data = pipe.fileHandleForReading.availableData
                if data.isEmpty { break }
                tail.append(data)
                if tail.count > 12000 { tail = Data(tail.suffix(12000)) }
                let display = String(decoding: tail, as: UTF8.self)
                DispatchQueue.main.async { [weak self] in
                    guard let self = self, self.token == id else { return }
                    self.output = display.replacingOccurrences(of: "\u{001b}\\[[0-?]*[ -/]*[@-~]", with: "", options: .regularExpression)
                }
            }
            p.waitUntilExit()
            let code = p.terminationStatus
            DispatchQueue.main.async { [weak self] in
                guard let self = self, self.token == id else { return }
                self.process = nil; self.running = false
                self.status = code == 0 ? "LocalSend reported successful completion." : "LocalSend exited with status \(code). Review its output below."
            }
        }
    }
    func cancel() {
        guard running else { return }
        token = UUID(); if let p = process, p.isRunning { p.terminate() }
        process = nil; running = false; status = "Transfer stopped. Check the phone for partial files before retrying."
    }
    deinit { if let p = process, p.isRunning { p.terminate() } }
}
