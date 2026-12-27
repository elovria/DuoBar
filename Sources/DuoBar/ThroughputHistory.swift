import Foundation

/// 只在网速采样期间保留最近一分钟的数值，不保存网卡或网络名称。
struct ThroughputHistory: Sendable {
    struct Point: Sendable, Equatable {
        let time: TimeInterval
        let rates: ThroughputSample
    }

    private(set) var points: [Point] = []
    var latest: ThroughputSample? { points.last?.rates }
    var duration: TimeInterval {
        guard let first = points.first, let last = points.last else { return 0 }
        return last.time - first.time
    }

    mutating func append(_ rates: ThroughputSample, at time: TimeInterval) {
        if let last = points.last, time <= last.time { points.removeAll() }
        points.removeAll { time - $0.time > 60 }
        points.append(Point(time: time, rates: rates))
    }

    /// 横轴按实际采样时刻排布。曲线和指针使用同一个坐标系。
    func fraction(of point: Point) -> Double {
        guard let first = points.first, duration > 0 else { return 1 }
        return (point.time - first.time) / duration
    }

    func nearest(to fraction: Double) -> Point? {
        guard let first = points.first else { return nil }
        let target = first.time + fraction * duration
        return points.min { abs($0.time - target) < abs($1.time - target) }
    }
}
