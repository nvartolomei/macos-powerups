import XCTest

final class SpringTests: XCTestCase {
    private func makeSpring() -> Spring {
        var spring = Spring(response: 0.18, dampingRatio: 0.8, position: 56)
        spring.target = 506
        return spring
    }

    /// 120Hz, 60Hz and 30Hz frames all land where one 0.3s step does
    func testSameMotionAtAnyFrameRate() throws {
        var reference = makeSpring()
        reference.advance(0.3)
        for frame in [1.0 / 120, 1.0 / 60, 1.0 / 30] {
            var spring = makeSpring()
            for _ in 0..<Int((0.3 / frame).rounded()) { spring.advance(frame) }
            XCTAssertEqual(spring.position, reference.position, accuracy: 1e-6, "\(frame)s frames")
            XCTAssertEqual(spring.velocity, reference.velocity, accuracy: 1e-6, "\(frame)s frames")
        }
    }

    /// the panel snaps to the target once the spring is settled, so from then on it must stay within the tolerance
    func testSettlesOnTarget() throws {
        var spring = makeSpring()
        var elapsed = CFTimeInterval(0)
        while !spring.isSettled && elapsed < 1 {
            spring.advance(0.008)
            elapsed += 0.008
        }
        XCTAssertLessThan(elapsed, 0.4)
        for _ in 0..<1000 {
            spring.advance(0.001)
            XCTAssertEqual(spring.position, 506, accuracy: Spring.tolerance)
        }
    }
}
