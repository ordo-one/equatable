import Foundation
import SwiftDiagnostics
import SwiftSyntax
import SwiftSyntaxBuilder
import SwiftSyntaxMacros

extension EquatableMacro {
    enum Isolation {
        case nonisolated
        case isolated
        case main
    }

    static func extractIsolation(from node: AttributeSyntax) -> Isolation? {
        let isolation = node.arguments?.as(LabeledExprListSyntax.self)?
            .first { $0.label?.text == "isolation" }?
            .expression.as(MemberAccessExprSyntax.self)

        switch isolation?.declName.baseName.text {
        case "isolated": return .isolated
        case "nonisolated": return .nonisolated
        #if swift(>=6.2)
            case "main": return .main
        #endif
        default: return nil
        }
    }
}
