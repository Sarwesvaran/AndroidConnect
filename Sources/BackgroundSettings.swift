import SwiftUI
import Combine
import ServiceManagement
import AppKit

struct BackgroundSettingsView: View {
    private let service = SMAppService.agent(plistName: "com.sarvstechnologies.androidconnect.usb-monitor.plist")
    @State private var status: SMAppService.Status = .notRegistered
    @State private var error: String?
    @State private var monitorStatus = "Not checked"
    @State private var probeResult: String?
    @State private var probing = false
    private let refreshTimer = Timer.publish(every: 3, on: .main, in: .common).autoconnect()
    private var enabled: Bool { status == .enabled || status == .requiresApproval }
    private var statusText: String {
        switch status {
        case .enabled: return "Registered · check monitor status below"
        case .requiresApproval: return "Waiting for macOS background permission"
        case .notRegistered: return "Disabled"
        case .notFound: return "Background service not found"
        @unknown default: return "Unknown service status"
        }
    }
    var body: some View {
        GroupBox("USB & background behavior") {
            VStack(alignment: .leading, spacing: 10) {
                Toggle("Automatically open Android Connect when an Android phone connects", isOn: Binding(get: { enabled }, set: { setEnabled($0) }))
                    .toggleStyle(.checkbox)
                Label(statusText, systemImage: status == .enabled ? "checkmark.circle.fill" : "info.circle")
                    .foregroundStyle(status == .enabled ? Color.green : Color.secondary).font(.caption)
                Text("Runs a small background monitor after login, even when the main app is quit. It watches for Android MTP interfaces without opening a USB session. Unlock the phone and select File Transfer. If Android Connect is closed, it opens and attempts to connect. If already open, use Connect as usual.").font(.callout).foregroundStyle(.secondary)
                Button("Open Login Items Settings") { SMAppService.openSystemSettingsLoginItems() }
                Text(monitorStatus).font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
                if let probeResult { Text(probeResult).font(.caption).textSelection(.enabled) }
                Button("Test USB detection") { probe() }.disabled(probing)
                if let error { Text(error).font(.caption).foregroundStyle(.red).textSelection(.enabled) }
                Button("Refresh status") { refresh() }
            }.frame(maxWidth: .infinity, alignment: .leading).padding(10)
        }
        .onAppear { refresh() }
        .onReceive(refreshTimer) { _ in refresh() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in refresh() }
    }
    private func refresh() {
        status = service.status
        let url = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/AndroidConnect/usb-monitor-status.txt")
        guard status == .enabled else { monitorStatus = "Background monitoring is not active."; return }
        guard let attributes = try? FileManager.default.attributesOfItem(atPath: url.path), let modified = attributes[.modificationDate] as? Date,
              Date().timeIntervalSince(modified) < 15, let text = try? String(contentsOf: url, encoding: .utf8) else {
            monitorStatus = "Registered, but no recent monitor heartbeat. Check Login Items or run the diagnostic script."
            return
        }
        monitorStatus = text
    }
    private func probe() {
        guard !probing else { return }
        probing = true; probeResult = nil
        let url = Bundle.main.bundleURL.appendingPathComponent("Contents/MacOS/usb-monitor")
        DispatchQueue.global(qos: .utility).async {
            let process = Process(); let pipe = Pipe()
            process.executableURL = url; process.arguments = ["--probe"]
            process.standardOutput = pipe; process.standardError = pipe
            let result: String
            do { try process.run(); let data = pipe.fileHandleForReading.readDataToEndOfFile(); process.waitUntilExit(); result = String(decoding: data, as: UTF8.self) }
            catch { result = error.localizedDescription }
            DispatchQueue.main.async { probeResult = result; probing = false }
        }
    }
    private func setEnabled(_ value: Bool) {
        error = nil
        do {
            if value {
                let path = Bundle.main.bundleURL.standardizedFileURL.path
                let homeApps = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications").path + "/"
                guard path.hasPrefix("/Applications/") || path.hasPrefix(homeApps) else {
                    error = "Move Android Connect.app to Applications, open it from there, and enable monitoring again."
                    return
                }
                try service.register()
            } else { try service.unregister() }
        } catch { self.error = error.localizedDescription }
        refresh()
    }
}
