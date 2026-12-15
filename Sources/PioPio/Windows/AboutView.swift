import AppKit
import SwiftUI

/// About PíoPío: who made it, for whom, and where the code lives.
struct AboutView: View {
    private static let website = URL(string: "https://oscargarrucho.com")!
    private static let repository = URL(string: "https://github.com/oskarko/PioPio")!
    private static let issues = URL(string: "https://github.com/oskarko/PioPio/issues")!

    private var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return String(localized: "Version \(short) (\(build))")
    }

    var body: some View {
        VStack(spacing: 14) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 96, height: 96)
                .accessibilityHidden(true)

            VStack(spacing: 2) {
                Text(verbatim: "PíoPío")
                    .font(.title.bold())
                Text(verbatim: version)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }

            Text("Keeps your Mac awake, and present, for as long as you need.")
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            VStack(spacing: 6) {
                Text("For Mario and Elena, my two little chicks, who keep me awake when I should be resting. 🐣🐣")
                    .italic()
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Text(verbatim: "— Óscar")
                    .foregroundStyle(.secondary)
            }
            .padding(12)
            .frame(maxWidth: .infinity)
            .background(.yellow.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
            .accessibilityElement(children: .combine)

            Text("PíoPío is free and always will be: no ads, no accounts, no tracking. It is open source under the Apache License 2.0.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            // One row when the labels fit, a column when a translation is too long for it.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 16) { links }
                VStack(spacing: 8) { links }
            }
            .font(.callout)

            Text(verbatim: "© 2026 Óscar R. Garrucho")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .padding(24)
        .frame(width: 420)
    }

    @ViewBuilder
    private var links: some View {
        Link(destination: Self.website) {
            Label("oscargarrucho.com", systemImage: "globe")
        }
        .fixedSize()
        Link(destination: Self.repository) {
            Label("Source code", systemImage: "chevron.left.forwardslash.chevron.right")
        }
        .fixedSize()
        Link(destination: Self.issues) {
            Label("Report an issue", systemImage: "ladybug")
        }
        .fixedSize()
    }
}
