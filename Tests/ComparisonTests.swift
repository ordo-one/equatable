import Equatable
import Testing

private final class IdentityValue {
    let id: Int

    init(_ id: Int) {
        self.id = id
    }
}

private final class EquatableValue: Equatable {
    let id: Int

    init(_ id: Int) {
        self.id = id
    }

    static func == (lhs: EquatableValue, rhs: EquatableValue) -> Bool {
        lhs.id == rhs.id
    }
}

private final class HashableValue: Hashable {
    let id: Int

    init(_ id: Int) {
        self.id = id
    }

    static func == (lhs: HashableValue, rhs: HashableValue) -> Bool {
        lhs.id == rhs.id
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}

@Equatable
private struct DefaultProperties: Hashable {
    let object: IdentityValue
    let value: EquatableValue
    let hashable: HashableValue
    let optionalObject: IdentityValue?
    let optionalValue: EquatableValue?
    let optionalHashable: HashableValue?
    let type: Any.Type
}

private let flag = true

/// The initializers of these properties can't be copied into the argument of `@_EquatableCheck`.
@Equatable
private struct InitializerProperties {
    let mapped = [1].map { value in value + 1 }
    let conditional = if flag { 1 } else { 2 }
    let switched = switch flag {
    case true: "a"
    case false: "b"
    }

    var id: Int
}

private typealias Pair = (Int, String)
private typealias LabeledPair = (x: Int, y: Int)

private func makeLabeledPair() -> LabeledPair {
    (1, 2)
}

@Equatable
private struct TupleProperties {
    var pair: Pair
    var labeled: LabeledPair
    var inferred = makeLabeledPair()
}

private protocol Shape {}
private struct Circle: Shape {}
private struct Square: Shape {}
private typealias AnyMetatype = Any.Type
private typealias ShapeMetatype = any Shape.Type
private typealias OptionalShapeMetatype = (any Shape.Type)?

@Equatable
private struct MetatypeProperties: Hashable {
    var any: Any.Type?
    var concrete: Int.Type?
    var unwrapped: Any.Type!
    var alias: AnyMetatype = Int.self
    var shape: ShapeMetatype = Circle.self
    var optionalShape: OptionalShapeMetatype = nil
}

@Equatable
private struct VoidProperties: Hashable {
    var void: Void
    var empty: ()
    var id: Int
}

/// A type with a custom `==` but no `Equatable` conformance, as described in the README.
private final class UnconformedClass {
    let id: Int

    init(_ id: Int) {
        self.id = id
    }

    static func == (lhs: UnconformedClass, rhs: UnconformedClass) -> Bool {
        lhs.id == rhs.id
    }
}

private struct RawValue: RawRepresentable {
    var rawValue: Int
}

private enum UnconformedClassComparator: EquatableComparator {
    static func areEqual(_ lhs: UnconformedClass, _ rhs: UnconformedClass) -> Bool {
        lhs == rhs
    }
}

@Equatable
private struct UnmigratedProperties {
    let object: UnconformedClass
}

@Equatable
private struct MigratedProperties {
    @EquatableCompared(using: UnconformedClassComparator.self)
    var object: UnconformedClass
    @EquatableCompared(by: \RawValue.rawValue)
    var raw: RawValue
}

@Suite
struct ComparisonTests {
    @Test
    func initializersThatCannotBeMacroArgumentsAreCompared() {
        let lhs = InitializerProperties(id: 1)
        let same = InitializerProperties(id: 1)
        #expect(lhs == same)
        #expect(lhs != InitializerProperties(id: 2))
    }

    @Test
    func tuplesBehindAliasesAndCallsAreCompared() {
        let value = TupleProperties(pair: (1, "a"), labeled: (1, 2))
        #expect(value == TupleProperties(pair: (1, "a"), labeled: (1, 2)))
        #expect(value != TupleProperties(pair: (1, "b"), labeled: (1, 2)))
        #expect(value != TupleProperties(pair: (1, "a"), labeled: (1, 3)))
        #expect(value != TupleProperties(pair: (1, "a"), labeled: (1, 2), inferred: (1, 3)))
    }

    @Test
    func optionalMetatypesUseTypeIdentity() {
        let value = MetatypeProperties(any: Int.self, concrete: Int.self, optionalShape: Circle.self)
        let equal = MetatypeProperties(any: Int.self, concrete: Int.self, optionalShape: Circle.self)
        #expect(value == equal)
        #expect(value.hashValue == equal.hashValue)
        #expect(value != MetatypeProperties(any: String.self, concrete: Int.self, optionalShape: Circle.self))
        #expect(value != MetatypeProperties(any: nil, concrete: Int.self, optionalShape: Circle.self))
        #expect(value != MetatypeProperties(any: Int.self, concrete: nil, optionalShape: Circle.self))
        #expect(value != MetatypeProperties(any: Int.self, concrete: Int.self, optionalShape: Square.self))
        #expect(value != MetatypeProperties(any: Int.self, concrete: Int.self, unwrapped: Int.self, optionalShape: Circle.self))

        let empty = MetatypeProperties()
        let otherEmpty = MetatypeProperties()
        #expect(empty == otherEmpty)
    }

    @Test
    func voidPropertiesAreAlwaysEqual() {
        let value = VoidProperties(void: (), empty: (), id: 1)
        #expect(value == VoidProperties(void: (), empty: (), id: 1))
        #expect(value.hashValue == VoidProperties(void: (), empty: (), id: 1).hashValue)
        #expect(value != VoidProperties(void: (), empty: (), id: 2))
    }

