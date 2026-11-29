import XCTest

/// End-to-end checks of the camera screen in the simulator.
/// The app is launched with -uiTesting, which skips camera capture (the simulator has no camera).
final class CameraScreenUITests: XCTestCase {
    private let sliderIDs = ["slider.smoothing", "slider.whitening", "slider.lut", "slider.faceSlim", "slider.eyeEnlarge"]

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testEffectSlidersAreShownAndAdjustable() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting"]
        app.launch()

        for id in sliderIDs {
            XCTAssertTrue(app.sliders[id].waitForExistence(timeout: 10), "\(id) is missing")
        }
        attachScreenshot(of: app, named: "camera-screen-default")

        let smoothing = app.sliders["slider.smoothing"]
        let before = smoothing.value as? String
        smoothing.adjust(toNormalizedSliderPosition: 0.9)
        XCTAssertNotEqual(smoothing.value as? String, before, "smoothing slider did not move")
        attachScreenshot(of: app, named: "camera-screen-smoothing-high")
    }

    @MainActor
    private func attachScreenshot(of app: XCUIApplication, named name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
