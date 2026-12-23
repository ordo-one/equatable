import Equatable
import Testing

/// A concrete == overload is callable even though _$isEqual cannot use it.
private struct Token {
    let text: String

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.text.lowercased() == rhs.text.lowercased()
    }
}

private enum TokenComparator: EquatableComparator {
    static func areEqual(_ lhs: Token, _ rhs: Token) -> Bool {
        lhs == rhs
    }
}

@Equatable
private struct TokenState {
    @EquatableCompared(using: TokenComparator.self)
    let token: Token
}

private protocol User {}

private final class Member: User {
    let name: String
    var comparisons = 0

    init(_ name: String) {
        self.name = name
    }
}

private struct Guest: User {
    let alias: String
}

// swiftlint:disable:next static_operator
private func == (lhs: any User, rhs: any User) -> Bool {
    switch (lhs, rhs) {
    case let (left as Member, right as Member):
        left.comparisons += 1
        return left.name == right.name
    case let (left as Guest, right as Guest):
        return left.alias.lowercased() == right.alias.lowercased()
    default:
        return false
    }
}

private enum UsersComparator: EquatableComparator {
    static func areEqual(_ lhs: [any User], _ rhs: [any User]) -> Bool {
        lhs.elementsEqual(rhs) { $0 == $1 }
    }
}

@Equatable
private struct UsersState {
    @EquatableCompared(using: UsersComparator.self)
    var users: [any User]
}

private enum MemberComparator: EquatableComparator {
    static func areEqual(_ lhs: Member, _ rhs: Member) -> Bool {
        lhs == rhs
    }
}

@Equatable
private struct MemberState {
    let id: Int
    @EquatableCompared(using: MemberComparator.self)
    let member: Member
}

private enum OrderedIDs<Element: Identifiable>: EquatableComparator {
    static func areEqual(_ lhs: [Element], _ rhs: [Element]) -> Bool {
        lhs.elementsEqual(rhs) { $0.id == $1.id }
    }
}

extension OrderedIDs: HashableComparator {
    static func hash(_ value: [Element], into hasher: inout Hasher) {
        hasher.combine(value.count)
        for element in value {
            hasher.combine(element.id)
        }
    }
}

private struct Item: Identifiable, Equatable {
    let id: Int
    let title: String
}

@Equatable
private struct ItemsState: Hashable {
    @EquatableCompared(using: OrderedIDs<Item>.self)
    let items: [Item]
}

private protocol Loadable {
    var identifier: Int { get }
}

extension ComparisonDocument: Loadable {}

private struct RemoteLoadable: Loadable {
    let identifier: Int
}

private enum AnyLoadableComparisonStrategy: EquatableComparator {
    static func areEqual(_ lhs: any Loadable, _ rhs: any Loadable) -> Bool {
        lhs.identifier == rhs.identifier
    }
}

private enum AnyLoadableHashStrategy: HashableComparator {
    static func areEqual(_ lhs: any Loadable, _ rhs: any Loadable) -> Bool {
        AnyLoadableComparisonStrategy.areEqual(lhs, rhs)
    }

    static func hash(_ value: any Loadable, into hasher: inout Hasher) {
        hasher.combine(value.identifier)
    }
}

@Equatable
private struct LoadableState {
    @EquatableCompared(using: AnyLoadableComparisonStrategy.self)
    let loadable: any Loadable
}

@Equatable
private struct HashableLoadableState: Hashable {
    @EquatableCompared(using: LowercasedString.self)
    let name: String

    @EquatableCompared(using: AnyLoadableHashStrategy.self)
    let loadable: any Loadable
}

private enum CaseInsensitiveName: HashableComparator {
    /// A helper left over from a projection must not override comparator dispatch.
    static func comparisonValue(for value: String) -> String {
        value
    }

    static func areEqual(_ lhs: String, _ rhs: String) -> Bool {
        lhs.lowercased() == rhs.lowercased()
    }

    static func hash(_ value: String, into hasher: inout Hasher) {
        hasher.combine(value.lowercased())
    }
}

@Equatable
private struct ComparedName: Hashable {
    @EquatableCompared(using: CaseInsensitiveName.self)
    let name: String
}

private enum OverloadedProjection: EquatableComparisonStrategy {
    typealias Value = String?
    typealias ComparisonValue = String

    static func comparisonValue(for value: String?) -> String {
        value ?? ""
    }

    static func comparisonValue(for value: String) -> String {
        value.lowercased()
    }
}

@Equatable
private struct OverloadedName: Hashable {
    @EquatableCompared(using: OverloadedProjection.self)
    var name: String
}

private struct ProjectedKey<Value: Equatable>: Equatable {
    let value: Value
}

extension ProjectedKey where Value == String {
    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.value.lowercased() == rhs.value.lowercased()
    }
}

private enum NameKey: EquatableComparisonStrategy {
    static func comparisonValue(for value: String) -> ProjectedKey<String> {
        ProjectedKey(value: value)
    }
}

@Equatable
private struct ProjectedName {
    @EquatableCompared(using: NameKey.self)
    var name: String
}

@Suite
struct EquatableComparatorTests {
    @Test
    func comparatorIgnoresUnrelatedComparisonValueMethod() {
        let lhs = ComparedName(name: "HELLO")
        let rhs = ComparedName(name: "hello")
        #expect(lhs == rhs)
        #expect(lhs != ComparedName(name: "other"))
        #expect(lhs.hashValue == rhs.hashValue)
        #expect(Set([lhs, rhs]).count == 1)
        #expect([lhs: "found"][rhs] == "found")
    }

