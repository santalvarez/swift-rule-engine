//
//  JSONPathTests.swift
//
//
//  Created by Santiago Alvarez on 28/12/2023.
//

import XCTest
@testable import SwiftRuleEngine

final class JSONPathTests: XCTestCase {

    func testValidJSONPath() throws {
        XCTAssertNoThrow(try JSONPath("$"))
        XCTAssertNoThrow(try JSONPath("$.key"))
        XCTAssertNoThrow(try JSONPath("$.key.key"))
        XCTAssertNoThrow(try JSONPath("$.key[0]"))
        XCTAssertNoThrow(try JSONPath("$.key[0].key"))
        XCTAssertNoThrow(try JSONPath("$.key[0].key[1]"))
        XCTAssertNoThrow(try JSONPath("$.key[0].key[1].key"))
    }

    func testInvalidJSONPath() throws {
        XCTAssertThrowsError(try JSONPath(""))
        XCTAssertThrowsError(try JSONPath("$."))
        XCTAssertThrowsError(try JSONPath("$[0]"))
        XCTAssertThrowsError(try JSONPath("$[0].key"))
        XCTAssertThrowsError(try JSONPath("$.key[0"))
        XCTAssertThrowsError(try JSONPath("$.key[0]."))
        XCTAssertThrowsError(try JSONPath("$.key[0].key["))
        XCTAssertThrowsError(try JSONPath("$.key[0].key[1"))
        XCTAssertThrowsError(try JSONPath("$.key[0].key[1]."))
        XCTAssertThrowsError(try JSONPath("$key"))
        XCTAssertThrowsError(try JSONPath("$.key."))
        XCTAssertThrowsError(try JSONPath("$.key.."))
        XCTAssertThrowsError(try JSONPath("$.key.[0]"))
        XCTAssertThrowsError(try JSONPath("$.key.0]"))
        XCTAssertThrowsError(try JSONPath("$.key.a]"))
        XCTAssertThrowsError(try JSONPath("$key.key"))
        XCTAssertThrowsError(try JSONPath("$key[0]"))
        XCTAssertThrowsError(try JSONPath("asdf"))
        XCTAssertThrowsError(try JSONPath("asdf.asdf"))
        XCTAssertThrowsError(try JSONPath("$.key[a]"))
        XCTAssertThrowsError(try JSONPath("$.key[0].key[a]"))
        XCTAssertThrowsError(try JSONPath("$.key[0a]"))
        XCTAssertThrowsError(try JSONPath("$.key.*"))
        XCTAssertThrowsError(try JSONPath("$.key[-1]"))
        XCTAssertThrowsError(try JSONPath("prefix$.player"))
        XCTAssertThrowsError(try JSONPath("$.player\n"))
        XCTAssertThrowsError(try JSONPath("$.\u{10400}!"))
    }

    func testUnicodeKeys() throws {
        let path = try JSONPath("$.cafe\u{0301}.\u{10400}")

        XCTAssertEqual(path.components, [.key("café"), .key("\u{10400}")])
    }

    func testEquivalentIndexesAreEqualDictionaryKeys() throws {
        let path = try JSONPath("$.items[1]")
        let paddedIndex = try JSONPath("$.items[01]")
        let otherIndex = try JSONPath("$.items[2]")
        let values = [path: "item"]

        XCTAssertEqual(path, paddedIndex)
        XCTAssertEqual(path.hashValue, paddedIndex.hashValue)
        XCTAssertEqual(values[paddedIndex], "item")
        XCTAssertNil(values[otherIndex])
    }

    func testJSONPathPerformance() throws {
        let obj = [
            "player": [
                "id": "123",
                "name": "Martin",
                "goals": 205,
                "last_name": "Palermo",
                "country": [
                    "name": "Argentina",
                    "code": "AR",
                    "coordinates": [
                        "latitude": -34.603722,
                        "longitude": -58.381559
                    ]
                ],
                "team": "Boca Juniors"
            ] as [String: Any]
        ]

        let path = try JSONPath("$.player.country.coordinates.latitude")

        self.measure {
            for _ in 0..<1_000_000 {
                _ = try? path.getValue(for: obj)
            }
        }
    }
}
