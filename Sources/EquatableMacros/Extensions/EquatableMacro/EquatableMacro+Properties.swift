import SwiftSyntax
import SwiftSyntaxBuilder
import SwiftSyntaxMacros

extension EquatableMacro {
    /// Builds the `@_EquatableCheck` attribute for a property, or `nil` when the property's type
    /// can't be expressed as a macro argument (its comparison is then only checked by `_$isEqual`).
    /// Only properties without an `@EquatableCompared` marker are checked; see `EquatableProperty`.
    static func makeCheckAttribute(for property: EquatableProperty) -> AttributeSyntax? {
        if let type = property.type {
            guard let metatype = checkMetatypeExpression(for: type) else {
                return nil
            }
            return "@_EquatableCheck(value: _$value(of: \(metatype)))"
        }
        if let initializer = property.initializer {
            // Tuple literals are checked by the tuple overloads of `_$isEqual`.
            if initializer.is(TupleExprSyntax.self) || !canBeMacroArgument(initializer) {
                return nil
            }
            return "@_EquatableCheck(value: \(initializer.trimmed))"
        }
        return nil
    }

    /// Whether an initializer can be copied into the argument of `@_EquatableCheck(value:)`.
    ///
    /// Names declared inside a closure (parameters, local variables) don't resolve in an attribute argument,
    /// and `if` and `switch` expressions are only allowed as the source of an assignment.
    private static func canBeMacroArgument(_ initializer: ExprSyntax) -> Bool {
        let finder = UnsupportedArgumentFinder(viewMode: .sourceAccurate)
        finder.walk(initializer)
        return !finder.foundUnsupportedExpression
    }

    /// `Type.self` for the given type, parenthesised where the grammar requires it.
    static func checkMetatypeExpression(for type: TypeSyntax) -> ExprSyntax? {
        let type = type.trimmed

        // Literal tuples and metatypes are checked by their dedicated `_$isEqual` overloads.
        if type.is(TupleTypeSyntax.self) || type.is(MetatypeTypeSyntax.self) {
            return nil
        }
        // `some P` can't be spelled as a metatype; `(some P).self` is rejected by the compiler.
        if let someOrAny = type.as(SomeOrAnyTypeSyntax.self), someOrAny.someOrAnySpecifier.tokenKind == .keyword(.some) {
            return nil
        }
        // `Bar!` is `Bar?` to the generated `==`.
        if let implicitlyUnwrapped = type.as(ImplicitlyUnwrappedOptionalTypeSyntax.self) {
            return "(\(implicitlyUnwrapped.wrappedType.trimmed)?).self"
        }

        let canBeFollowedByDotSelf = type.is(IdentifierTypeSyntax.self)
            || type.is(MemberTypeSyntax.self)
            || type.is(OptionalTypeSyntax.self)
            || type.is(ArrayTypeSyntax.self)
            || type.is(DictionaryTypeSyntax.self)
        if canBeFollowedByDotSelf {
            return "\(type).self"
        }
        return "(\(type)).self"
    }
}

/// Finds expressions that don't compile when an initializer is copied into a macro argument.
private final class UnsupportedArgumentFinder: SyntaxVisitor {
    private(set) var foundUnsupportedExpression = false

    override func visit(_: ClosureExprSyntax) -> SyntaxVisitorContinueKind {
        foundUnsupportedExpression = true
        return .skipChildren
    }

    override func visit(_: IfExprSyntax) -> SyntaxVisitorContinueKind {
        foundUnsupportedExpression = true
        return .skipChildren
    }

    override func visit(_: SwitchExprSyntax) -> SyntaxVisitorContinueKind {
        foundUnsupportedExpression = true
        return .skipChildren
    }
}
