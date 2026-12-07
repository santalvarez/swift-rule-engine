//
//  RuleEnginePerformanceTests.swift
//
//
//  Created by Santiago Alvarez on 19/12/2023.
//

import XCTest
@testable import SwiftRuleEngine

final class RuleEnginePerformanceTests: XCTestCase {
    private typealias MatchInput = [String: [String: [String: [String: Any]]]]

    func testMultiConditionRulePerformance() throws {
        let (engine, obj) = try makeMultiConditionFixture()

        XCTAssertEqual(engine.evaluate(obj)?.name, "rule")

        self.measure {
            for _ in 0..<140_000 {
                _ = engine.evaluate(obj)
            }
        }
    }

    func testMultiConditionRulePerformanceWithCustomResolver() throws {
        let (engine, obj) = try makeMultiConditionFixture()
        let resolver = PlayerPathResolver()

        XCTAssertEqual(engine.evaluate(obj, resolver: resolver)?.name, "rule")

        self.measure {
            for _ in 0..<140_000 {
                _ = engine.evaluate(obj, resolver: resolver)
            }
        }
    }

    private func makeMultiConditionFixture() throws -> (RuleEngine, MatchInput) {
        let rule = """
            {
                "name": "rule",
                "conditions": {
                    "all": [
                        {
                            "not": {
                                "all": [
                                    {
                                        "path": "$.match.home.player.id",
                                        "operator": "equal",
                                        "value": "124"
                                    },
                                    {
                                        "path": "$.match.home.player.name",
                                        "operator": "equal",
                                        "value": "Juan"
                                    }
                                ]
                            }
                        },
                        {
                            "path": "$.match.home.player.goals",
                            "operator": "greater_than",
                            "value": 200
                        },
                        {
                            "any": [
                                {
                                    "path": "$.match.home.player.country",
                                    "operator": "equal",
                                    "value": "Uruguay"
                                },
                                {
                                    "path": "$.match.home.player.country",
                                    "operator": "equal",
                                    "value": "Argentina"
                                }
                            ]
                        }
                    ]
                }
            }
        """

        let obj: MatchInput = [
            "match": [
                "home": [
                    "player": [
                        "id": "123",
                        "name": "Martin",
                        "goals": 205,
                        "last_name": "Palermo",
                        "country": "Argentina",
                        "team": "Boca Juniors"
                    ]
                ]
            ]
        ]

        return (try RuleEngine(rules: [rule]), obj)
    }

    private struct PlayerPathResolver: PathResolver {
        func resolve(_ path: JSONPath, in input: MatchInput) -> Any? {
            let components = path.components
            guard components.count == 4,
                  components[0] == .key("match"),
                  components[1] == .key("home"),
                  components[2] == .key("player"),
                  case let .key(field) = components[3] else {
                return nil
            }
            return input["match"]?["home"]?["player"]?[field]
        }
    }

}
