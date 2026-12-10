import XCTest
@testable import Lemonade

final class LemonadeNoticeTests: XCTestCase {
    private let voices: [NoticeVoice] = [.info, .positive, .warning, .critical, .neutral]

    func testWithoutACustomIconEachVoiceShowsItsOwn() {
        XCTAssertEqual(
            voices.map { $0.resolvedIcon(showIcon: true, icon: nil) },
            [.circleInfo, .circleCheck, .triangleAlert, .triangleAlert, .heart]
        )
    }

    func testACustomIconReplacesTheVoiceIcon() {
        for voice in voices {
            XCTAssertEqual(voice.resolvedIcon(showIcon: true, icon: .snowflake), .snowflake)
        }
    }

    func testHidingTheIconWinsOverACustomIcon() {
        XCTAssertNil(NoticeVoice.neutral.resolvedIcon(showIcon: false, icon: .snowflake))
        XCTAssertNil(NoticeVoice.neutral.resolvedIcon(showIcon: false, icon: nil))
    }
}
