import Foundation
import AppKit
import IOKit

// Passive USB registry inspection only: never open a USB device or MTP session.
// Standard still-image interfaces are shared by MTP/PTP, so restrict generic
// class matches to common Android vendors or explicit MTP/Android names.
private let androidVendors: Set<Int> = [0x18d1, 0x04e8, 0x22b8, 0x2717, 0x2a70, 0x22d9, 0x2d95, 0x12d1, 0x0bb4, 0x1004, 0x05c6, 0x17ef, 0x19d2, 0x2a96, 0x2c3f, 0x29a9, 0x2e04]
private func property(_ service: io_registry_entry_t, _ key: String) -> Any? {
    IORegistryEntryCreateCFProperty(service, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()
}
private func number(_ service: io_registry_entry_t, _ key: String) -> Int? {
    (property(service, key) as? NSNumber)?.intValue
}
private func names(_ service: io_registry_entry_t) -> String {
    ["USB Interface Name", "USB Product Name", "USB Vendor Name", "kUSBString", "IOName"].compactMap { property(service, $0) as? String }.joined(separator: " ").lowercased()
}
private func interfaces() -> Set<UInt64>? {
    var iterator: io_iterator_t = 0
    guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOUSBHostInterface"), &iterator) == KERN_SUCCESS else { return nil }
    defer { IOObjectRelease(iterator) }
    var result = Set<UInt64>()
    while true {
        let entry = IOIteratorNext(iterator)
        if entry == 0 { break }
        defer { IOObjectRelease(entry) }
        let type = number(entry, "bInterfaceClass")
        let subclass = number(entry, "bInterfaceSubClass")
        let proto = number(entry, "bInterfaceProtocol")
        var vendor = number(entry, "idVendor")
        let interfaceName = names(entry)
        var description = interfaceName
        // Vendor and product properties are sometimes on an ancestor rather than
        // the interface's immediate parent. Walk the USB service ancestry.
        var current = entry
        var owned = false
        for _ in 0..<8 {
            var parent: io_registry_entry_t = 0
            guard IORegistryEntryGetParentEntry(current, kIOServicePlane, &parent) == KERN_SUCCESS else { break }
            if owned { IOObjectRelease(current) }
            current = parent; owned = true
            vendor = vendor ?? number(parent, "idVendor")
            description += " " + names(parent)
            if number(parent, "idVendor") != nil { break }
        }
        if owned { IOObjectRelease(current) }
        let namedMTP = interfaceName.contains("mtp") || interfaceName.contains("media transfer")
        let standard = type == 6 && subclass == 1 && (proto == 1 || proto == 0)
        let knownAndroid = vendor.map { androidVendors.contains($0) } ?? false
        guard namedMTP || (standard && (knownAndroid || description.contains("android") || description.contains("mtp"))) else { continue }
        var id: UInt64 = 0
        if IORegistryEntryGetRegistryEntryID(entry, &id) == KERN_SUCCESS { result.insert(id) }
    }
    return result
}

private let heartbeat = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/AndroidConnect/usb-monitor-status.txt")
private func report(_ message: String) {
    let text = "\(Date()) · \(message)"
    do {
        try FileManager.default.createDirectory(at: heartbeat.deletingLastPathComponent(), withIntermediateDirectories: true)
        try text.write(to: heartbeat, atomically: true, encoding: .utf8)
    } catch { NSLog("USB monitor status write failed: %@", error.localizedDescription) }
}
private final class USBMonitor {
    private var previous = Set<UInt64>()
    private var opening = false
    private var retry = Set<UInt64>()
    private var lastAttempt = Date.distantPast
    private let appURL: URL
    init(appURL: URL) { self.appURL = appURL }
    func tick() {
        guard let current = interfaces() else { report("USB registry inspection failed"); return }
        report("Running · \(current.count) compatible MTP interface(s)")
        retry.formIntersection(current)
        retry.formUnion(current.subtracting(previous))
        previous = current
        guard !retry.isEmpty, !opening, Date().timeIntervalSince(lastAttempt) >= 10 else { return }
        // Do not launch extra windows or interrupt an active MTP transfer.
        guard NSRunningApplication.runningApplications(withBundleIdentifier: "com.sarvstechnologies.androidconnect").isEmpty else { retry.removeAll(); return }
        opening = true
        lastAttempt = Date()
        let config = NSWorkspace.OpenConfiguration()
        config.activates = true
        config.arguments = ["--usb-auto-launch"]
        NSWorkspace.shared.openApplication(at: appURL, configuration: config) { [weak self] _, error in
            DispatchQueue.main.async {
                self?.opening = false
                if let error { NSLog("Android Connect USB launch failed: %@", error.localizedDescription); report("Launch failed: \(error.localizedDescription)") } else { self?.retry.removeAll(); NSLog("Android Connect USB launch requested") }
            }
        }
    }
}

if CommandLine.arguments.contains("--probe") {
    guard let found = interfaces() else { print("USB registry inspection failed"); exit(1) }
    print("Compatible MTP interfaces: \(found.count)")
    exit(0)
}
let executable = URL(fileURLWithPath: CommandLine.arguments[0]).standardizedFileURL.resolvingSymlinksInPath()
let appURL = executable.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
guard appURL.pathExtension == "app", FileManager.default.fileExists(atPath: appURL.appendingPathComponent("Contents/Info.plist").path) else { exit(1) }
private let monitor = USBMonitor(appURL: appURL)
monitor.tick()
let timer = Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { _ in monitor.tick() }
RunLoop.main.run()
