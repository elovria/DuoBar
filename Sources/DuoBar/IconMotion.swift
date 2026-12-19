import Foundation

/// 每个部件可独立淡入。快速切换时，从当前各层权重继续，不跳回上一个完整图标。
struct IconMotion {
    struct Layer: Sendable, Equatable {
        let state: IconState
        var opacity: CGFloat
    }

    struct Frame: Sendable, Equatable {
        // 字典只包含正在过渡的部件，其他部件按最新读数绘制。
        var layers: [Slot: [Layer]] = [:]
        var pulses: [Int: CGFloat] = [:]
        var focusedDot: Int?
        var plugIn: PlugInTransition?

        var inFlight: Bool { !layers.isEmpty || !pulses.isEmpty || plugIn != nil }
        var hasTint: Bool { layers.values.contains { $0.contains { $0.state.hasTint } } }

        func scale(at index: Int) -> CGFloat {
            if focusedDot == index { return 1.32 }
            return 1 + 0.26 * (pulses[index] ?? 0)
        }
    }

    private struct Transition {
        let sources: [Layer]
        let start: TimeInterval
        let duration: TimeInterval
    }

    private(set) var target: IconState?
    private var transitions: [Slot: Transition] = [:]
    private var beats: [Int: TimeInterval] = [:]

    private var plugInStart: TimeInterval?
    private var previewTint: DuoTint?

    /// 设置页复用菜单栏的时钟，不改动实际电源读数。
    mutating func previewPlugIn(now: TimeInterval, tint: DuoTint?) {
        guard target?.ring?.kind == .battery else { return }
        previewTint = tint
        plugInStart = now
    }

    mutating func update(_ state: IconState, now: TimeInterval, animated: Bool, allowPlugIn: Bool = true) {
        defer { target = state }
        guard let old = target, animated else {
            transitions.removeAll()
            beats.removeAll()
            plugInStart = nil
            return
        }

        // 一次接电可能先报告已接通，之后才开始充电。只在从电池切到外接电源时触发。
        if !allowPlugIn || state.ring?.kind != .battery || state.ring?.power == nil {
            plugInStart = nil
        } else if old.ring?.power != state.ring?.power {
            if state.ring?.power == .battery {
                plugInStart = nil
            } else if old.ring?.kind == .battery && old.ring?.power == .battery {
                plugInStart = now
            }
        }
        guard old != state else { return }
        let visible = frame(at: now)
        func source(_ slot: Slot) -> [Layer] {
            visible.layers[slot] ?? [Layer(state: old, opacity: 1)]
        }
        // 同一指标的连续数值采样直接更新。切换指标、接电和颜色变化才过渡。
        if old.ring?.kind != state.ring?.kind || old.ring?.power != state.ring?.power
            || old.ring?.tint != state.ring?.tint || (old.dots == nil) != (state.dots == nil) {
            transitions[.ring] = Transition(sources: source(.ring), start: now, duration: 0.22)
        }
        if old.center?.kind != state.center?.kind || old.center?.tint != state.center?.tint
            || (old.ring == nil) != (state.ring == nil) {
            transitions[.center] = Transition(sources: source(.center), start: now, duration: 0.15)
        }
        if old.dots?.metric != state.dots?.metric
            || old.dots?.lights.map({ $0?.indicator }) != state.dots?.lights.map({ $0?.indicator }) {
            transitions[.dots] = Transition(sources: source(.dots), start: now, duration: 0.18)
            beats.removeAll()
        } else if let previous = old.dots, let current = state.dots, current.isIndicators {
            for (index, pair) in zip(previous.lights, current.lights).enumerated() {
                if let before = pair.0, let after = pair.1, before.on != after.on { beats[index] = now }
            }
        }
    }

    func frame(at now: TimeInterval) -> Frame {
        guard let target else { return Frame() }
        var result = Frame()
        if let start = plugInStart, now >= start, now - start < PlugInTransition.duration {
            result.plugIn = PlugInTransition(elapsed: now - start)
        }
        for (slot, transition) in transitions {
            let t = min(max((now - transition.start) / transition.duration, 0), 1)
            guard t < 1 else { continue }
            let alpha = 1 - (1 - t) * (1 - t)
            var layers = transition.sources.compactMap { sample -> Layer? in
                let weight = sample.opacity * (1 - alpha)
                return weight > 0.002 ? Layer(state: sample.state, opacity: weight) : nil
            }
            // 合并反向切换时重复的状态，避免叠加导致变暗。
            if let i = layers.firstIndex(where: { $0.state == target }) {
                layers[i].opacity += alpha
            } else if alpha > 0 {
                layers.append(Layer(state: target, opacity: alpha))
            }
            result.layers[slot] = layers
        }
        // 只有在未插电时手动点预览才会走这里。仅替换绘制层，结尾淡回真实状态。
        if let phase = result.plugIn, target.ring?.power == .battery {
            var connected = target
            connected.ring?.power = .charging
            connected.ring?.tint = previewTint
            let alpha = smoothstep(0, 0.2, phase.elapsed) * (1 - smoothstep(1.42, PlugInTransition.duration, phase.elapsed))
            result.layers[.ring] = [Layer(state: target, opacity: 1 - alpha), Layer(state: connected, opacity: alpha)]
                .filter { $0.opacity > 0 }
        }
        for (i, start) in beats {
            let t = min(max((now - start) / 0.24, 0), 1)
            if t < 1 { result.pulses[i] = sin(t * .pi) * (1.25 - 0.5 * t) }
        }
        return result
    }
}
