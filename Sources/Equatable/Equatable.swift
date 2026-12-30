/// A macro that automatically generates an `Equatable` conformance for structs.
///
/// This macro creates a standard equality implementation by comparing all stored properties
/// that aren't explicitly marked to be skipped with `@EquatableIgnored.
/// Properties with SwiftUI property wrappers (like `@State`, `@ObservedObject`, etc.) are skipped automatically.
/// Stored properties with `willSet` or `didSet` observers are compared like any other; computed properties are not.
/// `lazy` properties are skipped, as in the conformance that Swift synthesizes: reading one requires a mutable value.
///
/// Class-typed properties don't have to be `Equatable`: they are compared by identity (`===`) unless the class
/// conforms to `Equatable`, in which case its own `==` is used. The generated `==` calls the overloaded `_$isEqual`
/// helpers, which is how overload resolution picks the right comparison for each property.
///
/// Leave properties unannotated for standard equality. Use `@EquatableCompared(.identity)`
/// to require the same class instance or `@EquatableCompared(by:)` to compare one key path.
/// With `@EquatableCompared(using:)`, choose `EquatableComparisonStrategy` to normalize
/// each value, `EquatableComparator` to compare a pair directly, or `HashableComparator`
/// when that pairwise comparison also needs generated hashing.
///
/// Explicitly compared properties skip `@_EquatableCheck`. Swift checks the selected
/// comparison in the generated equality implementation.
///
/// Structs with arbitary closures are not supported unless they are marked explicitly with `@EquatableIgnoredUnsafeClosure` -
/// meaning that they are safe because they don't  influence rendering of the view's body.
///
/// Usage:
/// ```swift
/// import Equatable
/// import SwiftUI
///
/// @Equatable
/// struct ProfileView: View {
///     var username: String   // Will be compared
///     @State private var isLoading = false           // Automatically skipped
///     @ObservedObject var viewModel: ProfileViewModel // Automatically skipped
///     @EquatableIgnored var cachedValue: String? // This property will be excluded
///     @EquatableIgnoredUnsafeClosure var onTap: () -> Void // This closure is safe and will be ignored in comparison
///     let id: UUID // will be compared first for shortcircuiting equality checks
///
///     var body: some View {
///         VStack {
///             Text(username)
///             if isLoading {
///                 ProgressView()
///             }
///         }
///     }
/// }
/// ```
///
/// The generated extension will implement the `==` operator with property comparisons
/// ordered for optimal performance (e.g., IDs and simple types first):
/// ```swift
/// extension ProfileView: Equatable {
///     nonisolated public static func == (lhs: ProfileView, rhs: ProfileView) -> Bool {
///         _$isEqual(lhs.id, rhs.id) && _$isEqual(lhs.username, rhs.username)
///     }
/// }
/// ```
///
/// If the type is marked as conforming to `Hashable` the compiler synthesized `Hashable` implementation will not be correct.
/// That's why the `@Equatable` macro will also generate a `Hashable` implementation for the type that is aligned with the `Equatable` implementation.
/// This applies whether `Hashable` is declared on the struct or in an extension. Don't implement `hash(into:)` by hand:
/// it would redeclare the generated one. Use `@EquatableCompared` to customize how a property is compared and hashed.
/// A protocol that refines `Hashable` isn't enough for the macro to generate hashing; declare `Hashable` as well.
///
/// The macro can't see the requirements of a conformance declared in an extension, such as
/// `extension Box: Hashable where Value: Hashable {}`. It therefore doesn't generate hashing from an extension for generic
/// structs, or for structs nested in a generic type or in an extension. Swift synthesizes `hash(into:)` for those from all
/// stored properties, which may not match the generated `==`. Declare `Hashable` on the struct, or implement
/// `hash(into:)` by hand.
///
/// ```swift
/// import Equatable
/// @Equatable
/// struct User: Hashable {
///     let id: Int
///     @EquatableIgnored var name = ""
/// }
/// ```
///
/// Expanded:
/// ```swift
/// extension User: Equatable {
///     nonisolated public static func == (lhs: User, rhs: User) -> Bool {
///         _$isEqual(lhs.id, rhs.id)
///     }
/// }
/// extension User {
///     nonisolated public func hash(into hasher: inout Hasher) {
///         _$hash(self.id, into: &hasher)
///     }
/// }
/// ```
///
///
/// ## Isolation
/// `Equatable` macro supports generating the conformance with different isolation levels by using the `isolation` parameter.
///  The parameter accepts three values: `.nonisolated` (default), `.isolated`, and `.main` (requires Swift 6.2 or later).
///  The chosen isolation level will be applied to the generated conformances for both `Equatable` and `Hashable` (if applicable).
///
///  ### Nonisolated (default)
///  The generated `Equatable` conformance is `nonisolated`, meaning it can be called from any context without isolation guarantees.
///  ```swift
///  @Equatable(isolation: .nonisolated) (also ommiting the parameter uses this mode)
///    struct Person {
///     let name: String
///     let age: Int
///   }
///  ```
///
///  expands to:
///  ```swift
///  extension Person: Equatable {
///   nonisolated public static func == (lhs: Person, rhs: Person) -> Bool {
///     _$isEqual(lhs.name, rhs.name) && _$isEqual(lhs.age, rhs.age)
///    }
///  }
///  ```
///
///  ### Isolated
///  The generated `Equatable` conformance is `isolated`, meaning it can only be called from within the actor's context.
///  ```swift
///  @Equatable(isolation: .isolated)
///  struct Person {
///     let name: String
///     let age: Int
///  }
///  ```
///
///  expands to:
///  ```swift
///  extension Person: Equatable {
///   public static func == (lhs: Person, rhs: Person) -> Bool {
///     _$isEqual(lhs.name, rhs.name) && _$isEqual(lhs.age, rhs.age)
///    }
///  }
///  ```
///
///  ### Main (requires Swift 6.2 or later)
///  A common case  is to have a `@MainActor` isolated type, SwiftUI views being a common example. Previously, the generated `Equatable` conformance had to be `nonisolated` in order to satisfy the protocol requirement.
///  This would then restrict us to access only nonisolated properties of the type in the generated `Equatable` function — which ment that we had to ignore all `@MainActor` isolated properties in the equality comparison.
///  Swift 6.2 introduced [isolated confomances](https://docs.swift.org/compiler/documentation/diagnostics/isolated-conformances/) allowing us to generate  `Equatable` confomances
///  which are bound to the `@MainActor`. In this way the generated `Equatable` conformance can access `@MainActor` isolated properties of the type synchonously and the compiler will guarantee that the confomance
///  will be called only from the `@MainActor` context.
///
///  We can do so by specifying `@Equatable(isolation: .main)`, e.g:
///  ```swift
///  @Equatable(isolation: .main)
///  @MainActor
///  struct Person {
///     let name: String
///     let age: Int
///  }
///  ```
///
///  expands to:
///  ```swift
///  extension Person: Equatable {
///     public static func == (lhs: Person, rhs: Person) -> Bool {
///         _$isEqual(lhs.name, rhs.name) && _$isEqual(lhs.age, rhs.age)
///     }
///  }
///  ```
///
@attached(extension, conformances: Equatable, Hashable, names: named(==), named(hash(into:)))
@attached(memberAttribute)
public macro Equatable(isolation: Isolation = .nonisolated) = #externalMacro(module: "EquatableMacros", type: "EquatableMacro")

