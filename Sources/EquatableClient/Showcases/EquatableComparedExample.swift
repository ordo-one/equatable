import Equatable
import Foundation

@Equatable
struct EquatableComparedExample: Hashable {
    let name: String
    @EquatableCompared(.identity)
    let byIdentity: Foo
    @EquatableCompared(by: \Foo.id)
    let byKeyPath: Foo
    @EquatableCompared(using: FooComparedByUUIDString.self)
    let byProjection: Foo
    @EquatableCompared(using: FooComparator.self)
    let byComparator: Foo

    @EquatableIgnoredUnsafeClosure let closure: (() -> Void)?
}

class Foo {
    let id: UUID

    init() {
        id = UUID()
    }
}

enum FooComparedByUUIDString: EquatableComparisonStrategy {
    static func comparisonValue(for value: Foo) -> some Hashable {
        value.id.uuidString
    }
}

enum FooComparator: HashableComparator {
    static func areEqual(_ lhs: Foo, _ rhs: Foo) -> Bool {
        lhs.id == rhs.id
    }

    static func hash(_ value: Foo, into hasher: inout Hasher) {
        hasher.combine(value.id)
    }
}