    @Test
    func projectionUsesSpecializedEqualityOfTheConcreteResult() {
        // Generic Equatable dispatch would use ProjectedKey's synthesized, case-sensitive equality.
        let lhs = ProjectedName(name: "HELLO")
        #expect(lhs == ProjectedName(name: "hello"))
        #expect(lhs != ProjectedName(name: "other"))
    }

    @Test
    func projectionSelectsTheExactOverloadForEqualityAndHashing() {
        let lhs = OverloadedName(name: "HELLO")
        let rhs = OverloadedName(name: "hello")
        #expect(lhs == rhs)
        #expect(lhs != OverloadedName(name: "other"))
        #expect(lhs.hashValue == rhs.hashValue)
        #expect([lhs: "found"][rhs] == "found")
    }

    @Test
    func directComparatorComparesDifferentConcreteTypes() {
        let lhs = LoadableState(loadable: ComparisonDocument(7))
        let same = LoadableState(loadable: RemoteLoadable(identifier: 7))
        let different = LoadableState(loadable: RemoteLoadable(identifier: 8))

        #expect(lhs == same)
        #expect(lhs != different)
    }

    @Test
    func directComparatorAndProjectionContributeToGeneratedHashing() {
        let lhs = HashableLoadableState(name: "BOOKS", loadable: ComparisonDocument(7))
        let same = HashableLoadableState(name: "books", loadable: RemoteLoadable(identifier: 7))
        let differentName = HashableLoadableState(name: "films", loadable: RemoteLoadable(identifier: 7))
        let differentID = HashableLoadableState(name: "books", loadable: RemoteLoadable(identifier: 8))

        #expect(lhs == same)
        #expect(lhs != differentName)
        #expect(lhs != differentID)
        #expect(lhs.hashValue == same.hashValue)
        #expect([lhs: "found"][same] == "found")
        #expect(Set([lhs]).contains(same))
        #expect(Set([lhs, same, differentName, differentID]).count == 3)

        var actualHasher = Hasher()
        lhs.hash(into: &actualHasher)
        var expectedHasher = Hasher()
        expectedHasher.combine("books")
        expectedHasher.combine(7)
        #expect(actualHasher.finalize() == expectedHasher.finalize())
    }

    @Test
    func comparatorUsesCustomOperatorWithoutEquatableConformance() {
        let lhs = TokenState(token: Token(text: "HELLO"))
        #expect(lhs == TokenState(token: Token(text: "hello")))
        #expect(lhs != TokenState(token: Token(text: "other")))
    }

    @Test
    func heterogeneousUsersUseConcreteEqualityRules() {
        let lhs = UsersState(users: [Member("Alex"), Guest(alias: "Sam")])
        let same = UsersState(users: [Member("Alex"), Guest(alias: "SAM")])
        #expect(lhs == same)
        #expect(same == lhs)
        #expect(lhs != UsersState(users: [Member("ALEX"), Guest(alias: "Sam")]))
        #expect(lhs != UsersState(users: [Member("Alex"), Guest(alias: "Pat")]))
        #expect(lhs != UsersState(users: [Member("Alex"), Member("Sam")]))
    }

    @Test
    func usersRespectOrderLengthAndEmptyCollections() {
        let member = Member("Alex")
        let guest = Guest(alias: "Sam")
        let both = UsersState(users: [member, guest])
        let prefix = UsersState(users: [member])
        let empty = UsersState(users: [])
        #expect(both != UsersState(users: [guest, member]))
        #expect(both != prefix)
        #expect(prefix != both)
        #expect(empty == UsersState(users: []))
        #expect(empty != prefix)
        #expect(prefix != empty)
    }

    @Test
    func usersStopAtFirstMismatch() {
        let mismatch = Member("Alex")
        let trailing = Member("Sam")
        let lhs = UsersState(users: [mismatch, trailing])
        let rhs = UsersState(users: [Member("Pat"), Member("Sam")])
        #expect(lhs != rhs)
        #expect(mismatch.comparisons == 1)
        #expect(trailing.comparisons == 0)
    }

    @Test
    func comparatorOverridesReferenceIdentity() {
        let lhs = MemberState(id: 1, member: Member("Alex"))
        let rhs = MemberState(id: 1, member: Member("Alex"))
        #expect(lhs.member !== rhs.member)
        #expect(lhs == rhs)
        #expect(lhs != MemberState(id: 1, member: Member("Sam")))
    }

    @Test
    func earlierMismatchSkipsComparator() {
        let member = Member("Alex")
        let lhs = MemberState(id: 1, member: member)
        #expect(lhs != MemberState(id: 2, member: Member("Alex")))
        #expect(member.comparisons == 0)
        #expect(lhs == MemberState(id: 1, member: Member("Alex")))
        #expect(member.comparisons == 1)
    }

    @Test
    func orderedIDsOverrideArrayEquality() {
        let first = Item(id: 1, title: "Before")
        let edited = Item(id: 1, title: "After")
        let second = Item(id: 2, title: "Other")
        let lhs = ItemsState(items: [first, second])
        let rhs = ItemsState(items: [edited, second])
        #expect(lhs.items != rhs.items)
        #expect(lhs.hashValue == rhs.hashValue)
        #expect(Set([lhs, rhs]).count == 1)
        #expect(lhs == rhs)
        #expect(lhs != ItemsState(items: [second, first]))
        #expect(lhs != ItemsState(items: [first, first]))
        #expect(lhs != ItemsState(items: [first]))
    }
}
