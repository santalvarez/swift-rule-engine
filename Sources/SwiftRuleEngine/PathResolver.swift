//
//  PathResolver.swift
//  SwiftRuleEngine
//
//  Created by Santiago Alvarez on 07/12/2026.
//

/// Resolves paths against a concrete input type.
public protocol PathResolver {
    associatedtype Input

    /// Return `nil` to use the default lookup, or `NSNull()` for an explicit null.
    /// A thrown error skips the current rule. The engine handles the root path `$` directly.
    func resolve(_ path: JSONPath, in input: Input) throws -> Any?
}
