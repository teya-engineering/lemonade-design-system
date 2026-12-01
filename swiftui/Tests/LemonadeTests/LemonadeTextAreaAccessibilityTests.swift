#if canImport(UIKit)
import UIKit
import XCTest
@testable import Lemonade

@MainActor
final class LemonadeTextAreaAccessibilityTests: XCTestCase {
    private var window: UIWindow!

    override func setUp() {
        super.setUp()
        window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        window.makeKeyAndVisible()
    }

    override func tearDown() {
        window.isHidden = true
        window = nil
        super.tearDown()
    }

    func testActivatingAnEditableTextViewStartsEditing() {
        let textView = makeTextView()

        XCTAssertTrue(textView.accessibilityActivate())
        XCTAssertTrue(textView.isFirstResponder)
    }

    func testActivatingADisabledTextViewDoesNotStartEditing() {
        let textView = makeTextView()
        textView.isEditable = false

        _ = textView.accessibilityActivate()
        XCTAssertFalse(textView.isFirstResponder)
    }

    private func makeTextView() -> LemonadeActivatableTextView {
        let textView = LemonadeActivatableTextView(frame: CGRect(x: 0, y: 0, width: 320, height: 180))
        window.addSubview(textView)
        return textView
    }
}
#endif
