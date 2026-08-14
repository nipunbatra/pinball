import CoreHaptics
import UIKit

/// Thin wrapper over the feedback generators, with a CoreHaptics transient for
/// the heavier events. Falls back silently on devices without the engine, and
/// keeps generators warm so a flipper tap isn't late.
@MainActor
final class Haptics {
    enum Strength { case light, medium, heavy }

    var enabled = true

    private let light = UIImpactFeedbackGenerator(style: .light)
    private let medium = UIImpactFeedbackGenerator(style: .medium)
    private let heavy = UIImpactFeedbackGenerator(style: .heavy)
    private let notify = UINotificationFeedbackGenerator()
    private var engine: CHHapticEngine?
    private var lastFire: TimeInterval = 0

    init() {
        light.prepare(); medium.prepare(); heavy.prepare(); notify.prepare()
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return }
        engine = try? CHHapticEngine()
        engine?.isAutoShutdownEnabled = true
        engine?.resetHandler = { [weak self] in try? self?.engine?.start() }
        try? engine?.start()
    }

    /// Rate-limits so a ball rattling in a slingshot doesn't machine-gun the
    /// taptic engine (which the system would start dropping anyway).
    private func allow(_ minInterval: TimeInterval) -> Bool {
        guard enabled else { return false }
        let now = CACurrentMediaTime()
        guard now - lastFire > minInterval else { return false }
        lastFire = now
        return true
    }

    func tap(_ s: Strength) {
        guard allow(0.03) else { return }
        switch s {
        case .light:  light.impactOccurred(intensity: 0.55); light.prepare()
        case .medium: medium.impactOccurred(intensity: 0.8); medium.prepare()
        case .heavy:  heavy.impactOccurred(); heavy.prepare()
        }
    }

    func thud() {
        guard allow(0.05) else { return }
        heavy.impactOccurred(intensity: 1.0)
        heavy.prepare()
    }

    func success() {
        guard allow(0.05) else { return }
        notify.notificationOccurred(.success)
        notify.prepare()
    }
}
