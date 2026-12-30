import SwiftSyntax

extension AttributeSyntax {
    /// Whether the attribute is spelled `@name` or `@Equatable.name`, regardless of trivia between the components.
    func isEquatableMacro(named name: String) -> Bool {
        if let identifierType = attributeName.as(IdentifierTypeSyntax.self) {
            return identifierType.name.text == name
        }
        let memberType = attributeName.as(MemberTypeSyntax.self)
        return memberType?.name.text == name
            && memberType?.baseType.as(IdentifierTypeSyntax.self)?.name.text == "Equatable"
    }
}
