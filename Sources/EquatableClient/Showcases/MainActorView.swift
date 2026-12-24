import Equatable
#if canImport(SwiftUI)
    import SwiftUI

    #if swift(>=6.2)
        @Equatable(isolation: .main)
        @MainActor
        struct MainActorView: View {
            let integer: Int = 23
            let string: String = "Hello"

            var body: some View {
                Text("MainActorView a: \(integer) b: \(string)")
            }
        }
    #endif
#endif
