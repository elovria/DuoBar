import Foundation
import Testing
@testable import DuoBar

struct ChargingAnimationTests {
    private func icon(_ power: PowerState, percent: Int = 25) -> IconState {
        let info = BatteryInfo(hasBattery: true, percent: percent, power: power,
                               isCharged: percent == 100, minutesToEmpty: nil, minutesToFull: nil, lowPowerMode: false)
        return IconState(ring: IconPart(kind: .battery, reading: .battery(info)), center: nil, dots: nil)
    }

    @Test("Only current flow to an internal battery below full enables the charging meter")
    func chargingState() {
        var info = BatteryInfo.placeholder
        info.power = .charging
        info.percent = 13
        info.isCharged = false
        #expect(!info.isActivelyCharging)
        info.hasBattery = true
        #expect(info.isActivelyCharging)
        info.isCharged = true
        #expect(!info.isActivelyCharging)
        info.isCharged = false
        info.percent = 100
        #expect(!info.isActivelyCharging)
        info.percent = 80
        info.power = .pluggedIn
        #expect(!info.isActivelyCharging)
        info.power = .battery
        #expect(!info.isActivelyCharging)
    }

    @Test("One sweep follows the bolt, never restarts on a new percentage and stops scheduling frames")
    func finiteSweep() throws {
        var motion = IconMotion()
        motion.update(icon(.battery), now: 0, animated: true)
        motion.update(icon(.charging), now: 1, animated: true)
        #expect(motion.frame(at: 1.1).chargeProgress == nil)
        for step in 0...48 {
            #expect(motion.frame(at: 1 + Double(step) / 60).inFlight)
        }
        let first = try #require(motion.frame(at: 1.3).chargeProgress)
        motion.update(icon(.charging, percent: 26), now: 1.39, animated: true)
        let later = try #require(motion.frame(at: 1.4).chargeProgress)
        #expect(later > first)
        #expect(motion.frame(at: 1.5).layers.isEmpty)
        #expect(!motion.frame(at: 1.9).inFlight)
        motion.update(icon(.charging, percent: 27), now: 2, animated: true)
        #expect(!motion.frame(at: 2.3).inFlight)
    }

    @Test("Unplugging, pausing, changing layouts or enabling reduced motion cancels a sweep")
    func interrupt() {
        for next in [icon(.battery), icon(.pluggedIn), IconState(ring: nil, center: icon(.charging).ring, dots: nil)] {
            var motion = IconMotion()
            motion.update(icon(.battery), now: 0, animated: true)
            motion.update(icon(.charging), now: 1, animated: true)
            #expect(motion.frame(at: 1.4).chargeProgress != nil)
            motion.update(next, now: 1.4, animated: true)
            #expect(motion.frame(at: 1.4).chargeProgress == nil)
            #expect(!motion.frame(at: 1.7).inFlight)
            motion.update(icon(.charging), now: 1.75, animated: true)
            #expect((motion.frame(at: 2.1).chargeProgress != nil) == (next.ring != nil))
            motion.update(icon(.charging), now: 2.1, animated: false)
            #expect(!motion.frame(at: 2.1).inFlight)
        }
    }

    @Test("A paused adapter never pulses. The energy-saving path can stop a pulse with no icon change")
    func adapterAndPowerSaving() {
        var motion = IconMotion()
        motion.update(icon(.battery), now: 0, animated: true)
        motion.update(icon(.pluggedIn), now: 1, animated: true)
        #expect(!motion.frame(at: 1.25).inFlight)
        motion.update(icon(.charging), now: 2, animated: true)
        #expect(motion.frame(at: 2.4).chargeProgress != nil)
        motion.update(icon(.charging), now: 2.4, animated: true, allowChargePulse: false)
        #expect(!motion.frame(at: 2.4).inFlight)
        motion.update(icon(.charging), now: 2.5, animated: true)
        #expect(!motion.frame(at: 2.5).inFlight)
    }

    @Test("The two moving highlights remain on opposite sides of the bolt or top percentage")
    func leaveTopAndBottomClear() {
        let loop = DuoParts.circle(.zero, 10)
        for gap in [DuoSpec.topGapFraction, 0.18] {
            for step in 1..<30 {
                let marks = DuoParts.chargeSweep(loop: loop, lineWidth: 1.8, bottomGap: DuoSpec.bottomGapFraction,
                                                topGap: gap, progress: Double(step) / 30, tint: nil)
                guard case let .layer(alpha, children) = marks.first, children.count == 3,
                      case let .stroke(left, _) = children[1], case let .stroke(right, _) = children[2] else {
                    Issue.record("Missing paired sweep marks")
                    return
                }
                #expect(alpha > 0 && alpha <= 1)
                #expect(left.boundingRect.maxX < 0 && right.boundingRect.minX > 0)
                #expect(abs(left.boundingRect.midX + right.boundingRect.midX) < 0.01)
                #expect(abs(left.boundingRect.midY - right.boundingRect.midY) < 0.01)
            }
        }
    }
}
