import AppKit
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

    @Test func plugInProgressContinuesAcrossChargingAndPercentRefresh() {
        var m = IconMotion()
        m.update(icon(.battery), now: 0, animated: true)
        m.update(icon(.pluggedIn), now: 1, animated: true)
        #expect(m.frame(at: 1.25).plugIn?.elapsed == 0.25)

        m.update(icon(.charging, percent: 26), now: 1.4, animated: true)
        #expect(m.frame(at: 1.5).plugIn?.elapsed == 0.5)

        m.update(icon(.charging, percent: 27), now: 1.6, animated: true)
        #expect(m.frame(at: 1.75).plugIn?.elapsed == 0.75)
        #expect(m.frame(at: 1.75).inFlight)

        #expect(m.frame(at: 2.66).plugIn == nil)
        #expect(!m.frame(at: 2.66).inFlight)
    }

    @Test("Late charging confirmation changes the small glyph without restarting the handoff")
    func lateConfirmation() throws {
        var motion = IconMotion()
        motion.update(icon(.battery), now: 0, animated: true)
        motion.update(icon(.pluggedIn), now: 1, animated: true)
        #expect(motion.frame(at: 2.1).plugIn?.dock == 1)
        #expect(!motion.frame(at: 2.7).inFlight)
        motion.update(icon(.charging), now: 3, animated: true)
        let halfway = motion.frame(at: 3.11)
        #expect(halfway.plugIn == nil)
        let ring = try #require(halfway.layers[.ring])
        #expect(ring.map { $0.state.ring?.power } == [.pluggedIn, .charging])
        #expect(halfway.layers.count == 1)
        #expect(!motion.frame(at: 3.23).inFlight)
    }

    @Test func alreadyPluggedInAndResumedChargingDoNotTrigger() {
        var m = IconMotion()
        m.update(icon(.pluggedIn), now: 0, animated: true)
        #expect(m.frame(at: 0).plugIn == nil)

        m.update(icon(.charging), now: 1, animated: true)
        #expect(m.frame(at: 1).plugIn == nil)

        m.update(icon(.pluggedIn), now: 2, animated: true)
        #expect(m.frame(at: 2).plugIn == nil)

        m.update(icon(.charging), now: 3, animated: true)
        #expect(m.frame(at: 3).plugIn == nil)
        #expect(!m.frame(at: 3.5).inFlight)
    }

    @Test func replugRetriggersAndDisablingCancels() {
        var m = IconMotion()
        m.update(icon(.battery), now: 0, animated: false)
        m.update(icon(.pluggedIn), now: 1, animated: true)
        #expect(m.frame(at: 1.25).plugIn?.elapsed == 0.25)

        m.update(icon(.battery), now: 2, animated: true)
        #expect(m.frame(at: 2).plugIn == nil)

        m.update(icon(.pluggedIn), now: 3, animated: true)
        #expect(m.frame(at: 3.25).plugIn?.elapsed == 0.25)

        m.update(icon(.pluggedIn, percent: 26), now: 3.3, animated: true, allowPlugIn: false)
        #expect(m.frame(at: 3.3).plugIn == nil)
    }

    @Test("Direct connection runs once, even across readings, with a finite redraw budget")
    func directConnection() {
        var motion = IconMotion()
        motion.update(icon(.battery), now: 0, animated: true)
        motion.update(icon(.charging), now: 1, animated: true)
        for step in 0..<99 {
            let frame = motion.frame(at: 1 + Double(step) / 60)
            #expect(frame.plugIn != nil && frame.inFlight)
        }
        motion.update(icon(.charging, percent: 26), now: 2.5, animated: true)
        #expect(motion.frame(at: 2.5).plugIn?.elapsed == 1.5)
        #expect(!motion.frame(at: 2.66).inFlight)
        motion.update(icon(.charging, percent: 27), now: 3, animated: true)
        #expect(!motion.frame(at: 3).inFlight)
        #expect(!motion.frame(at: 50).inFlight)
    }

    @Test("Startup, non-battery rings, reduced motion and disabled animation stay quiet")
    func suppress() {
        var m = IconMotion()
        let ac = icon(.charging)
        let cpu = IconState(ring: IconPart(kind: .cpu, reading: .cpu(0.5)), center: nil, dots: nil)
        m.update(ac, now: 0, animated: true)
        #expect(!m.frame(at: 0.25).inFlight)
        m.update(icon(.battery), now: 1, animated: true)
        m.update(ac, now: 2, animated: true, allowPlugIn: false)
        m.update(ac, now: 2.1, animated: true)
        #expect(m.frame(at: 2.4).plugIn == nil)
        m.update(icon(.battery), now: 3, animated: true)
        m.update(ac, now: 4, animated: false)
        #expect(!m.frame(at: 4.2).inFlight)
        m.update(icon(.battery), now: 5, animated: true)
        m.update(ac, now: 6, animated: true)
        m.update(cpu, now: 6.2, animated: true)
        #expect(m.frame(at: 6.2).plugIn == nil)
        m.update(ac, now: 7, animated: true)
        #expect(m.frame(at: 7.2).plugIn == nil)
    }

    @Test("Preview is transient and preserves the actual battery reading")
    func preview() {
        for power in [PowerState.battery, .charging, .pluggedIn] {
            var m = IconMotion()
            let state = icon(power)
            m.update(state, now: 1, animated: false)
            m.previewPlugIn(now: 2, tint: .green)
            m.update(state, now: 2.5, animated: true)
            #expect(m.frame(at: 2.5).plugIn?.elapsed == 0.5)
            if power == .battery {
                #expect(m.frame(at: 2.5).layers[.ring]?.first?.state.ring?.power == .charging)
                #expect(m.frame(at: 2.5).layers[.ring]?.first?.state.ring?.tint == .green)
            }
            #expect(!m.frame(at: 3.7).inFlight)
            #expect(m.target == state)
        }
    }

    @Test("The power glyph takes the center, then docks without jumping into an embedded percentage")
    func handoff() {
        let first = PlugInTransition(elapsed: 0)
        #expect(first.centerOpacity == 1 && first.opening == 0)
        #expect(first.symbolOpacity(embedded: 0) == 0)
        let hold = PlugInTransition(elapsed: 0.4)
        #expect(hold.centerOpacity == 0 && hold.dock == 0)
        #expect(hold.symbolHeight > 2 * DuoSpec.powerSymbolHeight)
        #expect(hold.symbolOpacity(embedded: 1) == 1)
        let docked = PlugInTransition(elapsed: 1.2)
        #expect(docked.opening == 1 && docked.dock == 1 && docked.centerOpacity == 1)
        #expect(abs(docked.symbolHeight - DuoSpec.powerSymbolHeight) < 0.001)
        #expect(docked.symbolOpacity(embedded: 1) == 0)
        #expect(docked.symbolOpacity(embedded: 0) == 1)
        for step in 0...99 {
            let t = PlugInTransition(elapsed: Double(step) / 60)
            #expect(t.dock * -DuoSpec.powerSymbolOffset + t.symbolHeight / 2 <= 1.211)
            #expect(t.symbolOffset(embedded: 1) == 0)
            #expect(t.symbolHeight * 0.82 / 2 < -DuoSpec.percentCenterY - DuoSpec.percentHeight / 2)
        }
    }

    @Test("The two highlights start after docking and stay clear of the top and bottom openings")
    func highlights() {
        let loop = DuoParts.circle(.zero, 10)
        for gap in [DuoSpec.topGapFraction, 0.18] {
            for step in 0...100 {
                let time = Double(step) / 60
                let marks = PlugInTransition(elapsed: time).highlights(
                    loop: loop, lineWidth: 1.8, bottomGap: DuoSpec.bottomGapFraction, topGap: gap, tint: .green)
                if time <= 0.83 || time >= PlugInTransition.duration {
                    #expect(marks.isEmpty)
                    continue
                }
                guard case let .layer(alpha, children) = marks.first, children.count == 3,
                      case let .stroke(left, _) = children[1], case let .stroke(right, _) = children[2] else {
                    Issue.record("Missing mirrored highlights")
                    return
                }
                #expect(alpha > 0 && alpha <= 1)
                #expect(left.boundingRect.maxX < 0 && right.boundingRect.minX > 0)
                #expect(abs(left.boundingRect.midX + right.boundingRect.midX) < 0.01)
                #expect(abs(left.boundingRect.midY - right.boundingRect.midY) < 0.01)
            }
        }
    }

    @Test("Plug-in animation is on by default and persists independently of the charge color")
    @MainActor func preference() throws {
        let suite = "DuoBarTests.Charging.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let model = AppModel(defaults: defaults)
        #expect(model.menuPlugInAnimation)
        model.chargingGreen = false
        #expect(model.menuPlugInAnimation)
        var updates = 0
        model.onIconChange = { updates += 1 }
        model.menuPlugInAnimation = false
        #expect(updates == 1)
        #expect(!AppModel(defaults: defaults).menuPlugInAnimation)
        model.menuPlugInAnimation = true
        #expect(AppModel(defaults: defaults).menuPlugInAnimation)
    }
}
