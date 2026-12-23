import Equatable

private protocol User {}

private struct Member: User {
    let name: String
}

private struct Guest: User {
    let alias: String
}

// This overload works for pairs of users even though [any User] isn't Equatable.
// swiftlint:disable:next static_operator
private func == (lhs: any User, rhs: any User) -> Bool {
    switch (lhs, rhs) {
    case let (left as Member, right as Member):
        left.name == right.name
    case let (left as Guest, right as Guest):
        left.alias.lowercased() == right.alias.lowercased()
    default:
        false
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
    let users: [any User]
}

func demonstrateUsersComparison() {
    let state = UsersState(users: [Member(name: "Alex"), Guest(alias: "Sam")])
    precondition(state == UsersState(users: [Member(name: "Alex"), Guest(alias: "SAM")]))
    precondition(state != UsersState(users: [Member(name: "Alex"), Member(name: "Sam")]))
}
