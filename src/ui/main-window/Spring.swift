import CoreGraphics
import Foundation

/// A damped spring, solved exactly for any time step, so its motion is the same at any frame rate.
///
/// `response` is the period of the undamped oscillation, and `dampingRatio` (between 0 and 1) how fast the
/// oscillation dies out. Setting `target` keeps the position and velocity, so a spring retargeted mid-flight bends
/// toward the new target instead of jumping or starting over.
struct Spring {
    /// `isSettled` holds once the spring can't stray further than this from its target
    static let tolerance = CGFloat(0.5)
    var position: CGFloat
    var velocity = CGFloat(0)
    var target: CGFloat
    /// ζω0: the rate at which the oscillation's envelope shrinks
    private let decay: CGFloat
    /// ω0², the spring's stiffness per unit mass
    private let stiffness: CGFloat
    /// ωd: the angular frequency of the damped oscillation
    private let frequency: CGFloat

    init(response: CGFloat, dampingRatio: CGFloat, position: CGFloat = 0) {
        precondition(response > 0 && dampingRatio > 0 && dampingRatio < 1)
        let natural = 2 * .pi / response
        decay = dampingRatio * natural
        stiffness = natural * natural
        frequency = natural * (1 - dampingRatio * dampingRatio).squareRoot()
        self.position = position
        target = position
    }

    /// the displacement is e^(-ζω0·t) · (x0·cos(ωd·t) + (v0 + ζω0·x0) / ωd · sin(ωd·t)), so it never exceeds the
    /// hypotenuse of those two coefficients
    var isSettled: Bool {
        let displacement = position - target
        return hypot(displacement, (velocity + decay * displacement) / frequency) < Self.tolerance
    }

    mutating func advance(_ duration: CFTimeInterval) {
        guard duration > 0 else { return }
        let displacement = position - target
        let envelope = exp(-decay * duration)
        let cosine = cos(frequency * duration)
        let sine = sin(frequency * duration)
        position = target + envelope * (displacement * cosine + (velocity + decay * displacement) / frequency * sine)
        velocity = envelope * (velocity * cosine - (decay * velocity + stiffness * displacement) / frequency * sine)
    }

    mutating func snap(to value: CGFloat) {
        position = value
        target = value
        velocity = 0
    }
}
