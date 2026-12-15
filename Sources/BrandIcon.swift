import SwiftUI
import AppKit

struct BrandIcon: View {
    let size: CGFloat
    var body: some View {
        Group {
            if let url = Bundle.main.url(forResource: "Brand", withExtension: "png"), let image = NSImage(contentsOf: url) {
                Image(nsImage: image).resizable().scaledToFit()
            } else {
                Image(systemName: "arrow.left.arrow.right.square.fill").resizable().scaledToFit().foregroundStyle(.teal)
            }
        }.frame(width: size, height: size).accessibilityHidden(true)
    }
}

enum ReleaseInformation {
    static var notes: String {
        guard let url = Bundle.main.url(forResource: "ReleaseNotes", withExtension: "txt"), let text = try? String(contentsOf: url, encoding: .utf8) else { return "See GitHub Releases for the changelog." }
        return text
    }
}

struct ReleaseNotesView: View {
    private var lines: [String] { ReleaseInformation.notes.components(separatedBy: .newlines).filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty } }
    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            ForEach(Array(lines.enumerated()), id: \.offset) { entry in
                let line = entry.element
                if line.hasPrefix("# ") {
                    Text(String(line.dropFirst(2))).font(.title3.bold())
                } else if line.hasPrefix("## ") {
                    Text(String(line.dropFirst(3))).font(.headline).padding(.top, 5)
                } else if line.hasPrefix("- ") {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Image(systemName: "circle.fill").font(.system(size: 5)).foregroundStyle(.teal)
                        Text(String(line.dropFirst(2))).font(.callout).fixedSize(horizontal: false, vertical: true)
                    }
                } else {
                    Text(line).font(.callout).fixedSize(horizontal: false, vertical: true)
                }
            }
        }.textSelection(.enabled)
    }
}
