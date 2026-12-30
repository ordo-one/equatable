import SwiftSyntax

extension ExprSyntax {
    /// Whether the expression is a closure literal, ignoring parentheses around it.
    var isClosure: Bool {
        withoutParentheses.is(ClosureExprSyntax.self)
    }

    /// Whether the syntax alone proves that the value isn't a closure.
    /// Calls and references may evaluate to a closure, so they return `false`.
    var isKnownNonClosure: Bool {
        let expression = withoutParentheses
        if let prefixed = expression.as(PrefixOperatorExprSyntax.self) {
            return prefixed.expression.isKnownNonClosure
        }
        switch expression.kind {
        case .integerLiteralExpr, .floatLiteralExpr, .booleanLiteralExpr, .stringLiteralExpr, .regexLiteralExpr,
             .arrayExpr, .dictionaryExpr, .tupleExpr:
            return true
        default:
            return false
        }
    }

    private var withoutParentheses: ExprSyntax {
        guard let elements = self.as(TupleExprSyntax.self)?.elements,
              elements.count == 1, let element = elements.first, element.label == nil else {
            return self
        }
        return element.expression.withoutParentheses
    }
}
