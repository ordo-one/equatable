import SwiftCompilerPlugin
import SwiftDiagnostics
import SwiftSyntax
import SwiftSyntaxBuilder
import SwiftSyntaxMacros

/// A peer macro that marks properties to be ignored in `Equatable` conformance generation.
///
/// This macro allows developers to explicitly exclude specific properties from the equality comparison
/// when using the `@Equatable` macro. It performs validation to ensure it's used correctly.
///
/// Usage:
/// ```swift
/// @Equatable
/// struct User {
///     let id: UUID
///     let name: String
///     @EquatableIgnored var temporaryCache: [String: Any] // This property will be excluded
/// }
/// ```
///
/// This macro cannot be applied to:
/// - Non-property declarations
/// - Closure properties
/// - Properties already marked with `@Binding`
public struct EquatableIgnoredMacro: PeerMacro {
    private static let unignorablePropertyWrappers: Set = [
        "Binding",
        "FocusedBinding"
    ]

    public static func expansion(
        of node: AttributeSyntax,
        providingPeersOf declaration: some DeclSyntaxProtocol,
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] {
        guard let varDecl = declaration.as(VariableDeclSyntax.self),
              let binding = varDecl.bindings.first
        else {
            let diagnostic = Diagnostic(
                node: node,
                message: MacroExpansionErrorMessage("@EquatableIgnored can only be applied to properties")
            )
            context.diagnose(diagnostic)
            return []
        }

        let isClosureProperty = if let typeAnnotation = binding.typeAnnotation?.type {
            isClosure(type: typeAnnotation)
        } else {
            (binding.initializer?.value).map(isClosure(expression:)) ?? false
        }
        if isClosureProperty {
            let diagnostic = Diagnostic(
                node: node,
                message: MacroExpansionErrorMessage("@EquatableIgnored cannot be applied to closures")
            )
            context.diagnose(diagnostic)
        }

        if let unignorableAttribute = varDecl.attributes
            .compactMap(swiftUIAttributeName(_:))
            .first(where: unignorablePropertyWrappers.contains(_:)) {
            let diagnostic = Diagnostic(
                node: node,
                message: MacroExpansionErrorMessage("@EquatableIgnored cannot be applied to @\(unignorableAttribute) properties")
            )
            context.diagnose(diagnostic)
            return []
        }

        return []
    }

    /// The name of an attribute spelled `@Name` or `@SwiftUI.Name`.
    private static func swiftUIAttributeName(_ attribute: AttributeListSyntax.Element) -> String? {
        guard let attributeName = attribute.as(AttributeSyntax.self)?.attributeName else {
            return nil
        }
        if let memberType = attributeName.as(MemberTypeSyntax.self) {
            return memberType.baseType.as(IdentifierTypeSyntax.self)?.name.text == "SwiftUI" ? memberType.name.text : nil
        }
        return attributeName.as(IdentifierTypeSyntax.self)?.name.text
    }
}
