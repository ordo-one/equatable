import SwiftSyntax

extension StructDeclSyntax {
    var isHashable: Bool {
        inheritanceClause?.inheritedTypes.contains { inherited in
            var type = inherited.type
            while let attributed = type.as(AttributedTypeSyntax.self) {
                type = attributed.baseType
            }
            return type.isHashable
        } ?? false
    }
}
