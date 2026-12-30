import EquatableMacros
import SwiftSyntaxMacroExpansion
import SwiftSyntaxMacrosGenericTestSupport
import Testing

private func strategyComparison(property: String) -> String {
    let strategy = "_$comparisonStrategy(__macro_local_18ComparisonStrategyfMu_.self)"
    return "\(strategy).comparisonValue(for: lhs.\(property)) == "
        + "\(strategy).comparisonValue(for: rhs.\(property))"
}

/// The compiler omits `Hashable` from the requested conformances if the type already states it, for example in an extension.
private let extensionHashableMacroSpecs = [
    "Equatable": MacroSpec(type: EquatableMacro.self, conformances: ["Equatable"])
]

@Suite
struct EquatableComparisonMacroTests {
    @Test
    func hashExpressionsCannotBeShadowedByPropertyNames() {
        assertMacroExpansion(
            """
            @Equatable
            struct Model: Hashable {
                @EquatableCompared(using: Normalize.self) var hasher: String
                @EquatableCompared(.identity) var ObjectIdentifier: Owner?
            }
            """,
            expandedSource: """
            struct Model: Hashable {
                @EquatableCompared(using: Normalize.self) var hasher: String
                @EquatableCompared(.identity) var ObjectIdentifier: Owner?
            }

            extension Model: Equatable {
                nonisolated public static func == (lhs: Self, rhs: Self) -> Bool {
                    typealias __macro_local_18ComparisonStrategyfMu_ = Normalize
                    return \(strategyComparison(property: "hasher")) && lhs.ObjectIdentifier === rhs.ObjectIdentifier
                }
            }

            extension Model {
                nonisolated public func hash(into hasher: inout Hasher) {
                    typealias __macro_local_18ComparisonStrategyfMu_ = Normalize
                    hasher.combine(_$comparisonStrategy(__macro_local_18ComparisonStrategyfMu_.self).comparisonValue(for: self.hasher))
                    hasher.combine(
                        { (object: Swift.AnyObject?) -> Swift.ObjectIdentifier? in
                            guard let object else {
                                return nil
                            }
                            return .init(object)
                        }(self.ObjectIdentifier)
                    )
                }
            }
            """,
            macroSpecs: macroSpecs,
            failureHandler: failureHander
        )
    }

    @Test
    func qualifiedHashableUsesComparisonStrategyForHashing() {
        assertMacroExpansion(
            """
            @Equatable
            struct Model: Swift.Hashable {
                @EquatableCompared(using: Normalize.self) var name: String
            }
            """,
            expandedSource: """
            struct Model: Swift.Hashable {
                @EquatableCompared(using: Normalize.self) var name: String
            }

            extension Model: Equatable {
                nonisolated public static func == (lhs: Self, rhs: Self) -> Bool {
                    typealias __macro_local_18ComparisonStrategyfMu_ = Normalize
                    return \(strategyComparison(property: "name"))
                }
            }

            extension Model {
                nonisolated public func hash(into hasher: inout Hasher) {
                    typealias __macro_local_18ComparisonStrategyfMu_ = Normalize
                    hasher.combine(_$comparisonStrategy(__macro_local_18ComparisonStrategyfMu_.self).comparisonValue(for: self.name))
                }
            }
            """,
            macroSpecs: macroSpecs,
            failureHandler: failureHander
        )
    }

    @Test(arguments: [
        ("loadable", "any Loadable", "AnyLoadableComparator"),
        ("token", "Token", "TokenComparator"),
        ("users", "[any User]", "UsersComparator"),
    ])
    func comparatorOmitsEquatableCheck(property: String, type: String, comparator: String) {
        assertMacroExpansion(
            """
            @Equatable
            struct Model {
                @EquatableCompared(using: \(comparator).self)
                let \(property): \(type)
            }
            """,
            expandedSource: """
            struct Model {
                @EquatableCompared(using: \(comparator).self)
                let \(property): \(type)
            }

            extension Model: Equatable {
                nonisolated public static func == (lhs: Self, rhs: Self) -> Bool {
                    typealias __macro_local_18ComparisonStrategyfMu_ = \(comparator)
                    return \(strategyComparison(property: property))
                }
            }
            """,
            macroSpecs: macroSpecs,
            failureHandler: failureHander
        )
    }

