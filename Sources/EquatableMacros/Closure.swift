import SwiftSyntax

func isClosure(type: TypeSyntax) -> Bool {
    if let attributedType = type.as(AttributedTypeSyntax.self) {
        return isClosure(type: attributedType.baseType)
    }

    if type.is(FunctionTypeSyntax.self) {
        return true
    }

    // If it's an optional closure extract the type from the tuple
    if let elementType = type.as(OptionalTypeSyntax.self)?.wrappedType.as(TupleTypeSyntax.self)?.elements.first?.type {
        return isClosure(type: elementType)
    }

    if let implicitlyUnwrappedType = type.as(ImplicitlyUnwrappedOptionalTypeSyntax.self) {
        return isClosure(type: implicitlyUnwrappedType.wrappedType)
    }

    return false
}

/// Whether the expression is a closure literal, ignoring parentheses around it.
func isClosure(expression: ExprSyntax) -> Bool {
    expression.withoutParentheses.is(ClosureExprSyntax.self)
}

/// Whether the syntax alone proves that the value isn't a closure.
/// Calls and references may evaluate to a closure, so they return `false`.
func isKnownNonClosure(expression: ExprSyntax) -> Bool {
    let expression = expression.withoutParentheses
    if let prefixed = expression.as(PrefixOperatorExprSyntax.self) {
        return isKnownNonClosure(expression: prefixed.expression)
    }
    switch expression.kind {
    case .integerLiteralExpr, .floatLiteralExpr, .booleanLiteralExpr, .stringLiteralExpr, .regexLiteralExpr,
         .arrayExpr, .dictionaryExpr, .tupleExpr:
        return true
    default:
        return false
    }
}

private extension ExprSyntax {
    var withoutParentheses: ExprSyntax {
        guard let elements = self.as(TupleExprSyntax.self)?.elements,
              elements.count == 1, let element = elements.first, element.label == nil else {
            return self
        }
        return element.expression.withoutParentheses
    }
}
