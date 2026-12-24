import Equatable
#if canImport(SwiftUI)
    import Observation
    import SwiftUI

    struct CustomType: Equatable {
        let name: String
        let lastName: String
        let id: UUID
    }

    class ClassType {}

    extension ClassType: Equatable {
        static func == (lhs: ClassType, rhs: ClassType) -> Bool {
            lhs === rhs
        }
    }

    @Equatable
    struct ContentView: View {
        @State private var count = 0
        let customType: CustomType
        let name: String
        let color: Color
        let id: String
        let hour: Int = 21
        @EquatableIgnored let classType: ClassType
        @EquatableIgnoredUnsafeClosure let onTapOptional: (() -> Void)?
        @EquatableIgnoredUnsafeClosure let onTap: () -> Void

        var body: some View {
            VStack {
                Text("Hello!")
                    .foregroundColor(color)
                    .onTapGesture {
                        onTapOptional?()
                    }
            }
        }
    }

    @available(iOS 17.0, macOS 14.0, watchOS 10, tvOS 17, visionOS 1, *)
    @Observable
    final class TitleDataModel {}

    @available(iOS 17.0, macOS 14.0, watchOS 10, tvOS 17, visionOS 1, *)
    @Equatable
    struct TitleView: View {
        @State var dataModel = TitleDataModel()
        @Environment(\.colorScheme)
        var colorScheme
        let title: String

        var body: some View {
            Text(title)
        }
    }

    final class ProfileViewModel: ObservableObject {}

    @available(iOS 14.0, macOS 11.0, tvOS 14.0, watchOS 7.0, *)
    @Equatable
    struct ProfileView: View {
        var username: String // Will be compared
        @State private var isLoading = false // Automatically skipped
        @ObservedObject var viewModel: ProfileViewModel // Automatically skipped
        @EquatableIgnored var cachedValue: String? // This property will be excluded
        @EquatableIgnoredUnsafeClosure var onTap: () -> Void // This closure is safe and will be ignored in comparison
        let id: UUID // will be compared first for shortcircuiting equality checks
        var body: some View {
            VStack {
                Text(username)
                if isLoading {
                    ProgressView()
                }
            }
        }
    }
#endif
