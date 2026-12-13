import XCTest
@testable import CaptiveCore

final class OnboardingNameTests: XCTestCase {

    private func greeting(_ typed: String) -> String {
        OnboardingName.line(typed, named: { "Hi, \($0)." }, unnamed: "Hi, friend.")
    }

    func testNoNameIsNil() {
        for typed in ["", " ", "   ", "\n", " \t\n ", "\u{00A0}"] {
            XCTAssertNil(OnboardingName.given(typed), "\(typed.debugDescription) should count as no name")
        }
    }

    func testNameIsTrimmed() {
        XCTAssertEqual(OnboardingName.given("Ana"), "Ana")
        XCTAssertEqual(OnboardingName.given("  Ana \n"), "Ana")
        XCTAssertEqual(OnboardingName.given(" María José "), "María José")
    }

    func testLineWithoutANameUsesTheFallback() {
        XCTAssertEqual(greeting(""), "Hi, friend.")
        XCTAssertEqual(greeting("   "), "Hi, friend.")
    }

    func testLineWithANameUsesIt() {
        XCTAssertEqual(greeting("Ana"), "Hi, Ana.")
        XCTAssertEqual(greeting(" Ana "), "Hi, Ana.")
    }
}
