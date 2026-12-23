import EquatableMacros
import SwiftSyntaxMacroExpansion
import SwiftSyntaxMacrosGenericTestSupport
import Testing

@Suite
struct EquatableComparisonMarkerMacroTests {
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
}
