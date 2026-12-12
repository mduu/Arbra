import DesignSystem
import MinaCore
import SwiftUI

/// One run: state, start time, duration and its result, marked as AI content. Pure.
/// `compact` shows a single summary line and the first lines of the result (for *Today*'s briefing).
public struct RunResultView: View {
    let run: AutomationRun
    let compact: Bool

    public init(run: AutomationRun, compact: Bool = false) {
        self.run = run
        self.compact = compact
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: compact ? 4 : 8) {
            RunSummaryLine(run: run)
            RunResultText(run: run, lineLimit: compact ? 4 : nil)
        }
    }
}

/// State chip, start time and duration of a run.
public struct RunSummaryLine: View {
    let run: AutomationRun

    @Environment(\.minaPalette) private var palette

    public init(run: AutomationRun) {
        self.run = run
    }

    public var body: some View {
        HStack(spacing: 8) {
            RunStateChip(state: run.state)
            Text(run.started.formatted(date: .abbreviated, time: .shortened))
                .font(.callout)
                .foregroundStyle(palette.text)
            TimelineView(.everyMinute) { context in
                Text(AutomationFormat.duration(of: run, now: context.date))
                    .font(.caption)
                    .foregroundStyle(palette.text2)
                    .monospacedDigit()
            }
            .help(run.finished == nil ? "Running for this long" : "How long the run took")
        }
    }
}

/// The result Markdown of a run with the AI accent, or a line saying there is none yet.
struct RunResultText: View {
    let run: AutomationRun
    var lineLimit: Int?

    @Environment(\.minaPalette) private var palette

    var body: some View {
        if run.result.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            Text(run.state.isActive ? "The result appears here when the run finishes." : "The run left no result.")
                .font(.caption)
                .foregroundStyle(palette.text2)
        } else {
            Text(AutomationFormat.markdown(run.result))
                .font(.callout)
                .foregroundStyle(palette.text)
                .lineLimit(lineLimit)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
                .aiAccent()
        }
    }
}

#Preview("Run") {
    RunResultView(run: AutomationFixtures.doneRun)
        .padding()
        .frame(width: 420)
}

#Preview("Compact") {
    VStack(alignment: .leading, spacing: 16) {
        RunResultView(run: AutomationFixtures.doneRun, compact: true)
        RunResultView(run: AutomationFixtures.runningRun, compact: true)
    }
    .padding()
    .frame(width: 360)
}