/// Isolation level for the generated Equatable functions.
public enum Isolation {
    /// The generated `Equatable` conformance is `nonisolated`.
    case nonisolated
    /// The generated `Equatable` conformance is`isolated`.
    case isolated
    #if swift(>=6.2)
        /// The generated `Equatable` conformance is `@MainActor` isolated.
        case main
    #endif
}

/// A peer macro that marks properties to be ignored in `Equatable` conformance generation.
///
/// This macro allows developers to explicitly exclude specific properties from the equality comparison
/// when using the `@Equatable` macro. It performs validation to ensure it's used correctly.
///
/// Usage:
/// ```swift
/// @Equatable
/// struct User {
///     let id: UUID
///     let name: String
///     @EquatableIgnored var temporaryCache: [String: Any] // This property will be excluded
/// }
/// ```
///
/// This macro cannot be applied to:
/// - Non-property declarations
/// - Closure properties
/// - Properties already marked with `@Binding`
@attached(peer)
public macro EquatableIgnored() = #externalMacro(module: "EquatableMacros", type: "EquatableIgnoredMacro")

/// A macro that makes closure properties safely participate in `Equatable` conformance.
///
/// ## Overview
///
/// Closures aro not diffable by default and not allowed  when applying the `@Equatable` macro.
/// Apply the `@EquatableIgnoredUnsafeClosure` attribute to closure which are safe to be excluded from equality comparisons.
/// Only closures that do not capture value types on call site and do not influence rendering of the view's body are safe to be marked with this attribute.
///
/// ## Exammple - Safe Usage of `@EquatableIgnoredUnsafeClosure`
///
/// Apply the `@EquatableIgnoredUnsafeClosure` attribute to closure properties in your type:
///
/// ```swift
/// struct UserActions: Equatable {
///     let id: UUID
///     let name: String
///
///     @EquatableIgnoredUnsafeClosure
///     var onTap: () -> Void
/// }
///
/// struct ContentView: View {
///     var body: some View {
///         UserActions(id: UUID(), name: "Example") {
///             print("User tapped") // This closure does not capture value types on call site
///                                  // and does not influence rendering of `UserActions` view's body.
///         }
///     }
/// }
/// ```
///
/// In this example, `onTap` will be excluded from equality comparisons, allowing the `UserActions` instances to be properly compared based only on `id` and `name`.
///
/// ## Example - Unsafe Usage of `@EquatableIgnoredUnsafeClosure`
/// ```swift
/// struct DemoView: View {
///     @State var enabled = false
///
///     var body: some View {
///         Text("Enabled? \(enabled)")
///         .onTapGesture(perform: {
///             enabled.toggle()
///         })
///         Content(enabled: enabled)
///     }
/// }
///
/// struct Content: View {
///     var enabled: Bool
///     var body: some View {
///         ViewTakesClosure(
///         label: "This view takes a closure",
///         onTapGesture: {
///             // This will always print "enabled? False", because this `ViewTakesClosure`
///             // is never re-rendered (its Equatable inputs never change).
///             // The closure captures the initial value of `enabled=false`.
///             print("enabled? \(enabled)")
///         })
///     }
/// }
///
/// @Equabable
/// struct ViewTakesClosure: View {
///     let label: String
///     @EquatableIgnoredUnsafeClosure let onTapGesture: () -> Void
///
///     var body: some View {
///         Text(label)
///         .onTapGesture(perform: onTapGesture)
///     }
/// }
/// ```
///
/// In this example `ViewTakesClosure`'s closure captures the `enabled` value on callsite and since it's marked with `@EquatableIgnoredUnsafeClosure`
/// it will not cause a re-render when the value of `enabled` changes. The closure will always print the initial value of `enabled` which is an incorrect behavior.
///
/// ## Requirements
///
/// - The decorated property must be a closure type
@attached(peer)
public macro EquatableIgnoredUnsafeClosure() = #externalMacro(module: "EquatableMacros", type: "EquatableIgnoredUnsafeClosureMacro")

