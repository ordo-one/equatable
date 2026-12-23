import EquatableMacros
import SwiftSyntaxMacroExpansion
import SwiftSyntaxMacrosGenericTestSupport
import Testing

private func strategyComparison(property: String) -> String {
    let strategy = "_$comparisonStrategy(__macro_local_18ComparisonStrategyfMu_.self)"
    return "\(strategy).comparisonValue(for: lhs.\(property)) == "
        + "\(strategy).comparisonValue(for: rhs.\(property))"
}

@Suite
struct EquatableComparisonMacroTests {
    @Test(arguments: ["Equatable", "Equatable.Equatable"])
    func comparisonMarkerAcceptsEnclosingEquatableStruct(parent: String) {
        assertMacroExpansion(
            """
            @available(*, deprecated)
            @\(parent)
            struct Model {
                @EquatableCompared(.identity) var value: Object
            }
            """,
            expandedSource: """
            @available(*, deprecated)
            @\(parent)
            struct Model {
                var value: Object
            }
            """,
            macroSpecs: ["EquatableCompared": MacroSpec(type: EquatableComparedMacro.self)],
            failureHandler: failureHander
        )
    }

    @Test(arguments: ["Namespace.Strategy.self", "GenericStrategy<Int>.self", "Namespace.Strategy<Int>.self"])
    func comparisonMarkerAcceptsStrategyMetatypesOnObservedProperties(strategy: String) {
        assertMacroExpansion(
            """
            @Equatable
            struct Model {
                @EquatableCompared(using: \(strategy)) var value: Int {
                    willSet {}
                    didSet {}
                }
            }
            """,
            expandedSource: """
            @Equatable
            struct Model {
                var value: Int {
                    willSet {}
                    didSet {}
                }
            }
            """,
            macroSpecs: ["EquatableCompared": MacroSpec(type: EquatableComparedMacro.self)],
            failureHandler: failureHander
        )
    }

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
                @_EquatableCheck(type: String.self)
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
                    _$hash(id, into: &hasher)
                    hasher.combine(self.document[keyPath: \Document.identifier])
                }
            }
            """#,
            macroSpecs: macroSpecs,
            failureHandler: failureHander
        )
    }
}