    @Test
    func projectionDrivesBothEqualityAndHashing() {
        assertMacroExpansion(
            #"""
            @Equatable
            struct Model: Hashable {
                @EquatableCompared(by: \Document.identifier)
                var document: Document
            }
            """#,
            expandedSource: #"""
            struct Model: Hashable {
                @EquatableCompared(by: \Document.identifier)
                var document: Document
            }

            extension Model: Equatable {
                nonisolated public static func == (lhs: Self, rhs: Self) -> Bool {
                    lhs.document[keyPath: \Document.identifier] == rhs.document[keyPath: \Document.identifier]
                }
            }

            extension Model {
                nonisolated public func hash(into hasher: inout Hasher) {
                    hasher.combine(self.document[keyPath: \Document.identifier])
                }
            }
            """#,
            macroSpecs: macroSpecs,
            failureHandler: failureHander
        )
    }

    @Test
    func identityAndStrategyDriveBothEqualityAndHashing() {
        assertMacroExpansion(
            """
            @Equatable
            struct Model: Hashable {
                @EquatableCompared(.identity) var owner: Owner?
                @EquatableCompared(using: Normalize.self) var name: String
            }
            """,
            expandedSource: """
            struct Model: Hashable {
                @EquatableCompared(.identity) var owner: Owner?
                @EquatableCompared(using: Normalize.self) var name: String
            }

            extension Model: Equatable {
                nonisolated public static func == (lhs: Self, rhs: Self) -> Bool {
                    typealias __macro_local_18ComparisonStrategyfMu_ = Normalize
                    return \(strategyComparison(property: "name")) && lhs.owner === rhs.owner
                }
            }

            extension Model {
                nonisolated public func hash(into hasher: inout Hasher) {
                    typealias __macro_local_18ComparisonStrategyfMu_ = Normalize
                    hasher.combine(_$comparisonStrategy(__macro_local_18ComparisonStrategyfMu_.self).comparisonValue(for: self.name))
                    hasher.combine(
                        { (object: Swift.AnyObject?) -> Swift.ObjectIdentifier? in
                            guard let object else {
                                return nil
                            }
                            return .init(object)
                        }(self.owner)
                    )
                }
            }
            """,
            macroSpecs: macroSpecs,
            failureHandler: failureHander
        )
    }

    @Test
    func unannotatedPropertiesUseTheHelpersAndTheCheckSkipsAnnotatedOnes() {
        assertMacroExpansion(
            #"""
            @Equatable
            struct Model: Hashable {
                let id: String
                @EquatableCompared(by: \Document.identifier)
                var document: Document
            }
            """#,
            expandedSource: #"""
            struct Model: Hashable {
                @_EquatableCheck(value: _$value(of: String.self))
                let id: String
                @EquatableCompared(by: \Document.identifier)
                var document: Document
            }

            extension Model: Equatable {
                nonisolated public static func == (lhs: Self, rhs: Self) -> Bool {
                    _$isEqual(lhs.id, rhs.id) && lhs.document[keyPath: \Document.identifier] == rhs.document[keyPath: \Document.identifier]
                }
            }

            extension Model {
                nonisolated public func hash(into hasher: inout Hasher) {
                    _$hash(self.id, into: &hasher)
                    hasher.combine(self.document[keyPath: \Document.identifier])
                }
            }
            """#,
            macroSpecs: macroSpecs,
            failureHandler: failureHander
        )
    }

    @Test(arguments: [
        ("struct Model", true),
        ("struct Model<Value: Hashable>: Hashable", true),
        // The requirements of an extension on a generic type aren't visible to the macro.
        ("struct Model<Value: Equatable>", false),
    ])
    func hashableDeclaredInExtensionGeneratesHashingOnlyForNonGenericTypes(declaration: String, isGenerated: Bool) {
        let hashing = """


        extension Model {
            nonisolated public func hash(into hasher: inout Hasher) {
                _$hash(self.count, into: &hasher)
            }
        }
        """
        assertMacroExpansion(
            """
            @Equatable
            \(declaration) {
                let count: Int
            }
            """,
            expandedSource: """
            \(declaration) {
                @_EquatableCheck(value: _$value(of: Int.self))
                let count: Int
            }

            extension Model: Equatable {
                nonisolated public static func == (lhs: Self, rhs: Self) -> Bool {
                    _$isEqual(lhs.count, rhs.count)
                }
            }\(isGenerated ? hashing : "")
            """,
            macroSpecs: extensionHashableMacroSpecs,
            failureHandler: failureHander
        )
    }

    @Test(arguments: [
        ("enum Outer", true),
        ("struct Outer<Value: Equatable>", false),
        // An extension doesn't show whether the extended type is generic.
        ("extension Outer", false),
    ])
    func nestedStructsGenerateHashingOnlyInNonGenericContexts(outer: String, isGenerated: Bool) {
        let hashing = """


        extension Outer.Model {
            nonisolated public func hash(into hasher: inout Hasher) {
                _$hash(self.count, into: &hasher)
            }
        }
        """
        assertMacroExpansion(
            """
            \(outer) {
                @Equatable
                struct Model {
                    let count: Int
                }
            }
            """,
            expandedSource: """
            \(outer) {
                struct Model {
                    @_EquatableCheck(value: _$value(of: Int.self))
                    let count: Int
                }
            }

            extension Outer.Model: Equatable {
                nonisolated public static func == (lhs: Self, rhs: Self) -> Bool {
                    _$isEqual(lhs.count, rhs.count)
                }
            }\(isGenerated ? hashing : "")
            """,
            macroSpecs: extensionHashableMacroSpecs,
            failureHandler: failureHander
        )
    }
}