// The `_EquatableCheck` peer macro is an implementation detail of `@Equatable`.
//
// `@Equatable` cannot know whether a property's type conforms to `Equatable`, because macros only
// see syntax. Instead, it attaches `@_EquatableCheck` to each automatically compared stored property, passing the
// initializer, or `_$value(of: PropertyType.self)` when the type is explicit, as the macro argument. Macro
// arguments are type-checked, so the compiler selects one of the overloads below:
//
// - `Equatable` types, classes, metatypes, `Void`, and tuples of up to six `Equatable` elements resolve to
//   `EquatableCheckPassMacro`, which expands to nothing.
// - anything else resolves to `EquatableCheckFailMacro`, which emits an error on the property itself
//   instead of somewhere inside the generated `==`.
//
// Classes that don't conform to `Equatable` are accepted because the generated `==` compares them by
// identity (see `_$isEqual`). Metatypes are compared by identity too.
//
// The check takes a value rather than a metatype because tuple labels and protocol metatypes convert implicitly
// only as values: `(x: Int, y: Int)` converts to `(Int, Int)`, but `(x: Int, y: Int).Type` doesn't convert to
// `(Int, Int).Type`. This matters for type aliases, which the macro can't see through.

@attached(peer)
public macro _EquatableCheck<T: Equatable>(value: T) =
    #externalMacro(module: "EquatableMacros", type: "EquatableCheckPassMacro")

