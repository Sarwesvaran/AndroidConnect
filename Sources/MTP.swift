import Foundation
#if canImport(Darwin)
import Darwin
#else
import Glibc
#endif
struct Store: Codable, Identifiable, Hashable { let id: UInt32; let name: String; let capacity: UInt64; let free: UInt64 }
struct Phone: Codable { let name: String; let stores: [Store] }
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
    private func run(_ args: [String]) throws -> Data {
        guard let input, let output, process?.isRunning == true else {
            disconnect(); throw MTPError(message: "USB session is closed. Reconnect the phone before retrying.")
        }
        do {
            let request = args.map { $0.utf8.map { String(format: "%02x", Int($0)) }.joined() }.joined(separator: "\t") + "\n"
            try input.write(contentsOf: Data(request.utf8))
            return try readReply(output)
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
    func upload(_ url: URL, store: UInt32, parent: UInt32) throws { _ = try run(["put", String(store), String(parent), url.path, url.lastPathComponent]) }
    func download(_ file: RemoteFile, store: UInt32, to directory: URL) throws {
        guard !file.name.isEmpty, file.name != ".", file.name != "..", !file.name.contains("/"), !file.name.contains(":"), !file.name.contains("\0") else { throw MTPError(message: "Unsafe remote filename") }
        let dest = directory.appendingPathComponent(file.name)
        let fm = FileManager.default
        guard !fm.fileExists(atPath: dest.path) else { throw MTPError(message: "Destination already exists: \(file.name)") }
        let temp = directory.appendingPathComponent(".android-connect-\(UUID().uuidString).partial")
        defer { try? fm.removeItem(at: temp) }
        _ = try run(["get", String(file.id), file.name, String(store), temp.path])
        let attrs = try fm.attributesOfItem(atPath: temp.path)
        guard (attrs[.size] as? NSNumber)?.uint64Value == file.size else { throw MTPError(message: "Downloaded size does not match; partial file removed") }
        try fm.moveItem(at: temp, to: dest)
    }
}
