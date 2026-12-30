//
//  PhotoBrowserViewControllerTests.swift
//  CustomImageBoardViewer
//

import XCTest
@testable import CustomImageBoardViewer

final class PhotoBrowserViewControllerTests: XCTestCase {
    private final class TestPopGestureDelegate: NSObject, UIGestureRecognizerDelegate {}

    private func makeBrowserInNavigationController() -> (UINavigationController, PhotoBrowserViewController) {
        let root = UIViewController()
        let navigationController = UINavigationController(rootViewController: root)
        let browser = PhotoBrowserViewController(sources: [UIImage()], startIndex: 0)
        navigationController.pushViewController(browser, animated: false)
        browser.loadViewIfNeeded()
        return (navigationController, browser)
    }

    private func popGestureShouldBegin(_ navigationController: UINavigationController) -> Bool {
        guard let gestureRecognizer = navigationController.interactivePopGestureRecognizer,
              let delegate = gestureRecognizer.delegate else { return false }
        return delegate.gestureRecognizerShouldBegin?(gestureRecognizer) ?? false
    }

    func testInstallsPopGestureDelegateWhileVisible() throws {
        let (navigationController, browser) = makeBrowserInNavigationController()
        let originalDelegate = TestPopGestureDelegate()
        let gestureRecognizer = try XCTUnwrap(navigationController.interactivePopGestureRecognizer)
        gestureRecognizer.delegate = originalDelegate

        browser.viewWillAppear(false)

        XCTAssertNotNil(gestureRecognizer.delegate)
        XCTAssertFalse(gestureRecognizer.delegate === originalDelegate)
        XCTAssertTrue(popGestureShouldBegin(navigationController))
    }

    func testDisallowsPopWhenBrowserIsRootOfNavigationStack() throws {
        let browser = PhotoBrowserViewController(sources: [UIImage()], startIndex: 0)
        let navigationController = UINavigationController(rootViewController: browser)
        browser.loadViewIfNeeded()
        let gestureRecognizer = try XCTUnwrap(navigationController.interactivePopGestureRecognizer)

        browser.viewWillAppear(false)

        XCTAssertNotNil(gestureRecognizer.delegate)
        XCTAssertFalse(popGestureShouldBegin(navigationController),
                       "a modal navigation root has nothing to pop back to")
    }

    func testDisallowsPopWhenBrowserIsNotTopViewController() {
        let (navigationController, browser) = makeBrowserInNavigationController()
        browser.viewWillAppear(false)
        navigationController.pushViewController(UIViewController(), animated: false)

        XCTAssertFalse(popGestureShouldBegin(navigationController))
    }

    func testRestoresOriginalDelegateOnDisappear() throws {
        let (navigationController, browser) = makeBrowserInNavigationController()
        let originalDelegate = TestPopGestureDelegate()
        let gestureRecognizer = try XCTUnwrap(navigationController.interactivePopGestureRecognizer)
        gestureRecognizer.delegate = originalDelegate

        browser.viewWillAppear(false)
        XCTAssertFalse(gestureRecognizer.delegate === originalDelegate)

        browser.viewWillDisappear(false)
        XCTAssertTrue(gestureRecognizer.delegate === originalDelegate)
    }

    func testDoesNotOverwriteAnotherScreensDelegateOnDisappear() throws {
        let (navigationController, browser) = makeBrowserInNavigationController()
        browser.viewWillAppear(false)
        let otherScreenDelegate = TestPopGestureDelegate()
        let gestureRecognizer = try XCTUnwrap(navigationController.interactivePopGestureRecognizer)
        gestureRecognizer.delegate = otherScreenDelegate

        browser.viewWillDisappear(false)

        XCTAssertTrue(gestureRecognizer.delegate === otherScreenDelegate)
    }

    func testReinstallsDelegateAfterCancelledPopOrReturnFromAnotherScreen() throws {
        let (navigationController, browser) = makeBrowserInNavigationController()
        let originalDelegate = TestPopGestureDelegate()
        let gestureRecognizer = try XCTUnwrap(navigationController.interactivePopGestureRecognizer)
        gestureRecognizer.delegate = originalDelegate

        browser.viewWillAppear(false)
        XCTAssertFalse(gestureRecognizer.delegate === originalDelegate)

        // A cancelled interactive pop calls viewWillDisappear and then viewWillAppear.
        browser.viewWillDisappear(false)
        XCTAssertTrue(gestureRecognizer.delegate === originalDelegate)
        browser.viewWillAppear(false)
        XCTAssertFalse(gestureRecognizer.delegate === originalDelegate)
        XCTAssertTrue(popGestureShouldBegin(navigationController))

        // Repeated appearance callbacks while already installed must not lose
        // track of the original delegate.
        browser.viewWillAppear(false)
        browser.viewWillDisappear(false)
        XCTAssertTrue(gestureRecognizer.delegate === originalDelegate)
    }
}
