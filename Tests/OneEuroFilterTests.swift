import XCTest
@testable import BeautyCamMVP

final class OneEuroFilterTests: XCTestCase {
    func testFirstValuePassesThrough() {
        var f = OneEuroFilter()
        XCTAssertEqual(f.filter(5, t: 0), 5)
    }

    func testReducesJitterAtRest() {
        var f = OneEuroFilter(minCutoff: 1, beta: 0)
        var outputs: [Double] = []
        for i in 0..<60 {
            let noisy = 100 + (i.isMultiple(of: 2) ? 1.0 : -1.0)
            outputs.append(f.filter(noisy, t: Double(i) / 30))
        }
        let tail = outputs.suffix(30)
        let spread = tail.max()! - tail.min()!
        XCTAssertLessThan(spread, 2.0)
    }

    func testThermalMapping() {
        XCTAssertEqual(ThermalGovernor.tier(for: ProcessInfo.ThermalState.nominal), .full)
        XCTAssertEqual(ThermalGovernor.tier(for: ProcessInfo.ThermalState.critical), .survival)
    }
}
