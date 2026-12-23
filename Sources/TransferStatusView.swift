import SwiftUI

struct TransferStatusView: View {
    let meter: TransferMeter
    private func bytes(_ n: UInt64) -> String {
        ByteCountFormatter.string(fromByteCount: Int64(clamping: n), countStyle: .file)
    }
    private func rate(_ value: Double) -> String {
        bytes(UInt64(min(max(value, 0), Double(Int64.max / 2)))) + "/s"
    }
    private func duration(_ seconds: Double) -> String {
        if seconds >= 86400 { return "> 1 day" }
        let n = Int(ceil(max(0, seconds)))
        if n >= 3600 { return "\(n / 3600)h \((n % 3600) / 60)m" }
        if n >= 60 { return "\(n / 60)m \(n % 60)s" }
        return "\(n)s"
    }
    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            let now = ProcessInfo.processInfo.systemUptime
            let e = meter.event
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    Image(systemName: e.state == .completed ? "checkmark.circle.fill" : e.state == .failed ? "exclamationmark.circle.fill" : "arrow.up.arrow.down.circle")
                        .font(.title2)
                        .foregroundStyle(e.state == .completed ? Color.green : e.state == .failed ? Color.orange : Color.accentColor)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(e.label).font(.caption.weight(.medium)).foregroundStyle(.secondary)
                        Text(e.name).font(.callout.weight(.semibold)).lineLimit(1).truncationMode(.middle).help(e.name)
                    }
                    Spacer()
                    Text(e.state == .completed ? "Complete" : e.state == .failed ? "Failed" : "\(Int(meter.fraction * 100))%")
                        .font(.headline.monospacedDigit())
                }
                ProgressView(value: meter.fraction).tint(e.state == .failed ? Color.orange : e.state == .completed ? Color.green : Color.accentColor)
                HStack(spacing: 12) {
                    Text("\(bytes(min(e.bytes, e.total))) / \(bytes(e.total))")
                    Spacer()
                    if meter.active {
                        if e.bytes == e.total && e.state == .progress {
                            Text("Finalizing…")
                        } else {
                            Text(meter.liveSpeed(now: now).map { rate($0) } ?? "— /s")
                            Text(meter.eta(now: now).map { "ETA " + duration($0) } ?? "ETA —")
                        }
                    } else if let average = meter.averageSpeed, let elapsed = meter.elapsed {
                        Text("Avg " + rate(average))
                        Text(duration(elapsed))
                    }
                }.font(.caption.monospacedDigit()).foregroundStyle(.secondary)
            }.padding(12)
             .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 12))
        }
    }
}
