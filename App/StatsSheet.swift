import AlphabetCore
import Charts
import SwiftUI

struct StatsSheet: View {
    let best: (Mode) -> Int?
    let history: RunHistory

    @Environment(\.dismiss) private var dismiss
    @State private var mode: Mode
    /// Nil only for the moment it takes to read the history.
    @State private var stats: [Mode: Stats]?

    init(mode: Mode, best: @escaping (Mode) -> Int?, history: RunHistory) {
        _mode = State(initialValue: mode)
        self.best = best
        self.history = history
    }

    var body: some View {
        NavigationStack {
            ZStack {
                if let stats = stats?[mode] {
                    // A new identity per mode, so the picked letter and the scrolling start over.
                    StatsContent(mode: mode, stats: stats, best: best(mode)).id(mode)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(.canvas)
            .safeAreaInset(edge: .top) {
                ModePicker(mode: $mode).padding(.horizontal, 20).padding(.vertical, 8).background(.canvas)
            }
            .navigationTitle("stats")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("done") { dismiss() } }
            }
        }
        .tint(.accent)
        .task { stats = await history.stats() }
    }
}

struct StatsContent: View {
    let mode: Mode
    let stats: Stats
    let best: Int?

    var body: some View {
        if stats.runCount == 0 {
            ContentUnavailableView(
                "no runs yet", systemImage: "chart.xyaxis.line",
                description: best.map { Text("your best is \(secondsText($0)). stats start with your next run.") }
                    ?? Text("finish a run and your stats will show up here.")
            )
            .foregroundStyle(.ink, .quiet)
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 36) {
                    Numbers(best: best, average: stats.recentAverage, averagedRuns: stats.averagedRuns, runs: stats.runCount)
                    LetterPace(mode: mode, letters: stats.letters, runs: stats.letterRunCount)
                    Trend(times: stats.trend, best: best)
                }
                .padding(20)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
            .foregroundStyle(.ink)
        }
    }
}

private struct Numbers: View {
    let best: Int?
    let average: Int?
    let averagedRuns: Int
    let runs: Int

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 12) { numbers.frame(maxWidth: .infinity, alignment: .leading) }
            VStack(alignment: .leading, spacing: 16) { numbers }
        }
    }

    @ViewBuilder private var numbers: some View {
        number(best.map(secondsText) ?? "–", Text("best"))
        number(average.map(secondsText) ?? "–", averagedRuns == 1 ? Text("average") : Text("average of last \(averagedRuns)"))
        number(runs.formatted(), runs == 1 ? Text("run") : Text("runs"))
    }

    private func number(_ value: String, _ name: Text) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(.system(.title, design: .rounded, weight: .bold))
                .monospacedDigit()
                .fixedSize()
            name.font(.footnote).foregroundStyle(.quiet)
        }
        .accessibilityElement(children: .combine)
    }
}

/// The alphabet, shaded where this player is slower than their own usual pace.
private struct LetterPace: View {
    let mode: Mode
    let letters: [Stats.Letter]
    let runs: Int

    @State private var picked: Int?

