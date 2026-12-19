import Foundation

/// 接入外接电源的一次性衔接。以秒为单位，图标刷新不会把时间归零。
struct PlugInTransition: Sendable, Equatable {
    static let duration: TimeInterval = 1.65
    let elapsed: TimeInterval

    // 中央内容短暂让位，电源符号上移后再恢复。
    var centerOpacity: CGFloat { 1 - smoothstep(0, 0.15, elapsed) + smoothstep(0.77, 1.02, elapsed) }
    var opening: CGFloat { smoothstep(0.46, 0.79, elapsed) }
    var dock: CGFloat { smoothstep(0.50, 0.93, elapsed) }

    var symbolHeight: CGFloat {
        let pop = 0.52 + 0.86 * smoothstep(0.06, 0.29, elapsed) - 0.14 * smoothstep(0.29, 0.46, elapsed)
        return lerp(pop, DuoSpec.powerSymbolHeight, dock)
    }

    /// 顶部显示数字时，符号在中央缩小淡出，避开数字。
    func symbolOpacity(embedded: CGFloat) -> CGFloat {
        smoothstep(0.06, 0.19, elapsed) * (1 - embedded * smoothstep(0.66, 0.9, elapsed))
    }

    func symbolOffset(embedded: CGFloat) -> CGFloat {
        DuoSpec.powerSymbolOffset * dock * (1 - embedded)
    }

    /// 闪电归位后，沿真实轨道向两侧各扫一次，保留电量弧长和圆点的位置。
    func highlights(loop: LoopShape, lineWidth: CGFloat, bottomGap: CGFloat,
                    topGap: CGFloat, tint: DuoTint?) -> [DuoMark] {
        let progress = (elapsed - 0.83) / (Self.duration - 0.83)
        let span = 0.5 - topGap - bottomGap
        guard span > 0, progress > 0, progress < 1 else { return [] }
        let alpha = smoothstep(0, 0.14, progress) * (1 - smoothstep(0.70, 1, progress))
        let head = topGap + span * (1 - pow(1 - progress, 1.4))
        func pair(length: CGFloat, width: CGFloat) -> [DuoMark] {
            let tail = max(topGap, head - span * length)
            return [
                .stroke(loop.path(from: 0.5 - head, to: 0.5 - tail), width: lineWidth * width),
                .stroke(loop.path(from: 0.5 + tail, to: 0.5 + head), width: lineWidth * width),
            ]
        }
        let trail = DuoMark.layer(alpha: 0.55, DuoMark.withTint(tint, pair(length: 0.37, width: 1)))
        return [.layer(alpha: alpha, [trail] + pair(length: 0.15, width: 1.16))]
    }
}
