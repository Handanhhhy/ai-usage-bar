import SwiftUI

struct Row: Decodable { let label: String; let left: Double; let resets_at: Double; let scoped: Bool }

struct ProviderState {
    let name: String
    var rows: [Row] = []        // last successful rows, kept through errors
    var error: String?
}

final class Model: ObservableObject {
    @Published var providers = [ProviderState(name: "Claude"), ProviderState(name: "Codex")]
    @Published var updated: Date?
    @Published var busy = false
    /// Show how much is used rather than how much is left. Remembered across launches.
    @Published var showUsed = UserDefaults.standard.object(forKey: "showUsed") as? Bool ?? true {
        didSet { UserDefaults.standard.set(showUsed, forKey: "showUsed") }
    }

    func percent(_ left: Double) -> Double { showUsed ? 100 - left : left }
}

/// Opaque panel with System Settings style cards and Batteries widget style rings.
struct Panel: View {
    @ObservedObject var model: Model
    let refresh: () -> Void
    let quit: () -> Void
    @Environment(\.colorScheme) var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(model.providers, id: \.name) { p in
                HStack {
                    Text(p.name).fontWeight(.semibold)
                    Spacer()
                    Button { model.showUsed.toggle() } label: {
                        HStack(spacing: 3) {
                            Text(model.showUsed ? "Used" : "Remaining")
                            Image(systemName: "chevron.up.chevron.down").font(.system(size: 8, weight: .semibold))
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).focusable(false)
                    .help(model.showUsed ? "Show remaining" : "Show used")
                }
                .font(.system(size: 11)).foregroundStyle(.secondary)
                .padding(.leading, 10).padding(.trailing, 14).padding(.top, 4)
                card(p)
            }
            footer
        }
        .padding(12)
        .frame(width: 310)
        .background(Color(nsColor: .windowBackgroundColor))
        .clipShape(shape(14))
        .overlay(shape(14).strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.5))
    }

    func shape(_ r: CGFloat) -> RoundedRectangle { RoundedRectangle(cornerRadius: r, style: .continuous) }

    func card(_ p: ProviderState) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(p.rows.enumerated()), id: \.element.label) { i, row in
                if i > 0 { Divider().padding(.leading, 56) }
                RowView(row: row, percent: model.percent(row.left))
            }
            if p.error != nil || p.rows.isEmpty {
                Text(message(p.error))
                    .font(.system(size: 11)).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
            }
        }
        .background(shape(10).fill(scheme == .dark ? Color.white.opacity(0.07) : .white))
    }

    func message(_ error: String?) -> String {
        guard let error else { return "Loading…" }
        return error.contains("429") ? "Rate limited. Retrying within 5 minutes." : "Update failed: " + error
    }

    var footer: some View {
        HStack(spacing: 14) {
            Text(model.busy ? "Updating…"
                 : model.updated.map { "Updated " + $0.formatted(date: .omitted, time: .shortened) } ?? "")
                .font(.system(size: 11)).foregroundStyle(.secondary)
            Spacer()
            Button(action: refresh) { Image(systemName: "arrow.clockwise") }
                .disabled(model.busy).help("Refresh").accessibilityLabel("Refresh")
                .keyboardShortcut("r")
            Button(action: quit) { Image(systemName: "power") }
                .help("Quit").accessibilityLabel("Quit")
                .keyboardShortcut("q")
        }
        .buttonStyle(.borderless)
        .focusable(false)
        .font(.system(size: 12, weight: .medium))
        .padding(.horizontal, 10).padding(.top, 6)
    }
}

struct RowView: View {
    let row: Row
    let percent: Double

    var title: String {
        let parts = row.label.split(separator: " ", maxSplits: 1).map(String.init)
        let span = ["5h": "5-Hour", "7d": "Weekly"][parts[0]] ?? parts[0]
        return parts.count > 1 ? "\(parts[1]) \(span)" : span
    }

    var resetDate: Date { Date(timeIntervalSince1970: row.resets_at) }

    var countdown: String {
        let m = max(0, Int(resetDate.timeIntervalSinceNow) / 60)
        if m >= 1440 { return "Resets in \(m / 1440)d \(m / 60 % 24)h" }
        return m >= 60 ? "Resets in \(m / 60)h \(m % 60)m" : "Resets in \(m)m"
    }

    var date: String {
        let time = resetDate.formatted(date: .omitted, time: .shortened)
        if Calendar.current.isDateInToday(resetDate) { return "Today at " + time }
        return resetDate.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()) + " at " + time
    }

    var tint: Color { row.left <= 10 ? .red : row.left <= 25 ? .orange : .green }

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle().stroke(tint.opacity(0.2), lineWidth: 4.5)
                Circle().trim(from: 0, to: percent / 100)
                    .stroke(tint, style: StrokeStyle(lineWidth: 4.5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            .frame(width: 30, height: 30)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 13))
                Group {
                    Text(countdown)
                    Text(date)
                }
                .lineLimit(1).fixedSize()
                .font(.system(size: 11)).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            Text("\(Int(percent.rounded()))%")
                .font(.system(size: 17, weight: .semibold, design: .rounded)).monospacedDigit()
        }
        .padding(.horizontal, 14).padding(.vertical, 9)
        .accessibilityElement(children: .combine)
    }
}
