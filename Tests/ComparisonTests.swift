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

@Suite
struct ComparisonTests {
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