    @Test
    func customOperatorsWithoutConformanceNeedAnExplicitComparison() {
        let first = UnconformedClass(1)
        let second = UnconformedClass(1)
        #expect(UnmigratedProperties(object: first) != UnmigratedProperties(object: second))

        let migrated = MigratedProperties(object: first, raw: RawValue(rawValue: 1))
        #expect(migrated == MigratedProperties(object: second, raw: RawValue(rawValue: 1)))
        #expect(migrated != MigratedProperties(object: second, raw: RawValue(rawValue: 2)))
        #expect(migrated != MigratedProperties(object: UnconformedClass(2), raw: RawValue(rawValue: 1)))
    }

    @Test
    func generatedConformancePreservesDefaultComparisonAndHashing() {
        let object = IdentityValue(1)
        let first = DefaultProperties(
            object: object,
            value: EquatableValue(2),
            hashable: HashableValue(3),
            optionalObject: object,
            optionalValue: EquatableValue(4),
            optionalHashable: HashableValue(5),
            type: Int.self
        )
        let equal = DefaultProperties(
            object: object,
            value: EquatableValue(2),
            hashable: HashableValue(3),
            optionalObject: object,
            optionalValue: EquatableValue(4),
            optionalHashable: HashableValue(5),
            type: Int.self
        )
        let different = DefaultProperties(
            object: IdentityValue(1),
            value: EquatableValue(2),
            hashable: HashableValue(3),
            optionalObject: object,
            optionalValue: EquatableValue(4),
            optionalHashable: HashableValue(5),
            type: Int.self
        )
        #expect(first == equal)
        #expect(first.hashValue == equal.hashValue)
        #expect(first != different)
        #expect(Set([first, equal, different]).count == 2)
    }

    @Test
    func equatableValuesUseValueEquality() {
        #expect(_$isEqual(1, 1))
        #expect(!_$isEqual(1, 2))
        #expect(_$isEqual(Optional(1), Optional(1)))
        #expect(!_$isEqual(Optional(1), nil))
    }

    @Test
    func nonEquatableClassesUseIdentity() {
        let first = IdentityValue(1)
        let second = IdentityValue(1)
        #expect(_$isEqual(first, first))
        #expect(!_$isEqual(first, second))

        let optional: IdentityValue? = first
        let none: IdentityValue? = nil
        #expect(_$isEqual(optional, first))
        #expect(!_$isEqual(optional, Optional(second)))
        #expect(_$isEqual(none, none))
        #expect(!_$isEqual(optional, none))
        #expect(!_$isEqual(none, optional))
    }

    @Test
    func equatableClassesUseTheirCustomEquality() {
        let first = EquatableValue(1)
        let second = EquatableValue(1)
        let different = EquatableValue(2)
        #expect(_$isEqual(first, second))
        #expect(!_$isEqual(first, different))

        let none: EquatableValue? = nil
        #expect(_$isEqual(Optional(first), Optional(second)))
        #expect(!_$isEqual(Optional(first), Optional(different)))
        #expect(_$isEqual(none, none))
        #expect(!_$isEqual(Optional(first), none))
        #expect(!_$isEqual(none, Optional(second)))
    }

    @Test
    func metatypesUseTypeIdentity() {
        #expect(_$isEqual(Int.self, Int.self))
        #expect(!_$isEqual(Int.self, String.self))
    }

    @Test(arguments: [true, false])
    func tuplesCompareThroughLastElement(matches: Bool) {
        let last = matches ? 1 : 2
        #expect(_$isEqual(("a", 1), ("a", last)) == matches)
        #expect(_$isEqual(("a", true, 1), ("a", true, last)) == matches)
        #expect(_$isEqual(("a", true, 0, 1), ("a", true, 0, last)) == matches)
        #expect(_$isEqual(("a", true, 0, "b", 1), ("a", true, 0, "b", last)) == matches)
        #expect(_$isEqual(("a", true, 0, "b", false, 1), ("a", true, 0, "b", false, last)) == matches)
    }

    @Test
    func hashableValuesUseTheirOwnHash() {
        let value = HashableValue(1)
        let optional: HashableValue? = value
        let none: HashableValue? = nil
        #expect(hash { _$hash(42, into: &$0) } == hash { $0.combine(42) })
        #expect(hash { _$hash(value, into: &$0) } == hash { $0.combine(value) })
        #expect(hash { _$hash(optional, into: &$0) } == hash { $0.combine(optional) })
        #expect(hash { _$hash(none, into: &$0) } == hash { $0.combine(none) })
    }

    @Test
    func identityHashingUsesObjectIdentifiers() {
        let value = IdentityValue(1)
        let optional: IdentityValue? = value
        let none: IdentityValue? = nil
        #expect(hash { _$hash(value, into: &$0) } == hash { $0.combine(ObjectIdentifier(value)) })
        #expect(hash { _$hash(optional, into: &$0) } == hash { $0.combine(optional.map(ObjectIdentifier.init)) })
        #expect(hash { _$hash(none, into: &$0) } == hash { $0.combine(none.map(ObjectIdentifier.init)) })
        #expect(hash { _$hash(Int.self, into: &$0) } == hash { $0.combine(ObjectIdentifier(Int.self)) })
    }

    @Test
    func equatableOnlyClassContributesNothingToHash() {
        let value = EquatableValue(1)
        let optional: EquatableValue? = value
        let none: EquatableValue? = nil
        let empty = hash { _ in }
        #expect(hash { _$hash(value, into: &$0) } == empty)
        #expect(hash { _$hash(optional, into: &$0) } == empty)
        #expect(hash { _$hash(none, into: &$0) } == empty)
    }

    private func hash(_ combine: (inout Hasher) -> Void) -> Int {
        var hasher = Hasher()
        combine(&hasher)
        return hasher.finalize()
    }
}
