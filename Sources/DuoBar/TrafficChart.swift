import SwiftUI

/// 首页和详情共用方向、配色和单位。第一帧还没有速率，留出位置避免网络名跳动。
struct TrafficLabels {
    let download: String
    let upload: String

    init(_ sample: ThroughputSample?) {
        download = sample.map { MetricReading.speedText($0.download) } ?? "—"
        upload = sample.map { MetricReading.speedText($0.upload) } ?? "—"
    }

    var summary: String { "\(tr("下载")) \(download) · \(tr("上传")) \(upload)" }

    var compact: some View {
        VStack(alignment: .leading, spacing: 1) {
            row(download, symbol: "arrow.down", color: .blue)
            row(upload, symbol: "arrow.up", color: .orange)
        }
        .font(.system(size: 11)).monospacedDigit()
        .frame(width: 77)
    }

    private func row(_ text: String, symbol: String, color: Color) -> some View {
        HStack(spacing: 3) {
            Image(systemName: symbol).foregroundStyle(color).fontWeight(.bold)
            Spacer(minLength: 0)
            Text(text).lineLimit(1).minimumScaleFactor(0.82)
        }
    }
}

/// 两条曲线共用纵轴，按实际采样跨度铺满宽度。指向曲线时同一时刻的两个读数一起变化。
struct TrafficChart: View {
    let history: ThroughputHistory
    @State private var pointer: CGFloat?
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiate

    private var selected: ThroughputHistory.Point? {
        guard let pointer, history.points.count > 1 else { return nil }
        return history.nearest(to: pointer)
    }

    private var timeLabel: String {
        if let selected, let newest = history.points.last {
            let seconds = Int((newest.time - selected.time).rounded())
            return seconds > 0 ? tr("\(seconds) 秒前") : tr("现在")
        }
        let span = Int(history.duration.rounded())
        return span > 0 ? tr("最近 \(span) 秒") : tr("现在")
    }

    var body: some View {
        let labels = TrafficLabels(selected?.rates ?? history.latest)
        VStack(spacing: 6) {
            HStack {
                Text(tr("本机网速")).font(.system(size: 13, weight: .semibold))
                Spacer()
                Text(timeLabel).foregroundStyle(.secondary).font(.system(size: 11))
            }
            .help(tr("合计 Wi-Fi、以太网和 USB 共享网络的流量。将指针移到曲线上查看当时的网速。"))
            HStack(spacing: 12) {
                rate(tr("下载"), labels.download, symbol: "arrow.down", color: .blue)
                rate(tr("上传"), labels.upload, symbol: "arrow.up", color: .orange)
            }
            GeometryReader { geometry in
                Canvas { context, size in
                    draw(in: &context, size: size)
                }
                .contentShape(Rectangle())
                .onContinuousHover { phase in
                    switch phase {
                    case .active(let point): pointer = point.x / max(geometry.size.width, 1)
                    case .ended: pointer = nil
                    }
                }
            }
            .frame(height: 46)
        }
        .monospacedDigit()
        .padding(.horizontal, MenuMetrics.inset)
        .padding(.vertical, 5)
        .accessibilityRepresentation {
            Text(verbatim: "\(tr("本机网速")) · \(timeLabel) · \(labels.summary)")
                .accessibilityIdentifier("network.traffic")
        }
    }

    private func rate(_ title: String, _ value: String, symbol: String, color: Color) -> some View {
        HStack(spacing: 3) {
            Image(systemName: symbol).foregroundStyle(color).fontWeight(.bold)
            Text(title).foregroundStyle(.secondary)
            Spacer(minLength: 1)
            Text(value).fontWeight(.medium)
        }
        .font(.system(size: 12))
        .frame(maxWidth: .infinity)
        .lineLimit(1).minimumScaleFactor(0.82)
    }

    private func draw(in context: inout GraphicsContext, size: CGSize) {
        let box = CGRect(origin: .zero, size: size).insetBy(dx: 3, dy: 4)
        let peak = history.points.reduce(1.0) { max($0, $1.rates.download, $1.rates.upload) }
        for y in [box.minY, box.midY, box.maxY] {
            var grid = Path()
            grid.move(to: CGPoint(x: box.minX, y: y))
            grid.addLine(to: CGPoint(x: box.maxX, y: y))
            context.stroke(grid, with: .color(.primary.opacity(0.12)), lineWidth: 0.5)
        }
        guard let focus = selected ?? history.points.last else { return }
        let x = box.minX + box.width * history.fraction(of: focus)
        if selected != nil {
            var cursor = Path()
            cursor.move(to: CGPoint(x: x, y: 0))
            cursor.addLine(to: CGPoint(x: x, y: size.height))
            context.stroke(cursor, with: .color(.secondary), lineWidth: 1)
        }
        func plot(_ key: KeyPath<ThroughputSample, Double>, color: Color, dashed: Bool) {
            func position(_ point: ThroughputHistory.Point) -> CGPoint {
                CGPoint(x: box.minX + box.width * history.fraction(of: point),
                        y: box.maxY - box.height * point.rates[keyPath: key] / peak)
            }
            var line = Path()
            line.addLines(history.points.map(position))
            if history.points.count > 1 {
                var area = line
                area.addLine(to: CGPoint(x: box.maxX, y: box.maxY))
                area.addLine(to: CGPoint(x: box.minX, y: box.maxY))
                area.closeSubpath()
                context.fill(area, with: .linearGradient(Gradient(colors: [color.opacity(0.19), color.opacity(0.02)]),
                                                        startPoint: .zero, endPoint: CGPoint(x: 0, y: box.maxY)))
                context.stroke(line, with: .color(color),
                               style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round,
                                                  dash: dashed ? [4, 3] : []))
            }
            let dot = CGRect(origin: position(focus), size: .zero).insetBy(dx: -2.5, dy: -2.5)
            context.fill(Path(ellipseIn: dot), with: .color(color))
        }
        plot(\.download, color: .blue, dashed: false)
        plot(\.upload, color: .orange, dashed: differentiate)
    }
}
