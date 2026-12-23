import Equatable

@Equatable
struct Action {
    let name: String
    @EquatableIgnoredUnsafeClosure let closure: (() -> Void)?
}

#if canImport(SwiftUI)
    import SwiftUI

    struct MyView: View {
        let int: Int

        var body: some View {
            Text("MyView with int: \(int)")
        }
    }

    @Equatable
    struct ContentBuilder<Content: View> {
        let name: String
        @EquatableIgnoredUnsafeClosure let closure: (() -> Content)?
    }

    @Equatable
    struct BandView: View {
        @EquatableIgnoredUnsafeClosure let onTap: () -> Void
        let name: String

        var body: some View {
            Text(name)
                .onTapGesture {
                    onTap()
                }
        }
    }
#endif
