//
//  JSONPath.swift
//  SwiftRuleEngine
//
//  Created by Santiago Alvarez on 20/02/2023.
//

import Foundation

enum JSONPathError: Error {
    case valueNotFound
    case invalidPath
    case expectingDictionary
}

private let pathRegex = try! NSRegularExpression(pattern: #"\A\$\.\w+(?:\[\d+\])?(?:\.\w+(?:\[\d+\])?)*\z"#)

public struct JSONPath: Hashable {
    public enum Component: Hashable {
        case key(String)
        case index(Int)
    }

    /// The keys and array indices in traversal order. Empty for the root path `$`.
    public let components: [Component]
    private let fingerprint: Int

    public init(_ path: String) throws {
        guard path != "$" else {
            self.components = []
            self.fingerprint = components.hashValue
            return
        }

        let range = NSRange(path.startIndex..<path.endIndex, in: path)
        guard pathRegex.firstMatch(in: path, range: range) != nil else {
            throw JSONPathError.invalidPath
        }

        var components = [Component]()
        for component in path.split(separator: ".") {
            guard component != "$" else {
                continue
            }
            if component.hasSuffix("]") {
                let key = component.split(separator: "[")[0]
                guard let index = Int(component.split(separator: "[")[1].split(separator: "]")[0]) else {
                    throw JSONPathError.invalidPath
                }
                components.append(.key(String(key)))
                components.append(.index(index))
            } else {
                components.append(.key(String(component)))
            }
        }
        self.components = components
        self.fingerprint = components.hashValue
    }

    public static func == (lhs: JSONPath, rhs: JSONPath) -> Bool {
        lhs.fingerprint == rhs.fingerprint && lhs.components == rhs.components
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(fingerprint)
    }

    @inline(__always)
    private func accessObj(_ key: String, _ obj: any StringSubscriptable) throws -> Any {
        return obj[key] ?? NSNull()
    }

    @inline(__always)
    private func accessArray(_ index: Int, _ array: [Any]) throws -> Any {
        if index < array.count {
            return array[index]
        } else {
            throw JSONPathError.valueNotFound
        }
    }

    func getValue(for obj: Any) throws -> Any {
        var currentObj: Any = obj

        for p in components {
            switch p {
            case .key(let key):
                guard let subscriptableObj = currentObj as? any StringSubscriptable else {
                    throw JSONPathError.expectingDictionary
                }
                currentObj = try self.accessObj(key, subscriptableObj)
            case .index(let index):
                guard let array = currentObj as? [Any] else {
                    throw JSONPathError.expectingDictionary
                }
                currentObj = try self.accessArray(index, array)
            }
        }
        return currentObj
    }
}

public struct JSONPathCache {
    private var values: [JSONPath: Any] = [:]
    private let resolve: ((JSONPath) throws -> Any?)?

    init(resolve: ((JSONPath) throws -> Any?)? = nil) {
        self.resolve = resolve
    }

    mutating func value(for path: JSONPath, in obj: Any) throws -> Any {
        if let cached = values[path] {
            return cached
        }

        let value = try resolve?(path) ?? path.getValue(for: obj)
        values[path] = value
        return value
    }
}