    private static let rows = stride(from: 0, to: 26, by: 7).map { Array($0..<min($0 + 7, 26)) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("letters").font(.headline).accessibilityAddTraits(.isHeader)
            if letters.isEmpty {
                let missing = Stats.runsForLetters - runs
                Text(missing == 1 ? "1 more run to see which letters slow you down." : "\(missing) more runs to see which letters slow you down.")
                    .font(.subheadline)
                    .foregroundStyle(.quiet)
            } else {
                VStack(spacing: 4) {
                    ForEach(Self.rows, id: \.first) { row in
                        HStack(spacing: 4) {
                            ForEach(row, id: \.self) { index in
                                PaceKey(letter: letters[index], isPicked: index == shown.id) { picked = index }
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity)
                LetterDetail(mode: mode, letter: shown, runs: runs)
                Text("seconds from the letter before, in your last \(runs) runs. shaded letters are slower than your usual pace.")
                    .font(.footnote)
                    .foregroundStyle(.quiet)
            }
        }
    }

    /// The slowest letter until another one is tapped.
    private var shown: Stats.Letter {
        picked.map { letters[$0] } ?? letters.max { ($0.wait ?? 0) < ($1.wait ?? 0) } ?? letters[0]
    }
}

private struct PaceKey: View {
    let letter: Stats.Letter
    let isPicked: Bool
    let pick: () -> Void

    var body: some View {
        Button(action: pick) {
            VStack(spacing: 0) {
                Text(String(Mode.letters[letter.id]))
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                Text(letter.wait.map(waitText) ?? " ")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .monospacedDigit()
            }
            .foregroundStyle(letter.pace == .slowest ? .onAccent : .ink)
            .frame(width: 44)
            .frame(minHeight: 52)
            .background(Color.accent.opacity(shade), in: .rect(cornerRadius: 12))
            .overlay {
                if isPicked { RoundedRectangle(cornerRadius: 12).strokeBorder(.ink, lineWidth: 2) }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Mode.letters[letter.id].uppercased())
        .accessibilityValue(letter.wait.map { "\(waitText($0)) seconds" } ?? "")
        .accessibilityAddTraits(isPicked ? .isSelected : [])
    }

    private var shade: Double {
        switch letter.pace {
        case .usual: 0
        case .slow: 0.16
        case .slower: 0.36
        case .slowest: 1
        }
    }
}

private struct LetterDetail: View {
    let mode: Mode
    let letter: Stats.Letter
    let runs: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            if let wait = letter.wait {
                let from = String(Mode.letters[letter.id - 1]), to = String(Mode.letters[letter.id])
                Text(mode == .spaces ? "\(from) → space → \(to): usually \(waitText(wait))" : "\(from) → \(to): usually \(waitText(wait))")
                    .font(.headline)
                (letter.missedRuns == 0 ? Text("never missed") : Text("missed in \(letter.missedRuns) of \(runs) runs"))
                    .font(.subheadline)
                    .foregroundStyle(.quiet)
            } else {
                Text("a").font(.headline)
                Text("the clock starts here, so it has no time")
                    .font(.subheadline)
                    .foregroundStyle(.quiet)
            }
        }
        .monospacedDigit()
        .accessibilityElement(children: .combine)
    }
}

private struct Trend: View {
    let times: [Int]
    let best: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("trend").font(.headline).accessibilityAddTraits(.isHeader)
            if times.count < 2 {
                Text("1 more run to start your trend.")
                    .font(.subheadline)
                    .foregroundStyle(.quiet)
            } else {
                Chart {
                    ForEach(Array(times.enumerated()), id: \.offset) { index, time in
                        LineMark(x: .value("Run", index + 1), y: .value("Seconds", seconds(time)))
                            .foregroundStyle(.accent)
                            .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                            .accessibilityLabel("Run \(index + 1)")
                            .accessibilityValue("\(secondsText(time)) seconds")
                        if times.count <= 20 {
                            PointMark(x: .value("Run", index + 1), y: .value("Seconds", seconds(time)))
                                .foregroundStyle(.accent)
                                .accessibilityHidden(true)
                        }
                    }
                    if let best {
                        RuleMark(y: .value("Best", seconds(best)))
                            .foregroundStyle(.ink)
                            .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                            .accessibilityHidden(true)
                    }
                }
                .chartXAxis(.hidden)
                .chartXScale(domain: 1...times.count, range: .plotDimension(padding: 6))
                .chartYScale(domain: range)
                .chartYAxis {
                    AxisMarks(values: .automatic(desiredCount: 4)) {
                        AxisGridLine().foregroundStyle(Color.ink.opacity(0.12))
                        AxisValueLabel().foregroundStyle(.quiet)
                    }
                }
                .chartPlotStyle { $0.clipped() }
                .frame(height: 200)
                Text("your last \(times.count) runs, in seconds. lower is faster. the dashed line is your best.")
                    .font(.footnote)
                    .foregroundStyle(.quiet)
            }
        }
    }

    /// A run far slower than usual goes off the top, so one
    /// long pause doesn't flatten all the others.
    private var range: ClosedRange<Double> {
        let sorted = times.sorted()
        let low = seconds(min(best ?? sorted[0], sorted[0]))
        let high = seconds(min(sorted[sorted.count - 1], sorted[sorted.count / 2] * 3 / 2))
        let room = max(high - low, 0.5)
        return max(0, low - room * 0.1)...(low + room * 1.08)
    }

    private func seconds(_ hundredths: Int) -> Double { Double(hundredths) / 100 }
}

/// Milliseconds as seconds, such as 0.21.
private func waitText(_ milliseconds: Int) -> String { secondsText((milliseconds + 5) / 10) }
