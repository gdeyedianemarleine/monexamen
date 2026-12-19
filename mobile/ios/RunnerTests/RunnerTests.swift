import Foundation
import XCTest

final class RunnerTests: XCTestCase {
  func testBundledCurriculum() throws {
    let app = Bundle.main
    XCTAssertEqual(app.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String,
                   "MISSION BEPC & BAC")
    let lessons = try XCTUnwrap(app.privateFrameworksURL)
      .appendingPathComponent("App.framework/flutter_assets/assets/lessons.json")
    let data = try Data(contentsOf: lessons)
    let docs = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [[String: Any]])
    XCTAssertFalse(docs.isEmpty)
    XCTAssertEqual(Set(docs.compactMap { $0["subject"] as? String }).count, 13)
    for doc in docs {
      XCTAssertEqual(doc["schema"] as? Int, 1)
      XCTAssertFalse(try XCTUnwrap(doc["blocks"] as? [[String: Any]]).isEmpty)
    }
  }
}