@attached(peer)
public macro _EquatableCheck<T: AnyObject>(value: T) =
    #externalMacro(module: "EquatableMacros", type: "EquatableCheckPassMacro")

@attached(peer)
public macro _EquatableCheck<T: Equatable & AnyObject>(value: T) =
    #externalMacro(module: "EquatableMacros", type: "EquatableCheckPassMacro")

@attached(peer)
public macro _EquatableCheck<T: AnyObject>(value: T?) =
    #externalMacro(module: "EquatableMacros", type: "EquatableCheckPassMacro")

@attached(peer)
public macro _EquatableCheck<T: Equatable & AnyObject>(value: T?) =
    #externalMacro(module: "EquatableMacros", type: "EquatableCheckPassMacro")

@attached(peer)
public macro _EquatableCheck(value: Any.Type) =
    #externalMacro(module: "EquatableMacros", type: "EquatableCheckPassMacro")

@attached(peer)
public macro _EquatableCheck(value: Any.Type?) =
    #externalMacro(module: "EquatableMacros", type: "EquatableCheckPassMacro")

@attached(peer)
public macro _EquatableCheck(value: Void) =
    #externalMacro(module: "EquatableMacros", type: "EquatableCheckPassMacro")

// swiftlint:disable large_tuple

@attached(peer)
public macro _EquatableCheck<A: Equatable, B: Equatable>(value: (A, B)) =
    #externalMacro(module: "EquatableMacros", type: "EquatableCheckPassMacro")

@attached(peer)
public macro _EquatableCheck<A: Equatable, B: Equatable, C: Equatable>(value: (A, B, C)) =
    #externalMacro(module: "EquatableMacros", type: "EquatableCheckPassMacro")

@attached(peer)
public macro _EquatableCheck<A: Equatable, B: Equatable, C: Equatable, D: Equatable>(value: (A, B, C, D)) =
    #externalMacro(module: "EquatableMacros", type: "EquatableCheckPassMacro")

@attached(peer)
public macro _EquatableCheck<A: Equatable, B: Equatable, C: Equatable, D: Equatable, E: Equatable>(
    value: (A, B, C, D, E)
) =
    #externalMacro(module: "EquatableMacros", type: "EquatableCheckPassMacro")

@attached(peer)
public macro _EquatableCheck<A: Equatable, B: Equatable, C: Equatable, D: Equatable, E: Equatable, F: Equatable>(
    value: (A, B, C, D, E, F)
) =
    #externalMacro(module: "EquatableMacros", type: "EquatableCheckPassMacro")

// swiftlint:enable large_tuple

@attached(peer)
public macro _EquatableCheck<T>(value: T) =
    #externalMacro(module: "EquatableMacros", type: "EquatableCheckFailMacro")
