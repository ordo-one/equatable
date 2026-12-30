import SwiftSyntax

extension PatternBindingSyntax {
    /// Whether the binding declares storage: it has no accessors, or only `willSet`/`didSet` observers.
    var isStored: Bool {
        guard let accessorBlock else { return true }
        guard case let .accessors(accessors) = accessorBlock.accessors, !accessors.isEmpty else { return false }
        return accessors.allSatisfy {
            $0.accessorSpecifier.tokenKind == .keyword(.willSet) || $0.accessorSpecifier.tokenKind == .keyword(.didSet)
        }
    }
}
