/// Compares two property values directly, including values of existential types.
///
/// Use a comparator when equality needs both inputs, for example to compare
/// ordered identifiers without allocating intermediate arrays. A custom `==`
/// overload can be called here even if the type never declared `Equatable`
/// conformance. The overload alone cannot satisfy a generic `Equatable` constraint.
///
/// Equality must be reflexive, symmetric and transitive. Comparisons must be
/// deterministic, free of side effects and accessible from the isolation context
/// selected by `@Equatable`. Earlier mismatches can skip this comparison.
public protocol EquatableComparator {
    /// The type of property accepted by the comparator.
    associatedtype Value

    /// Returns whether the two property values are equal.
    static func areEqual(_ lhs: Value, _ rhs: Value) -> Bool
}

/// A comparator that also contributes to the containing type's generated hash.
///
/// For example, if equality compares only ordered identifiers, combine the count
/// followed by each identifier in order. Omit fields ignored by equality.
public protocol HashableComparator: EquatableComparator {
    /// Feeds the property into the hasher. Equal values must feed the same components
    /// in the same order.
    static func hash(_ value: Value, into hasher: inout Hasher)
}

/// Resolve the metatype before looking up comparisonValue(for:). Returning the
/// concrete projection type preserves overload resolution at the property site.
@inlinable
public func _$comparisonStrategy<Strategy: EquatableComparisonStrategy>(_ strategy: Strategy.Type) -> Strategy.Type {
    strategy
}

/// A comparator may have its own unrelated comparisonValue(for:) method.
@inlinable
public func _$comparisonStrategy<Comparator: EquatableComparator>(_: Comparator.Type) -> _$ComparatorValue<Comparator>.Type {
    _$ComparatorValue<Comparator>.self
}

/// A value compared and optionally hashed by the property's comparator.
public struct _$ComparatorValue<Comparator: EquatableComparator>: Equatable { // swiftlint:disable:this type_name
    @usableFromInline let value: Comparator.Value

    @usableFromInline
    init(_ value: Comparator.Value) {
        self.value = value
    }

    @inlinable
    public static func comparisonValue(for value: Comparator.Value) -> Self {
        Self(value)
    }

    @inlinable
    public static func == (lhs: Self, rhs: Self) -> Bool {
        Comparator.areEqual(lhs.value, rhs.value)
    }
}

extension _$ComparatorValue: Hashable where Comparator: HashableComparator {
    @inlinable
    public func hash(into hasher: inout Hasher) {
        Comparator.hash(value, into: &hasher)
    }
}
