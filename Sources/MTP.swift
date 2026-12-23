import Foundation
#if canImport(Darwin)
import Darwin
#else
import Glibc
#endif
struct Store: Codable, Identifiable, Hashable { let id: UInt32; let name: String; let capacity: UInt64; let free: UInt64 }
struct Phone: Codable {
    let name: String
    let stores: [Store]
    let usbSpeed: Int?
    var linkDescription: String {
        // libusb_speed describes the negotiated link, not the descriptor's USB capability.
        switch usbSpeed {
        case 1: return "USB Low-Speed · 1.5 Mb/s"
        case 2: return "USB Full-Speed · 12 Mb/s"
        case 3: return "USB 2.0 High-Speed · 480 Mb/s"
        case 4: return "USB 3.x SuperSpeed · 5 Gb/s"
        case 5: return "USB 3.x SuperSpeed+ · 10 Gb/s"
        case 6: return "USB 3.2 SuperSpeed+ · 20 Gb/s"
        default: return "USB link speed unavailable"
        }
    }
}
typealias TransferObserver = @Sendable (TransferEvent) -> Void
private struct MTPProgress: Decodable { let progress: Bool; let sent: UInt64; let total: UInt64 }
private struct USBTransferReporter {
    let name: String
    let label: String
    let total: UInt64
    let observer: TransferObserver?
    let id = UUID().uuidString
    var bytes: UInt64 = 0
    func emit(_ state: TransferEvent.State) {
        observer?(TransferEvent(id: id, name: name, label: label,
                                bytes: state == .completed ? total : bytes, total: total, state: state))
    }
    mutating func advance(_ sent: UInt64, _ reportedTotal: UInt64) {
        guard reportedTotal > 0 else { return }
        // libmtp may count transport overhead; normalize its reported fraction to file bytes.
        let scaled = reportedTotal.dividingFullWidth(total.multipliedFullWidth(by: min(sent, reportedTotal))).quotient
        bytes = max(bytes, scaled)
        emit(.progress)
    }
}
struct RemoteFile: Codable, Identifiable, Hashable { let id: UInt32; let name: String; let size: UInt64; let folder: Bool }
struct MTPError: LocalizedError { let message: String; var errorDescription: String? { message } }
actor MTP {
    static let root = UInt32.max
    private let helperOverride: URL?
    init(helper: URL? = nil) { helperOverride = helper }
    private var process: Process?
    private var input: FileHandle?
    private var output: FileHandle?
    private var logURL: URL?
    private var buffer = Data()
    private func start() throws {
        guard let helper = helperOverride ?? Bundle.main.url(forResource: "mtp-helper", withExtension: nil) else { throw MTPError(message: "MTP helper missing. Rebuild with scripts/build.sh.") }
        let fm = FileManager.default
        let dir = fm.temporaryDirectory.appendingPathComponent("android-connect-" + UUID().uuidString, isDirectory: true)
        try fm.createDirectory(at: dir, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        let log = dir.appendingPathComponent("stderr.log")
        do {
            guard fm.createFile(atPath: log.path, contents: nil) else { throw MTPError(message: "Cannot create MTP diagnostic file") }
            let errors = try FileHandle(forWritingTo: log); defer { try? errors.close() }
            let p = Process(); p.executableURL = helper; p.arguments = ["serve"]
            let requests = Pipe(), replies = Pipe()
            p.standardInput = requests; p.standardOutput = replies; p.standardError = errors
            // Handle a disconnected helper as EPIPE rather than terminating the UI.
            signal(SIGPIPE, SIG_IGN)
            try p.run()
            try? requests.fileHandleForReading.close()
            try? replies.fileHandleForWriting.close()
            process = p; input = requests.fileHandleForWriting; output = replies.fileHandleForReading; logURL = log; buffer = Data()
        } catch { try? fm.removeItem(at: dir); throw error }
    }
    func disconnect() {
        // Closing stdin requests a normal session release; helper bounds close to 15s.
        try? input?.close(); try? output?.close()
        process?.waitUntilExit()
        process = nil; input = nil; output = nil; buffer = Data()
        if let logURL { try? FileManager.default.removeItem(at: logURL.deletingLastPathComponent()) }
        logURL = nil
    }
    func isConnected() -> Bool { process?.isRunning == true }
    private func details() -> String {
        guard let logURL, let h = try? FileHandle(forReadingFrom: logURL) else { return "" }
        defer { try? h.close() }
        guard let size = try? h.seekToEnd() else { return "" }
        try? h.seek(toOffset: size > 6000 ? size - 6000 : 0)
        return String(decoding: (try? h.readToEnd()) ?? Data(), as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
    }
    private func readReply(_ handle: FileHandle) throws -> Data {
        while true {
            if let end = buffer.firstIndex(of: 10) {
                let reply = Data(buffer[..<end]); buffer.removeSubrange(...end); return reply
            }
            guard buffer.count < 64 * 1024 * 1024 else { throw MTPError(message: "MTP response exceeds 64 MB") }
            var chunk = [UInt8](repeating: 0, count: 65536)
            let count = chunk.withUnsafeMutableBytes { read(handle.fileDescriptor, $0.baseAddress, $0.count) }
            if count < 0 && errno == EINTR { continue }
            guard count > 0 else { throw MTPError(message: "USB helper closed the session") }
            buffer.append(contentsOf: chunk.prefix(count))
        }
    }
    private func run(_ args: [String], progress: ((UInt64, UInt64) -> Void)? = nil) throws -> Data {
        guard let input, let output, process?.isRunning == true else {
            disconnect(); throw MTPError(message: "USB session is closed. Reconnect the phone before retrying.")
        }
        do {
            let request = args.map { $0.utf8.map { String(format: "%02x", Int($0)) }.joined() }.joined(separator: "\t") + "\n"
            try input.write(contentsOf: Data(request.utf8))
            while true {
                let reply = try readReply(output)
                if let frame = try? JSONDecoder().decode(MTPProgress.self, from: reply), frame.progress {
                    progress?(frame.sent, frame.total)
                } else { return reply }
            }
        } catch {
            let diagnostic = details()
            disconnect()
            throw MTPError(message: "USB \(args.first ?? "operation") failed. Session closed; reconnect before retrying.\n" + (diagnostic.isEmpty ? error.localizedDescription : diagnostic))
        }
    }
    func info() throws -> Phone {
        disconnect()
        try start()
        do { return try JSONDecoder().decode(Phone.self, from: run(["info"])) }
        catch { disconnect(); throw error }
    }
    func list(_ store: UInt32, _ parent: UInt32) throws -> [RemoteFile] { try JSONDecoder().decode([RemoteFile].self, from: run(["list", String(store), String(parent)])) }
    func upload(_ url: URL, store: UInt32, parent: UInt32, label: String = "Sending to Android · USB / MTP", observer: TransferObserver? = nil) throws {
        let attrs = try FileManager.default.attributesOfItem(atPath: url.path)
        let size = (attrs[.size] as? NSNumber)?.uint64Value ?? 0
        var reporter = USBTransferReporter(name: url.lastPathComponent, label: label, total: size, observer: observer)
        reporter.emit(.start)
        do {
            _ = try run(["put", String(store), String(parent), url.path, url.lastPathComponent]) { reporter.advance($0, $1) }
            reporter.emit(.completed)
        } catch { reporter.emit(.failed); throw error }
    }
    func download(_ file: RemoteFile, store: UInt32, to directory: URL, label: String = "Receiving from Android · USB / MTP", observer: TransferObserver? = nil) throws {
        var reporter = USBTransferReporter(name: file.name, label: label, total: file.size, observer: observer)
        reporter.emit(.start)
        var success = false
        defer { reporter.emit(success ? .completed : .failed) }
        guard !file.name.isEmpty, file.name != ".", file.name != "..", !file.name.contains("/"), !file.name.contains(":"), !file.name.contains("\0") else { throw MTPError(message: "Unsafe remote filename") }
        let dest = directory.appendingPathComponent(file.name)
        let fm = FileManager.default
        guard !fm.fileExists(atPath: dest.path) else { throw MTPError(message: "Destination already exists: \(file.name)") }
        let temp = directory.appendingPathComponent(".android-connect-\(UUID().uuidString).partial")
        defer { try? fm.removeItem(at: temp) }
        _ = try run(["get", String(file.id), file.name, String(store), temp.path]) { reporter.advance($0, $1) }
        let attrs = try fm.attributesOfItem(atPath: temp.path)
        guard (attrs[.size] as? NSNumber)?.uint64Value == file.size else { throw MTPError(message: "Downloaded size does not match; partial file removed") }
        try fm.moveItem(at: temp, to: dest)
        success = true
    }
    func delete(_ file: RemoteFile, store: UInt32, parent: UInt32) throws {
        guard !file.folder else { throw MTPError(message: "Folder deletion is not supported") }
        _ = try run(["delete", String(file.id), file.name, String(store), String(parent), String(file.size)])
    }
    // Android devices do not consistently implement native MTP CopyObject/MoveObject.
    // Stage one file at a time locally and verify the destination byte for byte.
    // A move removes the source only AFTER verification succeeds.
    func copy(_ file: RemoteFile, from source: UInt32, parent sourceParent: UInt32,
              to destination: UInt32, parent destinationParent: UInt32, move: Bool, label: String = "Copy / Move", observer: TransferObserver? = nil) throws {
        guard !file.folder, source != destination || sourceParent != destinationParent else {
            throw MTPError(message: "Choose a different destination folder; only regular files are supported")
        }
        let original = try list(source, sourceParent)
        guard original.contains(file) else { throw MTPError(message: "Source changed; select the file again") }
        let existing = try list(destination, destinationParent)
        guard !existing.contains(where: { $0.name == file.name }) else { throw MTPError(message: "Destination already exists: \(file.name)") }
        let fm = FileManager.default
        let temp = fm.temporaryDirectory.appendingPathComponent("android-connect-copy-" + UUID().uuidString, isDirectory: true)
        try fm.createDirectory(at: temp, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        defer { try? fm.removeItem(at: temp) }
        let verification = temp.appendingPathComponent("verify-" + UUID().uuidString, isDirectory: true)
        try fm.createDirectory(at: verification, withIntermediateDirectories: false)
        try download(file, store: source, to: temp, label: label + " · Read (1/3)", observer: observer)
        let local = temp.appendingPathComponent(file.name)
        try upload(local, store: destination, parent: destinationParent, label: label + " · Write (2/3)", observer: observer)
        let entries = try list(destination, destinationParent).filter { $0.name == file.name && !$0.folder && $0.size == file.size }
        guard entries.count == 1 else { throw MTPError(message: "Destination could not be verified. Source retained; inspect the destination before retrying.") }
        try download(entries[0], store: destination, to: verification, label: label + " · Readback (3/3)", observer: observer)
        let validation = USBTransferReporter(name: file.name, label: label + " · Verify" + (move ? " and remove source" : ""), total: 0, observer: observer)
        validation.emit(.start)
        // All three USB legs are finished; wait for integrity verification and
        // (for move) source deletion before marking the overall operation complete.
        validation.emit(.progress)
        do {
            guard try sameContents(local, verification.appendingPathComponent(file.name)) else {
                throw MTPError(message: "Destination verification failed. Source retained; inspect the destination before retrying.")
            }
            if move { try delete(file, store: source, parent: sourceParent) }
            validation.emit(.completed)
        } catch { validation.emit(.failed); throw error }
    }
    private func sameContents(_ first: URL, _ second: URL) throws -> Bool {
        let a = try FileHandle(forReadingFrom: first); defer { try? a.close() }
        let b = try FileHandle(forReadingFrom: second); defer { try? b.close() }
        while true {
            let x = try a.read(upToCount: 1024 * 1024) ?? Data()
            let y = try b.read(upToCount: 1024 * 1024) ?? Data()
            if x != y { return false }; if x.isEmpty { return true }
        }
    }

}
