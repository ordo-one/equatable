import Equatable
import Foundation

@Equatable
struct Person {
    let name: String
    let lastName: String
    let random: String
    let id: UUID
    @EquatableIgnoredUnsafeClosure let closure: (() -> Void)?
}

struct NestedType: Equatable {
    let nestedInt: Int
}

@Equatable
struct Record {
    let nestedType: NestedType
    let array: [Int]
    let basicInt: Int
    let basicString: String
}

@Equatable
struct UserByID: Hashable {
    let id: Int
    @EquatableIgnored var name = ""
}

func demonstrateIgnoredProperties() {
    let original = UserByID(id: 1, name: "Alex")
    let renamed = UserByID(id: 1, name: "Sam")
    precondition(original == renamed)
    precondition(Set([original, renamed]).count == 1)
}
