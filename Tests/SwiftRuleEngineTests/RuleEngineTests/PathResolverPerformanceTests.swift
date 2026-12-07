import Dispatch
import Foundation
import SwiftRuleEngine
import XCTest

final class PathResolverPerformanceTests: XCTestCase {
    func testDefaultAndCustomResolverPerformance() throws {
        let conditions: [[String: Any]] = [
            ["path": "$.process.executable.path", "operator": "starts_with", "value": "/usr/"],
            ["path": "$.process.executable.signature.team_id", "operator": "equal", "value": "TEAM"],
            ["path": "$.process.executable.signature.signing_id", "operator": "equal", "value": "tool"],
            ["path": "$.process.arguments[0]", "operator": "equal", "value": "--check"],
            ["path": "$.network.remote.address", "operator": "equal", "value": "192.0.2.1"],
            ["path": "$.network.remote.port", "operator": "equal", "value": 443]
        ]
        let rule: [String: Any] = ["name": "benchmark", "conditions": ["all": conditions]]
        let engine = try RuleEngine(rules: [rule], strategy: .strict)
        let resolver = try BenchmarkEventResolver()
        let evaluateDefault: (BenchmarkEvent) -> Rule? = engine.evaluate
        let evaluateCustom: (BenchmarkEvent) -> Rule? = { engine.evaluate($0, resolver: resolver) }

        let process = BenchmarkProcess(executable: BenchmarkExecutable(
            path: "/usr/bin/tool", signature: BenchmarkSignature(teamID: "TEAM", signingID: "tool")),
            arguments: ["--check"])
        let events = [443, 80].map { port in
            BenchmarkEvent(process: process,
                           network: BenchmarkNetwork(remote: BenchmarkEndpoint(address: "192.0.2.1", port: port)))
        }
        XCTAssertEqual(events.map { evaluateDefault($0)?.name }, ["benchmark", nil])
        XCTAssertEqual(events.map { evaluateCustom($0)?.name }, ["benchmark", nil])

        let iterations = 100_000
        let samples = 5
        func time(_ count: Int, evaluate: (BenchmarkEvent) -> Rule?) -> Double {
            let start = DispatchTime.now().uptimeNanoseconds
            var matches = 0
            for index in 0..<count {
                if evaluate(events[index % events.count]) != nil {
                    matches += 1
                }
            }
            let elapsed = DispatchTime.now().uptimeNanoseconds - start
            XCTAssertEqual(matches, count / 2)
            return Double(elapsed) / Double(count)
        }

        _ = time(10_000, evaluate: evaluateDefault)
        _ = time(10_000, evaluate: evaluateCustom)

        var defaultTimes: [Double] = []
        var customTimes: [Double] = []
        for sample in 0..<samples {
            if sample.isMultiple(of: 2) {
                defaultTimes.append(time(iterations, evaluate: evaluateDefault))
                customTimes.append(time(iterations, evaluate: evaluateCustom))
            } else {
                customTimes.append(time(iterations, evaluate: evaluateCustom))
                defaultTimes.append(time(iterations, evaluate: evaluateDefault))
            }
        }
        let defaultMedian = defaultTimes.sorted()[samples / 2]
        let customMedian = customTimes.sorted()[samples / 2]
        print(String(format: "Path resolver benchmark: default %.1f ns/event, custom %.1f ns/event, %.2fx speedup",
                     defaultMedian, customMedian, defaultMedian / customMedian))
    }
}

@StringSubscriptable
private struct BenchmarkEvent {
    let process: BenchmarkProcess
    let network: BenchmarkNetwork
}

@StringSubscriptable
private struct BenchmarkProcess {
    let executable: BenchmarkExecutable
    let arguments: [String]
}

@StringSubscriptable
private struct BenchmarkExecutable {
    let path: String
    let signature: BenchmarkSignature
}

@StringSubscriptable
private struct BenchmarkSignature {
    let teamID: String
    let signingID: String
}

@StringSubscriptable
private struct BenchmarkNetwork {
    let remote: BenchmarkEndpoint
}

@StringSubscriptable
private struct BenchmarkEndpoint {
    let address: String
    let port: Int
}

private struct BenchmarkEventResolver: PathResolver {
    private let accessors: [JSONPath: (BenchmarkEvent) -> Any?]

    init() throws {
        accessors = try [
            JSONPath("$.process.executable.path"): { $0.process.executable.path },
            JSONPath("$.process.executable.signature.team_id"): { $0.process.executable.signature.teamID },
            JSONPath("$.process.executable.signature.signing_id"): { $0.process.executable.signature.signingID },
            JSONPath("$.process.arguments[0]"): { $0.process.arguments.first },
            JSONPath("$.network.remote.address"): { $0.network.remote.address },
            JSONPath("$.network.remote.port"): { $0.network.remote.port }
        ]
    }

    func resolve(_ path: JSONPath, in event: BenchmarkEvent) -> Any? {
        accessors[path]?(event)
    }
}
