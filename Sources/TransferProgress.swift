import Foundation

// Both the USB helper and the browser server report actual transferred bytes.
struct TransferEvent: Codable, Sendable {
    enum State: String, Codable, Sendable { case start, progress, completed, failed }
    let id: String
    let name: String
    let label: String
    let bytes: UInt64
    let total: UInt64
    let state: State
}

struct TransferMeter: Identifiable {
    private(set) var event: TransferEvent
    private(set) var speed: Double = 0
    private let startedAt: TimeInterval
    private var sampleBytes: UInt64
    private var sampleTime: TimeInterval
    private(set) var lastUpdate: TimeInterval
    var id: String { event.id }
    var active: Bool { event.state == .start || event.state == .progress }
    var fraction: Double {
        if event.state == .completed { return 1 }
        guard event.total > 0 else { return 0 }
        // Do not indicate success while MTP or the HTTP destination is finalizing.
        return min(0.99, Double(min(event.bytes, event.total)) / Double(event.total))
    }
    init(_ event: TransferEvent, now: TimeInterval = ProcessInfo.processInfo.systemUptime) {
        self.event = event; startedAt = now; sampleBytes = event.bytes; sampleTime = now; lastUpdate = now
    }
    mutating func update(_ next: TransferEvent, now: TimeInterval = ProcessInfo.processInfo.systemUptime) {
        guard next.id == id, active, next.bytes >= event.bytes else { return }
        let elapsed = now - sampleTime
        if elapsed >= 0.15 {
            let measured = Double(next.bytes - sampleBytes) / elapsed
            speed = speed == 0 ? measured : 0.4 * speed + 0.6 * measured
            sampleBytes = next.bytes; sampleTime = now
        }
        event = next; lastUpdate = now
    }
    var elapsed: TimeInterval? {
        guard event.state == .completed else { return nil }
        return max(0, lastUpdate - startedAt)
    }
    var averageSpeed: Double? {
        guard let elapsed, elapsed >= 0.15, event.total > 0 else { return nil }
        return Double(event.total) / elapsed
    }
    func liveSpeed(now: TimeInterval) -> Double? {
        guard active, now - lastUpdate <= 3, speed > 0, speed.isFinite else { return nil }
        return speed
    }
    func eta(now: TimeInterval) -> Double? {
        guard event.bytes < event.total, let rate = liveSpeed(now: now) else { return nil }
        let seconds = Double(event.total - event.bytes) / rate
        return seconds.isFinite ? seconds : nil
    }
    mutating func fail() {
        guard active else { return }
        update(TransferEvent(id: id, name: event.name, label: event.label,
                             bytes: event.bytes, total: event.total, state: .failed))
    }
}
