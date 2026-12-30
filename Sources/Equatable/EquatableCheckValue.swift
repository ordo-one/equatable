// `unavailable_function` is suppressed because marking this function unavailable would stop the macro arguments
// that call it from type-checking.

/// Stands in for a value of a property's declared type in the argument of `@_EquatableCheck`.
/// Macro arguments are type-checked but never evaluated, so this is never called.
public func _$value<T>(of _: T.Type) -> T { // swiftlint:disable:this unavailable_function
    fatalError("Only used to type-check the argument of @_EquatableCheck")
}
