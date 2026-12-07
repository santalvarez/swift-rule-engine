import Foundation
import SwiftRuleEngine
import XCTest

final class PathResolverTests: XCTestCase {
    func testResolverSharesCacheAcrossRulesAndFallsBackForOtherPaths() throws {
        let rules = [
            """
            {"name":"first","conditions":{"all":[
                {"path":"$.alias","operator":"equal","value":"other"}
            ]}}
            """,
            """
            {"name":"second","conditions":{"all":[
                {"any":[
                    {"path":"$.alias","operator":"equal","value":"one"},
                    {"path":"$.alias","operator":"equal","value":"two"}
                ]},
                {"path":"$.name","operator":"equal","value":"display"},
                {"path":"$.name_override","operator":"equal","value":null}
            ]}}
            """
        ]
        let resolver = try RecordResolver()
        let engine = try RuleEngine(rules: rules, strategy: .strict)

        XCTAssertEqual(engine.evaluate(Record(id: "one"), resolver: resolver)?.name, "second")
        XCTAssertEqual(resolver.aliasReads, 1)
        XCTAssertEqual(engine.evaluate(Record(id: "two"), resolver: resolver)?.name, "second")
        XCTAssertEqual(resolver.aliasReads, 2)
        XCTAssertNil(engine.evaluate(Record(id: "three"), resolver: resolver))
        XCTAssertEqual(resolver.aliasReads, 3)
    }

    func testResolverErrorsSkipRuleAndRootConditionsUseInput() throws {
        let rules = [
            """
            {"name":"first","conditions":{"not":
                {"path":"$.error","operator":"equal","value":"anything"}
            }}
            """,
            """
            {"name":"root","conditions":{"all":[
                {"path":"$","operator":"equal","value":"input"},
                {"operator":"equal","value":"input"}
            ]}}
            """
        ]
        let engine = try RuleEngine(rules: rules, strategy: .strict)
        let resolver = ThrowingResolver()

        XCTAssertEqual(engine.evaluate("input", resolver: resolver)?.name, "root")
        XCTAssertNil(engine.evaluate("other", resolver: resolver))
    }

    func testSameEngineCanUseDifferentResolverInputTypes() throws {
        let rule = """
            {"name":"match","conditions":{"all":[{"path":"$.name","operator":"equal","value":"one"}]}}
            """
        let engine = try RuleEngine(rules: [rule], strategy: .strict)
        let recordResolver = NameResolver<Record>(name: \.id)
        let textResolver = NameResolver<String>(name: { $0 })

        XCTAssertEqual(engine.evaluate(Record(id: "one"), resolver: recordResolver)?.name, "match")
        XCTAssertEqual(engine.evaluate("one", resolver: textResolver)?.name, "match")
        XCTAssertNil(engine.evaluate(Record(id: "one")))
    }

    private struct Record: StringSubscriptable {
        let id: String

        subscript(key: String) -> String? {
            switch key {
            case "name", "name_override": return "display"
            default: return nil
            }
        }
    }

    private final class RecordResolver: PathResolver {
        private let aliasPath: JSONPath
        private let overridePath: JSONPath
        private(set) var aliasReads = 0

        init() throws {
            aliasPath = try JSONPath("$.alias")
            overridePath = try JSONPath("$.name_override")
        }

        func resolve(_ path: JSONPath, in record: Record) -> Any? {
            switch path {
            case aliasPath:
                aliasReads += 1
                return record.id
            case overridePath:
                return NSNull()
            default:
                return nil
            }
        }
    }

    private struct ThrowingResolver: PathResolver {
        private enum ResolutionError: Error {
            case unavailable
        }

        func resolve(_ path: JSONPath, in input: String) throws -> Any? {
            XCTAssertEqual(path.components, [.key("error")])
            throw ResolutionError.unavailable
        }
    }

    private struct NameResolver<Input>: PathResolver {
        let name: (Input) -> String

        func resolve(_ path: JSONPath, in input: Input) -> Any? {
            guard path.components == [.key("name")] else { return nil }
            return name(input)
        }
    }
}
