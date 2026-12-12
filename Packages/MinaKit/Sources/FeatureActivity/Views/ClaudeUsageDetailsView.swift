import DesignSystem
import SwiftUI

/// The popover: each limit with what is left and when it resets (pure).
struct ClaudeUsageDetailsView: View {
    @Environment(\.minaPalette) private var palette
    let usage: ClaudeUsage?
    var isRefreshing = false
    var failure: String?
    let refresh: () -> Void
    var now = Date.now

    struct Row {
        let title: String
        let window: ClaudeUsage.Window
    }

    /// In the order of the rings, outside in.
    static func rows(of usage: ClaudeUsage) -> [Row] {
        [
            usage.fiveHour.map { Row(title: String(localized: "5-hour limit"), window: $0) },
            usage.week.map { Row(title: String(localized: "Weekly · all models"), window: $0) },
            usage.fable.map { Row(title: String(localized: "Weekly · Fable"), window: $0) },
        ].compactMap { $0 }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("Claude subscription").font(.headline)
                Spacer()
                if let usage {
                    Text("Updated \(usage.updatedAt, format: .relative(presentation: .named))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Button(action: refresh) {
                    if isRefreshing {
                        ProgressView().controlSize(.mini)
                    } else {
                        Image(systemName: "arrow.clockwise")
                    }
                }
                .buttonStyle(.borderless)
                .disabled(isRefreshing)
                .help("Ask Claude Code for the current limits (a tiny Haiku request)")
            }
            if let usage, !usage.isEmpty {
                let rows = Self.rows(of: usage)
                ForEach(Array(rows.enumerated()), id: \.element.title) { index, row in
                    rowView(row, ring: index, of: rows.count)
                }
                if let warning = warning(for: usage) {
                    Label(warning, systemImage: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else {
                Text(
                    failure
                        ?? String(
                            localized:
                                "Not known yet: the limits come with every automation run, or ask Claude Code with the refresh button."
                        )
                )
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            }
            Text("From Claude Code's own reports; work in other Claude sessions shows up with the next update.")
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(width: 320)
    }

    /// The mini rings show where this limit sits in the sidebar footer: all tracks, only its own ring filled.
    private func rowView(_ row: Row, ring: Int, of count: Int) -> some View {
        let remaining = row.window.remaining(at: now)
        var rings = [Double?](repeating: nil, count: count)
        rings[ring] = remaining
        return VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 10) {
                UsageRingsView(remaining: rings, lineWidth: 3, gap: 1.2)
                    .frame(width: 28, height: 28)
                VStack(alignment: .leading, spacing: 1) {
                    Text(row.title).font(.callout.weight(.semibold))
                    Text(resetText(row.window)).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Text(verbatim: "\(Int((remaining * 100).rounded())) %")
                    .font(.title3.weight(.bold).monospacedDigit())
                    .foregroundStyle(UsageRingsView.color(for: remaining, palette: palette))
            }
            ProgressView(value: remaining)
                .progressViewStyle(.linear)
                .tint(UsageRingsView.color(for: remaining, palette: palette))
                .padding(.leading, 36)
        }
        .accessibilityElement(children: .combine)
    }

    private func resetText(_ window: ClaudeUsage.Window) -> String {
        guard let reset = window.resetsAt else { return String(localized: "Reset time unknown") }
        if reset <= now { return String(localized: "Reset — full again") }
        let time =
            Calendar.current.isDateInToday(reset)
            ? reset.formatted(date: .omitted, time: .shortened)
            : reset.formatted(.dateTime.weekday(.abbreviated).hour().minute())
        let left = reset.formatted(.relative(presentation: .numeric))
        return String(localized: "Resets \(time) · \(left)")
    }

    /// The tightest limit, when it runs low.
    private func warning(for usage: ClaudeUsage) -> String? {
        let tight = Self.rows(of: usage).min { $0.window.remaining(at: now) < $1.window.remaining(at: now) }
        guard let tight, ClaudeUsage.Level(remaining: tight.window.remaining(at: now)) != .plenty else { return nil }
        let reset = tight.window.resetsAt.map { $0.formatted(.dateTime.weekday(.abbreviated).hour().minute()) }
        if let reset {
            return String(localized: "\(tight.title) is running low: sessions and automations may stop until \(reset).")
        }
        return String(localized: "\(tight.title) is running low: sessions and automations may stop.")
    }
}

#Preview {
    let now = Date.now
    ClaudeUsageDetailsView(
        usage: ClaudeUsage(
            fiveHour: .init(utilization: 0.41, resetsAt: now.addingTimeInterval(6_000)),
            week: .init(utilization: 0.18, resetsAt: now.addingTimeInterval(300_000)),
            fable: .init(utilization: 0.83, resetsAt: now.addingTimeInterval(300_000))),
        refresh: {}
    )
    .minaTheme(.default)
}

#Preview("Not known yet") {
    ClaudeUsageDetailsView(usage: nil, refresh: {})
        .minaTheme(.default)
}
