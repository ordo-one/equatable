// swiftlint:disable all
@testable import EquatableMacros
import SwiftSyntax
import SwiftSyntaxBuilder
import SwiftSyntaxMacroExpansion
import SwiftSyntaxMacrosGenericTestSupport
import Testing

extension Issue {
    @discardableResult static func record(_ failure: TestFailureSpec) -> Self {
        record(
            Comment(rawValue: failure.message),
            sourceLocation: SourceLocation(
                fileID: failure.location.fileID,
                filePath: failure.location.filePath,
                line: failure.location.line,
                column: failure.location.column
            )
        )
    }
}

let macroSpecs = [
    "Equatable": MacroSpec(type: EquatableMacro.self, conformances: ["Equatable", "Hashable"]),
    "EquatableIgnored": MacroSpec(type: EquatableIgnoredMacro.self),
    "EquatableIgnoredUnsafeClosure": MacroSpec(type: EquatableIgnoredUnsafeClosureMacro.self),
]

// The compiler picks `EquatableCheckPassMacro` or `EquatableCheckFailMacro` by overload resolution on the
// `@_EquatableCheck` argument. The test harness can't do that, so each expansion is tested on its own.
let passCheckMacroSpecs = ["_EquatableCheck": MacroSpec(type: EquatableCheckPassMacro.self)]
let failCheckMacroSpecs = ["_EquatableCheck": MacroSpec(type: EquatableCheckFailMacro.self)]

func failureHander(_ failure: TestFailureSpec) {
    Issue.record(failure)
}

extension String {
    /// Compilers before 6.3 don't get `@_EquatableCheck` when `@Equatable` has arguments,
    /// see `EquatableMacro.canAttachCheck(from:)`. The plugin under test is built by the same compiler.
    func expectedExpansion(macroHasArguments: Bool) -> String {
        #if compiler(>=6.3)
            return self
        #else
            guard macroHasArguments else { return self }
            return split(separator: "\n", omittingEmptySubsequences: false)
                .filter { !$0.contains("@_EquatableCheck(") }
                .joined(separator: "\n")
        #endif
    }
}

@Suite
struct EquatableMacroTests {
    enum Isolation {
        case nonisolated
        case isolated
        case main
    }

#if swift(>=6.2)
    static let testArguments: [Isolation] = [
        .nonisolated,
        .isolated,
        .main
    ]
#else
    static let testArguments: [Isolation] = [
        .nonisolated,
        .isolated
    ]
#endif

    static func equatableMacro(for isolation: Isolation) -> String {
        switch isolation {
        case .nonisolated:
            return "@Equatable"
        case .isolated:
            return "@Equatable(isolation: .isolated)"
        case .main:
            return "@Equatable(isolation: .main)"
        }
    }

    @Test(arguments: testArguments)
    func idIsComparedFirst(isolation: Isolation) async throws {
        let macro = EquatableMacroTests.equatableMacro(for: isolation)
        let generatedConformance = switch isolation {
        case .nonisolated:
            """
            extension Person: Equatable {
                nonisolated public static func == (lhs: Self, rhs: Self) -> Bool {
                    _$isEqual(lhs.id, rhs.id) && _$isEqual(lhs.name, rhs.name) && _$isEqual(lhs.lastName, rhs.lastName) && _$isEqual(lhs.random, rhs.random)
                }
            }
            """
        case .isolated:
            """
            extension Person: Equatable {
                public static func == (lhs: Self, rhs: Self) -> Bool {
                    _$isEqual(lhs.id, rhs.id) && _$isEqual(lhs.name, rhs.name) && _$isEqual(lhs.lastName, rhs.lastName) && _$isEqual(lhs.random, rhs.random)
                }
            }
            """
        case .main:
            """
            extension Person: @MainActor Equatable {
                public static func == (lhs: Self, rhs: Self) -> Bool {
                    _$isEqual(lhs.id, rhs.id) && _$isEqual(lhs.name, rhs.name) && _$isEqual(lhs.lastName, rhs.lastName) && _$isEqual(lhs.random, rhs.random)
                }
            }
            """
        }
        assertMacroExpansion(
            """
            \(macro)
            struct Person {
                let name: String
                let lastName: String
                let random: String
                let id: UUID
            }
            """,
            expandedSource:
            """
            struct Person {
                @_EquatableCheck(value: _$value(of: String.self))
                let name: String
                @_EquatableCheck(value: _$value(of: String.self))
                let lastName: String
                @_EquatableCheck(value: _$value(of: String.self))
                let random: String
                @_EquatableCheck(value: _$value(of: UUID.self))
                let id: UUID
            }

            \(generatedConformance)
            """.expectedExpansion(macroHasArguments: isolation != .nonisolated),
            macroSpecs: macroSpecs,
            failureHandler: failureHander
        )
    }

    @Test(arguments: testArguments)
    func basicTypesComparedBeforeComplex(isolation: Isolation) async throws {
        let macro = EquatableMacroTests.equatableMacro(for: isolation)
        let generatedConformance = switch isolation {
        case .nonisolated:
            """
            extension A: Equatable {
                nonisolated public static func == (lhs: Self, rhs: Self) -> Bool {
                    _$isEqual(lhs.basicInt, rhs.basicInt) && _$isEqual(lhs.basicString, rhs.basicString) && _$isEqual(lhs.array, rhs.array) && _$isEqual(lhs.nestedType, rhs.nestedType)
                }
            }
            """
        case .isolated:
            """
            extension A: Equatable {
                public static func == (lhs: Self, rhs: Self) -> Bool {
                    _$isEqual(lhs.basicInt, rhs.basicInt) && _$isEqual(lhs.basicString, rhs.basicString) && _$isEqual(lhs.array, rhs.array) && _$isEqual(lhs.nestedType, rhs.nestedType)
                }
            }
            """
        case .main:
            """
            extension A: @MainActor Equatable {
                public static func == (lhs: Self, rhs: Self) -> Bool {
                    _$isEqual(lhs.basicInt, rhs.basicInt) && _$isEqual(lhs.basicString, rhs.basicString) && _$isEqual(lhs.array, rhs.array) && _$isEqual(lhs.nestedType, rhs.nestedType)
                }
            }
            """
        }
        assertMacroExpansion(
            """
            struct NestedType: Equatable {
                let nestedInt: Int
            }
            \(macro)
            struct A {
                let nestedType: NestedType
                let array: [Int]
                let basicInt: Int
                let basicString: String
            }
            """,
            expandedSource:
            """
            struct NestedType: Equatable {
                let nestedInt: Int
            }
            struct A {
                @_EquatableCheck(value: _$value(of: NestedType.self))
                let nestedType: NestedType
                @_EquatableCheck(value: _$value(of: [Int].self))
                let array: [Int]
                @_EquatableCheck(value: _$value(of: Int.self))
                let basicInt: Int
                @_EquatableCheck(value: _$value(of: String.self))
                let basicString: String
            }

            \(generatedConformance)
            """.expectedExpansion(macroHasArguments: isolation != .nonisolated),
            macroSpecs: macroSpecs,
            failureHandler: failureHander
        )
    }

    @Test(arguments: testArguments)
    func swiftUIWrappedPropertiesSkipped(isolation: Isolation) async throws {
        let macro = EquatableMacroTests.equatableMacro(for: isolation)
        let generatedConformance = switch isolation {
        case .nonisolated:
            """
            extension TitleView: Equatable {
                nonisolated public static func == (lhs: Self, rhs: Self) -> Bool {
                    _$isEqual(lhs.title, rhs.title)
                }
            }
            """
        case .isolated:
            """
            extension TitleView: Equatable {
                public static func == (lhs: Self, rhs: Self) -> Bool {
                    _$isEqual(lhs.title, rhs.title)
                }
            }
            """
        case .main:
            """
            extension TitleView: @MainActor Equatable {
                public static func == (lhs: Self, rhs: Self) -> Bool {
                    _$isEqual(lhs.title, rhs.title)
                }
            }
            """
        }
        assertMacroExpansion(
            """
            \(macro)
            struct TitleView: View {
                @AccessibilityFocusState var accessibilityFocusState: Bool
                @AppStorage("title") var appTitle: String = "App Title"
                @Bindable var bindable = VM()
                @Environment(\\.colorScheme) var colorScheme
                @EnvironmentObject(VM.self) var environmentObject
                @FetchRequest(sortDescriptors: [SortDescriptor(\\.time, order: .reverse)]) var quakes: FetchedResults<Quake>
                @FocusState var isFocused: Bool
                @FocusedObject var focusedObject = FocusModel()
                @FocusedValue(\\.focusedValue) var focusedValue
                @GestureState private var isDetectingLongPress = false
                @NSApplicationDelegateAdaptor private var appDelegate: MyAppDelegate
                @Namespace var namespace
                @ObservedObject var anotherViewModel = AnotherViewModel()
                @PhysicalMetric(from: .meters) var twoAndAHalfMeters = 2.5
                @ScaledMetric(relativeTo: .body) var scaledPadding: CGFloat = 10
                @SceneStorage("title") var title: String = "Default Title"
                @SectionedFetchRequest<String, Quake>(sectionIdentifier: \\.day, sortDescriptors: [SortDescriptor(\\.time, order: .reverse)]) var quakes: SectionedFetchResults<String, Quake>
                @State var dataModel = TitleDataModel()
                @StateObject private var viewModel = TitleViewModel()
                @UIApplicationDelegateAdaptor private var appDelegate: MyAppDelegate
                @WKApplicationDelegateAdaptor var wkApplicationDelegateAdaptor: MyAppDelegate
                @WKExtensionDelegateAdaptor private var extensionDelegate: MyExtensionDelegate
                static let staticInt: Int = 42
                let title: String

                var body: some View {
                    Text(title)
                }
            }
            """,
            expandedSource:
            """
            struct TitleView: View {
                @AccessibilityFocusState var accessibilityFocusState: Bool
                @AppStorage("title") var appTitle: String = "App Title"
                @Bindable var bindable = VM()
                @Environment(\\.colorScheme) var colorScheme
                @EnvironmentObject(VM.self) var environmentObject
                @FetchRequest(sortDescriptors: [SortDescriptor(\\.time, order: .reverse)]) var quakes: FetchedResults<Quake>
                @FocusState var isFocused: Bool
                @FocusedObject var focusedObject = FocusModel()
                @FocusedValue(\\.focusedValue) var focusedValue
                @GestureState private var isDetectingLongPress = false
                @NSApplicationDelegateAdaptor private var appDelegate: MyAppDelegate
                @Namespace var namespace
                @ObservedObject var anotherViewModel = AnotherViewModel()
                @PhysicalMetric(from: .meters) var twoAndAHalfMeters = 2.5
                @ScaledMetric(relativeTo: .body) var scaledPadding: CGFloat = 10
                @SceneStorage("title") var title: String = "Default Title"
                @SectionedFetchRequest<String, Quake>(sectionIdentifier: \\.day, sortDescriptors: [SortDescriptor(\\.time, order: .reverse)]) var quakes: SectionedFetchResults<String, Quake>
                @State var dataModel = TitleDataModel()
                @StateObject private var viewModel = TitleViewModel()
                @UIApplicationDelegateAdaptor private var appDelegate: MyAppDelegate
                @WKApplicationDelegateAdaptor var wkApplicationDelegateAdaptor: MyAppDelegate
                @WKExtensionDelegateAdaptor private var extensionDelegate: MyExtensionDelegate
                static let staticInt: Int = 42
                @_EquatableCheck(value: _$value(of: String.self))
                let title: String

                var body: some View {
                    Text(title)
                }
            }

            \(generatedConformance)
            """.expectedExpansion(macroHasArguments: isolation != .nonisolated),
            macroSpecs: macroSpecs,
            failureHandler: failureHander
        )
    }

    @Test(arguments: testArguments)
    func memberSwiftUIWrappedPropertiesSkipped(isolation: Isolation) async throws {
        let macro = EquatableMacroTests.equatableMacro(for: isolation)
        let generatedConformance = switch isolation {
        case .nonisolated:
            """
            extension TitleView: Equatable {
                nonisolated public static func == (lhs: Self, rhs: Self) -> Bool {
                    _$isEqual(lhs.title, rhs.title)
                }
            }
            """
        case .isolated:
            """
            extension TitleView: Equatable {
                public static func == (lhs: Self, rhs: Self) -> Bool {
                    _$isEqual(lhs.title, rhs.title)
                }
            }
            """
        case .main:
            """
            extension TitleView: @MainActor Equatable {
                public static func == (lhs: Self, rhs: Self) -> Bool {
                    _$isEqual(lhs.title, rhs.title)
                }
            }
            """
        }
        assertMacroExpansion(
            """
            \(macro)
            struct TitleView: View {
                @SwiftUI.AccessibilityFocusState var accessibilityFocusState: Bool
                @SwiftUI.AppStorage("title") var appTitle: String = "App Title"
                @SwiftUI.Bindable var bindable = VM()
                @SwiftUI.Environment(\\.colorScheme) var colorScheme
                @SwiftUI.EnvironmentObject(VM.self) var environmentObject
                @SwiftUI.FetchRequest(sortDescriptors: [SortDescriptor(\\.time, order: .reverse)]) var quakes: FetchedResults<Quake>
                @SwiftUI.FocusState var isFocused: Bool
                @SwiftUI.FocusedObject var focusedObject = FocusModel()
                @SwiftUI.FocusedValue(\\.focusedValue) var focusedValue 
                @SwiftUI.GestureState private var isDetectingLongPress = false            
                @SwiftUI.NSApplicationDelegateAdaptor private var appDelegate: MyAppDelegate
                @SwiftUI.Namespace var namespace
                @SwiftUI.ObservedObject var anotherViewModel = AnotherViewModel()
                @SwiftUI.PhysicalMetric(from: .meters) var twoAndAHalfMeters = 2.5
                @SwiftUI.ScaledMetric(relativeTo: .body) var scaledPadding: CGFloat = 10
                @SwiftUI.SceneStorage("title") var title: String = "Default Title"
                @SwiftUI.SectionedFetchRequest<String, Quake>(sectionIdentifier: \\.day, sortDescriptors: [SortDescriptor(\\.time, order: .reverse)]) var quakes: SectionedFetchResults<String, Quake>
                @SwiftUI.State var dataModel = TitleDataModel()
                @SwiftUI.StateObject private var viewModel = TitleViewModel()
                @SwiftUI.UIApplicationDelegateAdaptor private var appDelegate: MyAppDelegate
                @SwiftUI.WKApplicationDelegateAdaptor var wkApplicationDelegateAdaptor: MyAppDelegate
                @SwiftUI.WKExtensionDelegateAdaptor private var extensionDelegate: MyExtensionDelegate
                static let staticInt: Int = 42
                let title: String

                var body: some View {
                    Text(title)
                }
            }
            """,
            expandedSource:
            """
            struct TitleView: View {
                @SwiftUI.AccessibilityFocusState var accessibilityFocusState: Bool
                @SwiftUI.AppStorage("title") var appTitle: String = "App Title"
                @SwiftUI.Bindable var bindable = VM()
                @SwiftUI.Environment(\\.colorScheme) var colorScheme
                @SwiftUI.EnvironmentObject(VM.self) var environmentObject
                @SwiftUI.FetchRequest(sortDescriptors: [SortDescriptor(\\.time, order: .reverse)]) var quakes: FetchedResults<Quake>
                @SwiftUI.FocusState var isFocused: Bool
                @SwiftUI.FocusedObject var focusedObject = FocusModel()
                @SwiftUI.FocusedValue(\\.focusedValue) var focusedValue 
                @SwiftUI.GestureState private var isDetectingLongPress = false            
                @SwiftUI.NSApplicationDelegateAdaptor private var appDelegate: MyAppDelegate
                @SwiftUI.Namespace var namespace
                @SwiftUI.ObservedObject var anotherViewModel = AnotherViewModel()
                @SwiftUI.PhysicalMetric(from: .meters) var twoAndAHalfMeters = 2.5
                @SwiftUI.ScaledMetric(relativeTo: .body) var scaledPadding: CGFloat = 10
                @SwiftUI.SceneStorage("title") var title: String = "Default Title"
                @SwiftUI.SectionedFetchRequest<String, Quake>(sectionIdentifier: \\.day, sortDescriptors: [SortDescriptor(\\.time, order: .reverse)]) var quakes: SectionedFetchResults<String, Quake>
                @SwiftUI.State var dataModel = TitleDataModel()
                @SwiftUI.StateObject private var viewModel = TitleViewModel()
                @SwiftUI.UIApplicationDelegateAdaptor private var appDelegate: MyAppDelegate
                @SwiftUI.WKApplicationDelegateAdaptor var wkApplicationDelegateAdaptor: MyAppDelegate
                @SwiftUI.WKExtensionDelegateAdaptor private var extensionDelegate: MyExtensionDelegate
                static let staticInt: Int = 42
                @_EquatableCheck(value: _$value(of: String.self))
                let title: String

                var body: some View {
                    Text(title)
                }
            }

            \(generatedConformance)
            """.expectedExpansion(macroHasArguments: isolation != .nonisolated),
            macroSpecs: macroSpecs,
            failureHandler: failureHander
        )
    }

    @Test
    func qualifiedUnrelatedPropertyWrapperIsStillCompared() {
        assertMacroExpansion(
            """
            @Equatable
            struct Model {
                @Other.State var value: Int
            }
            """,
            expandedSource: """
            struct Model {
                @Other.State
                @_EquatableCheck(value: _$value(of: Int.self)) var value: Int
            }

            extension Model: Equatable {
                nonisolated public static func == (lhs: Self, rhs: Self) -> Bool {
                    _$isEqual(lhs.value, rhs.value)
                }
            }
            """,
            macroSpecs: macroSpecs,
            failureHandler: failureHander
        )
    }

    @Test(arguments: testArguments)
    func markedWithEquatableIgnoredSkipped(isolation: Isolation) async throws {
        let macro = EquatableMacroTests.equatableMacro(for: isolation)
        let generatedConformance = switch isolation {
        case .nonisolated:
            """
            extension BandView: Equatable {
                nonisolated public static func == (lhs: Self, rhs: Self) -> Bool {
                    _$isEqual(lhs.name, rhs.name)
                }
            }
            """
        case .isolated:
            """
            extension BandView: Equatable {
                public static func == (lhs: Self, rhs: Self) -> Bool {
                    _$isEqual(lhs.name, rhs.name)
                }
            }
            """
        case .main:
            """
            extension BandView: @MainActor Equatable {
                public static func == (lhs: Self, rhs: Self) -> Bool {
                    _$isEqual(lhs.name, rhs.name)
                }
            }
            """
        }
        assertMacroExpansion(
            """
            \(macro)
            struct BandView: View {
                @EquatableIgnored let year: Int
                let name: String

                var body: some View {
                    Text(name)
                        .onTapGesture {
                            onTap()
                        }
                }
            }
            """,
            expandedSource:
            """
            struct BandView: View {
                let year: Int
                @_EquatableCheck(value: _$value(of: String.self))
                let name: String

                var body: some View {
                    Text(name)
                        .onTapGesture {
                            onTap()
                        }
                }
            }

            \(generatedConformance)
            """.expectedExpansion(macroHasArguments: isolation != .nonisolated),
            macroSpecs: macroSpecs,
            failureHandler: failureHander
        )
    }

    @Test(arguments: ["EquatableIgnored", "EquatableIgnoredUnsafeClosure"])
    func exclusionMarkersRejectNonProperties(marker: String) {
        assertMacroExpansion(
            """
            @\(marker)
            func action() {}
            """,
            expandedSource: "func action() {}",
            diagnostics: [DiagnosticSpec(
                message: "@\(marker) can only be applied to properties",
                line: 1, column: 1
            )],
            macroSpecs: macroSpecs,
            failureHandler: failureHander
        )
    }

    @Test
    func unsafeClosureMarkerRejectsNonClosureProperties() {
        assertMacroExpansion(
            """
            struct Model {
                @EquatableIgnoredUnsafeClosure var value: Int
            }
            """,
            expandedSource: """
            struct Model {
                var value: Int
            }
            """,
            diagnostics: [DiagnosticSpec(
                message: "@EquatableIgnoredUnsafeClosure can only be applied to closures",
                line: 2, column: 5
            )],
            macroSpecs: macroSpecs,
            failureHandler: failureHander
        )
    }

    @Test
    func equatableIgnoredCannotBeAppliedToClosures() async throws {
        assertMacroExpansion(
            """
            struct CustomView: View {
                @EquatableIgnored var closure: (() -> Void)?
                var name: String

                var body: some View {
                    Text("CustomView")
                }
            }
            """,
            expandedSource:
            """
            struct CustomView: View {
                var closure: (() -> Void)?
                var name: String

                var body: some View {
                    Text("CustomView")
                }
            }
            """,
            diagnostics: [
                DiagnosticSpec(
                    message: "@EquatableIgnored cannot be applied to closures",
                    line: 2,
                    column: 5
                )
            ],
            macroSpecs: macroSpecs,
            failureHandler: failureHander
        )
    }

    @Test
    func equatableIgnoredCannotBeAppliedToMainActorClosures() async throws {
        assertMacroExpansion(
            """
            struct CustomView: View {
                @EquatableIgnored var closure: @MainActor () -> Void
                var name: String

                var body: some View {
                    Text("CustomView")
                }
            }
            """,
            expandedSource:
            """
            struct CustomView: View {
                var closure: @MainActor () -> Void
                var name: String

                var body: some View {
                    Text("CustomView")
                }
            }
            """,
            diagnostics: [
                DiagnosticSpec(
                    message: "@EquatableIgnored cannot be applied to closures",
                    line: 2,
                    column: 5
                )
            ],
            macroSpecs: macroSpecs,
            failureHandler: failureHander
        )
    }

    @Test(arguments: [
        ("@EquatableIgnored var action = {}", true),
        ("@Equatable.EquatableIgnored var action = {}", true),
        ("@EquatableIgnored var action = { (value: Int) in print(value) }", true),
        ("@EquatableIgnored var action = ({ print(1) })", true),
        ("@Equatable.EquatableIgnored var action = (({ print(1) }))", true),
        // The initializer calls the closure, so the property isn't a closure.
        ("@EquatableIgnored var value = { 1 }()", false),
        ("@EquatableIgnored var value = ({ 1 })()", false),
        ("@EquatableIgnored var value = ({ 1 }())", false),
        ("@EquatableIgnored var value = ({ 1 }, 2)", false),
        ("@Equatable.EquatableIgnored var value = { 1 }()", false),
    ])
    func equatableIgnoredCannotBeAppliedToInferredClosures(source: String, isRejected: Bool) throws {
        let property = try #require(DeclSyntax("\(raw: source)").as(VariableDeclSyntax.self))
        let attribute = try #require(property.attributes.first?.as(AttributeSyntax.self))
        let context = BasicMacroExpansionContext()

        let peers = try EquatableIgnoredMacro.expansion(of: attribute, providingPeersOf: property, in: context)

        #expect(peers.isEmpty)
        #expect(context.diagnostics.map(\.message) == (isRejected ? ["@EquatableIgnored cannot be applied to closures"] : []))
        #expect(context.diagnostics.allSatisfy { $0.node.id == attribute.id })
    }

    @Test(arguments: ["EquatableIgnored", "Equatable.EquatableIgnored"], [
        ("Binding", "Binding"),
        ("SwiftUI.Binding", "Binding"),
        ("SwiftUI .Binding", "Binding"),
        ("FocusedBinding(\\.value)", "FocusedBinding"),
        ("SwiftUI.FocusedBinding(\\.value)", "FocusedBinding"),
        ("SwiftUI.State", nil),
        ("Other.Binding", nil),
    ])
    func equatableIgnoredRejectsQualifiedBindings(marker: String, wrapper: (source: String, rejectedName: String?)) throws {
        let source: DeclSyntax = "@\(raw: marker) @\(raw: wrapper.source) var value: Bool"
        let property = try #require(source.as(VariableDeclSyntax.self))
        let attribute = try #require(property.attributes.first?.as(AttributeSyntax.self))
        let context = BasicMacroExpansionContext()

        _ = try EquatableIgnoredMacro.expansion(of: attribute, providingPeersOf: property, in: context)

        #expect(context.diagnostics.map(\.message) == (wrapper.rejectedName.map {
            ["@EquatableIgnored cannot be applied to @\($0) properties"]
        } ?? []))
        #expect(context.diagnostics.allSatisfy { $0.node.id == attribute.id })
    }

    @Test
    func equatableIgnoredAcceptsConditionallyCompiledAttributes() throws {
        let source: DeclSyntax = """
        @EquatableIgnored
        #if DEBUG
        @available(*, deprecated)
        #endif
        var value: Bool
        """
        let property = try #require(source.as(VariableDeclSyntax.self))
        let attribute = try #require(property.attributes.first?.as(AttributeSyntax.self))
        try #require(property.attributes.contains { $0.is(IfConfigDeclSyntax.self) })
        let context = BasicMacroExpansionContext()

        let peers = try EquatableIgnoredMacro.expansion(of: attribute, providingPeersOf: property, in: context)

        #expect(peers.isEmpty)
        #expect(context.diagnostics.isEmpty)
    }

    @Test(arguments: ["EquatableIgnoredUnsafeClosure", "Equatable.EquatableIgnoredUnsafeClosure"], [
        ("1", true),
        ("-1", true),
        ("1.5", true),
        ("true", true),
        (#""text""#, true),
        (#""\(1)""#, true),
        ("[1]", true),
        ("[1: 2]", true),
        ("(1)", true),
        ("({ 1 }, 2)", true),
        ("{}", false),
        ("({})", false),
        // The type of these values isn't visible in the syntax, and each of them may be a closure.
        ("{ { 1 } }()", false),
        ("makeAction()", false),
        ("Actions.default", false),
        ("handler", false),
    ])
    func unsafeClosureMarkerRejectsInferredValuesThatAreNotClosures(
        marker: String,
        initializer: (source: String, isRejected: Bool)
    ) throws {
        let source: DeclSyntax = "@\(raw: marker) var value = \(raw: initializer.source)"
        let property = try #require(source.as(VariableDeclSyntax.self))
        let attribute = try #require(property.attributes.first?.as(AttributeSyntax.self))
        let context = BasicMacroExpansionContext()

        _ = try EquatableIgnoredUnsafeClosureMacro.expansion(of: attribute, providingPeersOf: property, in: context)

        #expect(context.diagnostics.map(\.message) == (initializer.isRejected
                ? ["@EquatableIgnoredUnsafeClosure can only be applied to closures"]
                : []))
        #expect(context.diagnostics.allSatisfy { $0.node.id == attribute.id })
    }

    @Test
    func equatableIgnoredCannotBeAppliedToBindings() async throws {
        assertMacroExpansion(
            """
            @Equatable
            struct CustomView: View {
                @EquatableIgnored @Binding var name: String

                var body: some View {
                    Text("CustomView")
                }
            }
            """,
            expandedSource:
            """
            struct CustomView: View {
                @Binding var name: String

                var body: some View {
                    Text("CustomView")
                }
            }

            extension CustomView: Equatable {
                nonisolated public static func == (lhs: Self, rhs: Self) -> Bool {
                    true
                }
            }
            """,
            diagnostics: [
                DiagnosticSpec(
                    message: "@EquatableIgnored cannot be applied to @Binding properties",
                    line: 3,
                    column: 5
                )
            ],
            macroSpecs: macroSpecs,
            failureHandler: failureHander
        )
    }

    @Test
    func equatableIgnoredCannotBeAppliedToFocusedBindings() async throws {
        assertMacroExpansion(
            """
            @Equatable
            struct CustomView: View {
                @EquatableIgnored @FocusedBinding(\\.focusedBinding) var focusedBinding

                var body: some View {
                    Text("CustomView")
                }
            }
            """,
            expandedSource:
            """
            struct CustomView: View {
                @FocusedBinding(\\.focusedBinding) var focusedBinding

                var body: some View {
                    Text("CustomView")
                }
            }

            extension CustomView: Equatable {
                nonisolated public static func == (lhs: Self, rhs: Self) -> Bool {
                    true
                }
            }
            """,
            diagnostics: [
                DiagnosticSpec(
                    message: "@EquatableIgnored cannot be applied to @FocusedBinding properties",
                    line: 3,
                    column: 5
                )
            ],
            macroSpecs: macroSpecs,
            failureHandler: failureHander
        )
    }

    @Test(arguments: testArguments)
    func arbitaryClosuresNotAllowed(isolation: Isolation) async throws {
        // There is a bug in assertMacro somewhere and it produces the fixit with
        //
        //        @Equatable
        //        struct CustomView: View {
        //            var name: String @EquatableIgnoredUnsafeClosure
        //            let closure: (() -> Void)?
        //
        //            var body: some View {
        //                Text("CustomView")
        //            }
        //        }
        // In reality the fix it works as expected and adds a \n between the @EquatableIgnoredUnsafeClosure and name variable.
        let macro = EquatableMacroTests.equatableMacro(for: isolation)
        let generatedConformance = switch isolation {
        case .nonisolated:
            """
            extension CustomView: Equatable {
                nonisolated public static func == (lhs: Self, rhs: Self) -> Bool {
                    _$isEqual(lhs.name, rhs.name)
                }
            }
            """
        case .isolated:
            """
            extension CustomView: Equatable {
                public static func == (lhs: Self, rhs: Self) -> Bool {
                    _$isEqual(lhs.name, rhs.name)
                }
            }
            """
        case .main:
            """
            extension CustomView: @MainActor Equatable {
                public static func == (lhs: Self, rhs: Self) -> Bool {
                    _$isEqual(lhs.name, rhs.name)
                }
            }
            """
        }
        assertMacroExpansion(
            """
            \(macro)
            struct CustomView: View {
                var name: String
                let closure: (() -> Void)?

                var body: some View {
                    Text("CustomView")
                }
            }
            """,
            expandedSource:
            """
            struct CustomView: View {
                @_EquatableCheck(value: _$value(of: String.self))
                var name: String
                let closure: (() -> Void)?

                var body: some View {
                    Text("CustomView")
                }
            }

            \(generatedConformance)
            """.expectedExpansion(macroHasArguments: isolation != .nonisolated),
            diagnostics: [
                DiagnosticSpec(
                    message: "Arbitary closures are not supported in @Equatable",
                    line: 4,
                    column: 5,
                    fixIts: [
                        FixItSpec(message: "Consider marking the closure with@EquatableIgnoredUnsafeClosure if it doesn't effect the view's body output.")
                    ]
                )
            ],
            macroSpecs: macroSpecs,
            fixedSource:
            """
            \(macro)
            struct CustomView: View {
                var name: String @EquatableIgnoredUnsafeClosure
                let closure: (() -> Void)?

                var body: some View {
                    Text("CustomView")
                }
            }
            """,
            failureHandler: failureHander
        )
    }

    @Test(arguments: testArguments)
    func arbitaryMainActorClosuresNotAllowed(isolation: Isolation) async throws {
        let macro = EquatableMacroTests.equatableMacro(for: isolation)
        let generatedConformance = switch isolation {
        case .nonisolated:
            """
            extension CustomView: Equatable {
                nonisolated public static func == (lhs: Self, rhs: Self) -> Bool {
                    _$isEqual(lhs.name, rhs.name)
                }
            }
            """
        case .isolated:
            """
            extension CustomView: Equatable {
                public static func == (lhs: Self, rhs: Self) -> Bool {
                    _$isEqual(lhs.name, rhs.name)
                }
            }
            """
        case .main:
            """
            extension CustomView: @MainActor Equatable {
                public static func == (lhs: Self, rhs: Self) -> Bool {
                    _$isEqual(lhs.name, rhs.name)
                }
            }
            """
        }
        assertMacroExpansion(
            """
            \(macro)
            struct CustomView: View {
                var name: String
                let closure: (@MainActor () -> Void)?

                var body: some View {
                    Text("CustomView")
                }
            }
            """,
            expandedSource:
            """
            struct CustomView: View {
                @_EquatableCheck(value: _$value(of: String.self))
                var name: String
                let closure: (@MainActor () -> Void)?

                var body: some View {
                    Text("CustomView")
                }
            }

            \(generatedConformance)
            """.expectedExpansion(macroHasArguments: isolation != .nonisolated),
            diagnostics: [
                DiagnosticSpec(
                    message: "Arbitary closures are not supported in @Equatable",
                    line: 4,
                    column: 5,
                    fixIts: [
                        FixItSpec(message: "Consider marking the closure with@EquatableIgnoredUnsafeClosure if it doesn't effect the view's body output.")
                    ]
                )
            ],
            macroSpecs: macroSpecs,
            failureHandler: failureHander
        )
    }

    @Test(arguments: testArguments)
    func closuresMarkedWithEquatableIgnoredUnsafeClosure(isolation: Isolation) async throws {
        let macro = EquatableMacroTests.equatableMacro(for: isolation)
        let generatedConformance = switch isolation {
        case .nonisolated:
            """
            extension CustomView: Equatable {
                nonisolated public static func == (lhs: Self, rhs: Self) -> Bool {
                    _$isEqual(lhs.name, rhs.name)
                }
            }
            """
        case .isolated:
            """
            extension CustomView: Equatable {
                public static func == (lhs: Self, rhs: Self) -> Bool {
                    _$isEqual(lhs.name, rhs.name)
                }
            }
            """
        case .main:
            """
            extension CustomView: @MainActor Equatable {
                public static func == (lhs: Self, rhs: Self) -> Bool {
                    _$isEqual(lhs.name, rhs.name)
                }
            }
            """
        }
        assertMacroExpansion(
            """
            \(macro)
            struct CustomView: View {
                @EquatableIgnoredUnsafeClosure let closure: (() -> Void)?
                var name: String

                var body: some View {
                    Text("CustomView")
                }
            }
            """,
            expandedSource:
            """
            struct CustomView: View {
                let closure: (() -> Void)?
                @_EquatableCheck(value: _$value(of: String.self))
                var name: String

                var body: some View {
                    Text("CustomView")
                }
            }

            \(generatedConformance)
            """.expectedExpansion(macroHasArguments: isolation != .nonisolated),
            macroSpecs: macroSpecs,
            failureHandler: failureHander
        )
    }

    @Test(arguments: testArguments)
    func mainActorClosuresMarkedWithEquatableIgnoredUnsafeClosure(isolation: Isolation) async throws {
        let macro = EquatableMacroTests.equatableMacro(for: isolation)
        let generatedConformance = switch isolation {
        case .nonisolated:
            """
            extension CustomView: Equatable {
                nonisolated public static func == (lhs: Self, rhs: Self) -> Bool {
                    _$isEqual(lhs.name, rhs.name)
                }
            }
            """
        case .isolated:
            """
            extension CustomView: Equatable {
                public static func == (lhs: Self, rhs: Self) -> Bool {
                    _$isEqual(lhs.name, rhs.name)
                }
            }
            """
        case .main:
            """
            extension CustomView: @MainActor Equatable {
                public static func == (lhs: Self, rhs: Self) -> Bool {
                    _$isEqual(lhs.name, rhs.name)
                }
            }
            """
        }
        assertMacroExpansion(
            """
            \(macro)
            struct CustomView: View {
                @EquatableIgnoredUnsafeClosure let closure: (@MainActor () -> Void)?
                var name: String

                var body: some View {
                    Text("CustomView")
                }
            }
            """,
            expandedSource:
            """
            struct CustomView: View {
                let closure: (@MainActor () -> Void)?
                @_EquatableCheck(value: _$value(of: String.self))
                var name: String

                var body: some View {
                    Text("CustomView")
                }
            }

            \(generatedConformance)
            """.expectedExpansion(macroHasArguments: isolation != .nonisolated),
            macroSpecs: macroSpecs,
            failureHandler: failureHander
        )
    }

    @Test(arguments: testArguments)
    func noEquatableProperties(isolation: Isolation) async throws {
        let macro = EquatableMacroTests.equatableMacro(for: isolation)
        let generatedConformance = switch isolation {
        case .nonisolated:
            """
            extension NoProperties: Equatable {
                nonisolated public static func == (lhs: Self, rhs: Self) -> Bool {
                    true
                }
            }
            """
        case .isolated:
            """
            extension NoProperties: Equatable {
                public static func == (lhs: Self, rhs: Self) -> Bool {
                    true
                }
            }
            """
        case .main:
            """
            extension NoProperties: @MainActor Equatable {
                public static func == (lhs: Self, rhs: Self) -> Bool {
                    true
                }
            }
            """
        }
        assertMacroExpansion(
            """
            \(macro)
            struct NoProperties: View {
                @EquatableIgnoredUnsafeClosure let onTap: () -> Void

                var body: some View {
                    Text("")
                }
            }
            """,
            expandedSource:
            """
            struct NoProperties: View {
                let onTap: () -> Void

                var body: some View {
                    Text("")
                }
            }

            \(generatedConformance)
            """.expectedExpansion(macroHasArguments: isolation != .nonisolated),
            macroSpecs: macroSpecs,
            failureHandler: failureHander
        )
    }

    @Test(arguments: testArguments)
    func noEquatablePropertiesConformingToHashable(isolation: Isolation) async throws {
        let macro = EquatableMacroTests.equatableMacro(for: isolation)
        let generatedConformances = switch isolation {
        case .nonisolated:
            """
            extension NoProperties: Equatable {
                nonisolated public static func == (lhs: Self, rhs: Self) -> Bool {
                    true
                }
            }

            extension NoProperties {
                nonisolated public func hash(into hasher: inout Hasher) {
                }
            }
            """
        case .isolated:
            """
            extension NoProperties: Equatable {
                public static func == (lhs: Self, rhs: Self) -> Bool {
                    true
                }
            }

            extension NoProperties {
                public func hash(into hasher: inout Hasher) {
                }
            }
            """
        case .main:
            """
            extension NoProperties: @MainActor Equatable {
                public static func == (lhs: Self, rhs: Self) -> Bool {
                    true
                }
            }

            extension NoProperties {
                public func hash(into hasher: inout Hasher) {
                }
            }
            """
        }
        assertMacroExpansion(
            """
            \(macro)
            struct NoProperties: View, Hashable {
                @EquatableIgnoredUnsafeClosure let onTap: () -> Void

                var body: some View {
                    Text("")
                }
            }
            """,
            expandedSource:
            """
            struct NoProperties: View, Hashable {
                let onTap: () -> Void

                var body: some View {
                    Text("")
                }
            }

            \(generatedConformances)
            """.expectedExpansion(macroHasArguments: isolation != .nonisolated),
            macroSpecs: macroSpecs,
            failureHandler: failureHander
        )
    }

    @Test(arguments: testArguments)
    func equatableMacro(isolation: Isolation) async throws {
        let macro = EquatableMacroTests.equatableMacro(for: isolation)
        let generatedConformance = switch isolation {
        case .nonisolated:
            """
            extension ContentView: Equatable {
                nonisolated public static func == (lhs: Self, rhs: Self) -> Bool {
                    _$isEqual(lhs.id, rhs.id) && _$isEqual(lhs.hour, rhs.hour) && _$isEqual(lhs.name, rhs.name) && _$isEqual(lhs.customType, rhs.customType) && _$isEqual(lhs.color, rhs.color)
                }
            }
            """
        case .isolated:
            """
            extension ContentView: Equatable {
                public static func == (lhs: Self, rhs: Self) -> Bool {
                    _$isEqual(lhs.id, rhs.id) && _$isEqual(lhs.hour, rhs.hour) && _$isEqual(lhs.name, rhs.name) && _$isEqual(lhs.customType, rhs.customType) && _$isEqual(lhs.color, rhs.color)
                }
            }
            """
        case .main:
            """
            extension ContentView: @MainActor Equatable {
                public static func == (lhs: Self, rhs: Self) -> Bool {
                    _$isEqual(lhs.id, rhs.id) && _$isEqual(lhs.hour, rhs.hour) && _$isEqual(lhs.name, rhs.name) && _$isEqual(lhs.customType, rhs.customType) && _$isEqual(lhs.color, rhs.color)
                }
            }
            """
        }
        assertMacroExpansion(
            """
            struct CustomType: Equatable {
                let name: String
                let lastName: String
                let id: UUID
            }

            class ClassType {}

            extension ClassType: Equatable {
                static func == (lhs: Self, rhs: Self) -> Bool {
                    lhs === rhs
                }
            }

            \(macro)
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
            """,
            expandedSource:
            """
            struct CustomType: Equatable {
                let name: String
                let lastName: String
                let id: UUID
            }

            class ClassType {}

            extension ClassType: Equatable {
                static func == (lhs: Self, rhs: Self) -> Bool {
                    lhs === rhs
                }
            }
            struct ContentView: View {
                @State private var count = 0
                @_EquatableCheck(value: _$value(of: CustomType.self))
                let customType: CustomType
                @_EquatableCheck(value: _$value(of: String.self))
                let name: String
                @_EquatableCheck(value: _$value(of: Color.self))
                let color: Color
                @_EquatableCheck(value: _$value(of: String.self))
                let id: String
                @_EquatableCheck(value: _$value(of: Int.self))
                let hour: Int = 21
                let classType: ClassType
                let onTapOptional: (() -> Void)?
                let onTap: () -> Void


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

            \(generatedConformance)
            """.expectedExpansion(macroHasArguments: isolation != .nonisolated),
            macroSpecs: macroSpecs,
            failureHandler: failureHander
        )
    }

    @Test
    func cannotBeAppliedToNonStruct() async throws {
        assertMacroExpansion(
            """
            @Equatable
            class NotAStruct {
                let name: String
            }
            """,
            expandedSource:
            """
            class NotAStruct {
                let name: String
            }
            """,
            diagnostics: [
                DiagnosticSpec(
                    message: "@Equatable can only be applied to structs",
                    line: 1,
                    column: 1
                )
            ],
            macroSpecs: macroSpecs,
            failureHandler: failureHander
        )
    }

    @Test(arguments: testArguments)
    func arrayProperties(isolation: Isolation) async throws {
        let macro = EquatableMacroTests.equatableMacro(for: isolation)
        let generatedConformance = switch isolation {
        case .nonisolated:
            """
            extension Person: Equatable {
                nonisolated public static func == (lhs: Self, rhs: Self) -> Bool {
                    _$isEqual(lhs.name, rhs.name) && _$isEqual(lhs.first, rhs.first) && _$isEqual(lhs.second, rhs.second) && _$isEqual(lhs.third, rhs.third) && _$isEqual(lhs.nestedType, rhs.nestedType)
                }
            }
            """
        case .isolated:
            """
            extension Person: Equatable {
                public static func == (lhs: Self, rhs: Self) -> Bool {
                    _$isEqual(lhs.name, rhs.name) && _$isEqual(lhs.first, rhs.first) && _$isEqual(lhs.second, rhs.second) && _$isEqual(lhs.third, rhs.third) && _$isEqual(lhs.nestedType, rhs.nestedType)
                }
            }
            """
        case .main:
            """
            extension Person: @MainActor Equatable {
                public static func == (lhs: Self, rhs: Self) -> Bool {
                    _$isEqual(lhs.name, rhs.name) && _$isEqual(lhs.first, rhs.first) && _$isEqual(lhs.second, rhs.second) && _$isEqual(lhs.third, rhs.third) && _$isEqual(lhs.nestedType, rhs.nestedType)
                }
            }
            """
        }
        assertMacroExpansion(
            """
            \(macro)
            struct Person {
                struct NestedType: Equatable {
                    let nestedInt: Int
                }
                let name: String
                let first: [Int]
                let second: Array<Int>
                let third: Swift.Array<Int>
                let nestedType: NestedType
            }
            """,
            expandedSource:
            """
            struct Person {
                struct NestedType: Equatable {
                    let nestedInt: Int
                }
                @_EquatableCheck(value: _$value(of: String.self))
                let name: String
                @_EquatableCheck(value: _$value(of: [Int].self))
                let first: [Int]
                @_EquatableCheck(value: _$value(of: Array<Int>.self))
                let second: Array<Int>
                @_EquatableCheck(value: _$value(of: Swift.Array<Int>.self))
                let third: Swift.Array<Int>
                @_EquatableCheck(value: _$value(of: NestedType.self))
                let nestedType: NestedType
            }

            \(generatedConformance)
            """.expectedExpansion(macroHasArguments: isolation != .nonisolated),
            macroSpecs: macroSpecs,
            failureHandler: failureHander
        )
    }

    @Test(arguments: testArguments)
    func dictionaryProperties(isolation: Isolation) async throws {
        let macro = EquatableMacroTests.equatableMacro(for: isolation)
        let generatedConformance = switch isolation {
        case .nonisolated:
            """
            extension Person: Equatable {
                nonisolated public static func == (lhs: Self, rhs: Self) -> Bool {
                    _$isEqual(lhs.name, rhs.name) && _$isEqual(lhs.first, rhs.first) && _$isEqual(lhs.second, rhs.second) && _$isEqual(lhs.third, rhs.third) && _$isEqual(lhs.nestedType, rhs.nestedType)
                }
            }
            """
        case .isolated:
            """
            extension Person: Equatable {
                public static func == (lhs: Self, rhs: Self) -> Bool {
                    _$isEqual(lhs.name, rhs.name) && _$isEqual(lhs.first, rhs.first) && _$isEqual(lhs.second, rhs.second) && _$isEqual(lhs.third, rhs.third) && _$isEqual(lhs.nestedType, rhs.nestedType)
                }
            }
            """
        case .main:
            """
            extension Person: @MainActor Equatable {
                public static func == (lhs: Self, rhs: Self) -> Bool {
                    _$isEqual(lhs.name, rhs.name) && _$isEqual(lhs.first, rhs.first) && _$isEqual(lhs.second, rhs.second) && _$isEqual(lhs.third, rhs.third) && _$isEqual(lhs.nestedType, rhs.nestedType)
                }
            }
            """
        }
        assertMacroExpansion(
            """
            \(macro)
            struct Person {
                struct NestedType: Equatable {
                    let nestedInt: Int
                }
                let name: String
                let first: [Int:Int]
                let second: Dictionary<Int, Int>
                let third: Swift.Dictionary<Int, Int>
                let nestedType: NestedType
            }
            """,
            expandedSource:
            """
            struct Person {
                struct NestedType: Equatable {
                    let nestedInt: Int
                }
                @_EquatableCheck(value: _$value(of: String.self))
                let name: String
                @_EquatableCheck(value: _$value(of: [Int: Int].self))
                let first: [Int:Int]
                @_EquatableCheck(value: _$value(of: Dictionary<Int, Int>.self))
                let second: Dictionary<Int, Int>
                @_EquatableCheck(value: _$value(of: Swift.Dictionary<Int, Int>.self))
                let third: Swift.Dictionary<Int, Int>
                @_EquatableCheck(value: _$value(of: NestedType.self))
                let nestedType: NestedType
            }

            \(generatedConformance)
            """.expectedExpansion(macroHasArguments: isolation != .nonisolated),
            macroSpecs: macroSpecs,
            failureHandler: failureHander
        )
    }

    #if swift(>=6.2)
        @Test
        func attributedHashableConformanceGeneratesMatchingHash() {
            assertMacroExpansion(
                """
                @Equatable(isolation: .main)
                @MainActor
                struct Model: @MainActor Hashable {
                    let value: Int
                }
                """,
                expandedSource: """
                @MainActor
                struct Model: @MainActor Hashable {
                    @_EquatableCheck(value: _$value(of: Int.self))
                    let value: Int
                }

                extension Model: @MainActor Equatable {
                    public static func == (lhs: Self, rhs: Self) -> Bool {
                        _$isEqual(lhs.value, rhs.value)
                    }
                }

                extension Model {
                    public func hash(into hasher: inout Hasher) {
                        _$hash(self.value, into: &hasher)
                    }
                }
                """.expectedExpansion(macroHasArguments: true),
                macroSpecs: macroSpecs,
                failureHandler: failureHander
            )
        }
    #endif

    @Test(arguments: testArguments)
    func generateHashableConformanceWhenTypesConformsToHashable(isolation: Isolation) async throws {
        let macro = EquatableMacroTests.equatableMacro(for: isolation)
        let generatedConformances = switch isolation {
        case .nonisolated:
            """
            extension User: Equatable {
                nonisolated public static func == (lhs: Self, rhs: Self) -> Bool {
                    _$isEqual(lhs.id, rhs.id) && _$isEqual(lhs.age, rhs.age) && _$isEqual(lhs.name, rhs.name)
                }
            }

            extension User {
                nonisolated public func hash(into hasher: inout Hasher) {
                    _$hash(self.id, into: &hasher)
                    _$hash(self.age, into: &hasher)
                    _$hash(self.name, into: &hasher)
                }
            }
            """
        case .isolated:
            """
            extension User: Equatable {
                public static func == (lhs: Self, rhs: Self) -> Bool {
                    _$isEqual(lhs.id, rhs.id) && _$isEqual(lhs.age, rhs.age) && _$isEqual(lhs.name, rhs.name)
                }
            }

            extension User {
                public func hash(into hasher: inout Hasher) {
                    _$hash(self.id, into: &hasher)
                    _$hash(self.age, into: &hasher)
                    _$hash(self.name, into: &hasher)
                }
            }
            """
        case .main:
            """
            extension User: @MainActor Equatable {
                public static func == (lhs: Self, rhs: Self) -> Bool {
                    _$isEqual(lhs.id, rhs.id) && _$isEqual(lhs.age, rhs.age) && _$isEqual(lhs.name, rhs.name)
                }
            }

            extension User {
                public func hash(into hasher: inout Hasher) {
                    _$hash(self.id, into: &hasher)
                    _$hash(self.age, into: &hasher)
                    _$hash(self.name, into: &hasher)
                }
            }
            """
        }
        assertMacroExpansion(
            """
            \(macro)
            struct User: Hashable {
              let id: Int
              @EquatableIgnored
              var name = ""
              @EquatableIgnoredUnsafeClosure
              var onTap: () -> Void
              var age: Int
              var name: String
            }
            """,
            expandedSource:
            """
            struct User: Hashable {
              @_EquatableCheck(value: _$value(of: Int.self))
              let id: Int
              var name = ""
              var onTap: () -> Void
              @_EquatableCheck(value: _$value(of: Int.self))
              var age: Int
              @_EquatableCheck(value: _$value(of: String.self))
              var name: String
            }

            \(generatedConformances)
            """.expectedExpansion(macroHasArguments: isolation != .nonisolated),
            macroSpecs: macroSpecs,
            failureHandler: failureHander
        )
    }

    #if swift(>=6.2)
        @Test
        func isolationMainActor() async throws {
            assertMacroExpansion(
                """
                @Equatable(isolation: .main)
                struct MainActorView: View {
                    let a: Int 
                    let name: String

                    var body: some View {
                        Text("MainActorView")
                    }
                }
                """,
                expandedSource:
                """
                struct MainActorView: View {
                    @_EquatableCheck(value: _$value(of: Int.self))
                    let a: Int 
                    @_EquatableCheck(value: _$value(of: String.self))
                    let name: String

                    var body: some View {
                        Text("MainActorView")
                    }
                }

                extension MainActorView: @MainActor Equatable {
                    public static func == (lhs: Self, rhs: Self) -> Bool {
                        _$isEqual(lhs.a, rhs.a) && _$isEqual(lhs.name, rhs.name)
                    }
                }
                """.expectedExpansion(macroHasArguments: true),
                macroSpecs: macroSpecs,
                failureHandler: failureHander
            )
        }
    #endif
    @Test
    func isolationIsolated() async throws {
        assertMacroExpansion(
            """
            @Equatable(isolation: .isolated)
            struct Person {
                let name: String
                let lastName: String
                let random: String
                let id: UUID
            }
            """,
            expandedSource:
            """
            struct Person {
                @_EquatableCheck(value: _$value(of: String.self))
                let name: String
                @_EquatableCheck(value: _$value(of: String.self))
                let lastName: String
                @_EquatableCheck(value: _$value(of: String.self))
                let random: String
                @_EquatableCheck(value: _$value(of: UUID.self))
                let id: UUID
            }

            extension Person: Equatable {
                public static func == (lhs: Self, rhs: Self) -> Bool {
                    _$isEqual(lhs.id, rhs.id) && _$isEqual(lhs.name, rhs.name) && _$isEqual(lhs.lastName, rhs.lastName) && _$isEqual(lhs.random, rhs.random)
                }
            }
            """.expectedExpansion(macroHasArguments: true),
            macroSpecs: macroSpecs,
            failureHandler: failureHander
        )
    }

    @Test
    func emptyMacroArgumentsUseDefaultIsolation() {
        assertMacroExpansion(
            """
            @Equatable()
            struct Model {
                let value: Int
            }
            """,
            expandedSource: """
            struct Model {
                @_EquatableCheck(value: _$value(of: Int.self))
                let value: Int
            }

            extension Model: Equatable {
                nonisolated public static func == (lhs: Self, rhs: Self) -> Bool {
                    _$isEqual(lhs.value, rhs.value)
                }
            }
            """.expectedExpansion(macroHasArguments: true),
            macroSpecs: macroSpecs,
            failureHandler: failureHander
        )
    }

    @Test
    func isolationNonisolated() async throws {
        assertMacroExpansion(
            """
            @Equatable(isolation: .nonisolated)
            struct Person {
                let name: String
                let lastName: String
                let random: String
                let id: UUID
            }
            """,
            expandedSource:
            """
            struct Person {
                @_EquatableCheck(value: _$value(of: String.self))
                let name: String
                @_EquatableCheck(value: _$value(of: String.self))
                let lastName: String
                @_EquatableCheck(value: _$value(of: String.self))
                let random: String
                @_EquatableCheck(value: _$value(of: UUID.self))
                let id: UUID
            }

            extension Person: Equatable {
                nonisolated public static func == (lhs: Self, rhs: Self) -> Bool {
                    _$isEqual(lhs.id, rhs.id) && _$isEqual(lhs.name, rhs.name) && _$isEqual(lhs.lastName, rhs.lastName) && _$isEqual(lhs.random, rhs.random)
                }
            }
            """.expectedExpansion(macroHasArguments: true),
            macroSpecs: macroSpecs,
            failureHandler: failureHander
        )
    }

    @Test(arguments: [
        ("Int8", "Int"), ("Int16", "Int"), ("Int32", "Int"), ("Int64", "Int"),
        ("UInt8", "UInt"), ("UInt16", "UInt"), ("UInt32", "UInt"), ("UInt64", "UInt"),
        ("Float", "Double"),
    ])
    func numericVariantsHaveEqualComparisonPriority(type: String, reference: String) {
        let complexity = EquatableMacro.typeComplexity(TypeSyntax(stringLiteral: type))
        let referenceComplexity = EquatableMacro.typeComplexity(TypeSyntax(stringLiteral: reference))
        #expect(complexity == referenceComplexity)
    }

    @Test
    func comparisonPriorityOrdersCommonTypesBeforeCollections() {
        let types = [
            "Bool", "Int", "UInt", "Double", "String", "Character", "Date", "Data", "URL", "UUID",
            "Int?", "[Int]", "[String: Int]", "CustomType",
        ]
        let priorities = types.map { EquatableMacro.typeComplexity(TypeSyntax(stringLiteral: $0)) }
        #expect(priorities == priorities.sorted())
        #expect(Set(priorities).count == priorities.count)
        #expect(priorities.allSatisfy { $0 < EquatableMacro.typeComplexity(nil) })
    }

    @Test(arguments: ["Namespace.Swift.Array<Int>", "Namespace.Swift.Dictionary<String, Int>"])
    func nestedCustomTypesAreNotStandardLibraryCollections(type: String) {
        let complexity = EquatableMacro.typeComplexity(TypeSyntax(stringLiteral: type))
        let customComplexity = EquatableMacro.typeComplexity("CustomType")
        #expect(complexity == customComplexity)
    }

    @Test
    func sameTypeComplexityPreserversOrder() async throws {
        assertMacroExpansion(
            """
            @Equatable(isolation: .nonisolated)
            struct Person {
                let first: String
                let second: String
                let third: String
            }
            """,
            expandedSource:
            """
            struct Person {
                @_EquatableCheck(value: _$value(of: String.self))
                let first: String
                @_EquatableCheck(value: _$value(of: String.self))
                let second: String
                @_EquatableCheck(value: _$value(of: String.self))
                let third: String
            }

            extension Person: Equatable {
                nonisolated public static func == (lhs: Self, rhs: Self) -> Bool {
                    _$isEqual(lhs.first, rhs.first) && _$isEqual(lhs.second, rhs.second) && _$isEqual(lhs.third, rhs.third)
                }
            }
            """.expectedExpansion(macroHasArguments: true),
            macroSpecs: macroSpecs,
            failureHandler: failureHander
        )
    }

    // In practice this is not possible because the compiler won't allow it
    // but we test it anyway to make sure the macro defaults to nonisolated
    // to satisfy code coverage :)
    @Test
    func nonExistingIsolationCase() async throws {
        assertMacroExpansion(
            """
            @Equatable(isolation: .nonExistingIsolationCase)
            struct Person {
                let name: String
                let lastName: String
                let random: String
                let id: UUID
            }
            """,
            expandedSource:
            """
            struct Person {
                @_EquatableCheck(value: _$value(of: String.self))
                let name: String
                @_EquatableCheck(value: _$value(of: String.self))
                let lastName: String
                @_EquatableCheck(value: _$value(of: String.self))
                let random: String
                @_EquatableCheck(value: _$value(of: UUID.self))
                let id: UUID
            }

            extension Person: Equatable {
                nonisolated public static func == (lhs: Self, rhs: Self) -> Bool {
                    _$isEqual(lhs.id, rhs.id) && _$isEqual(lhs.name, rhs.name) && _$isEqual(lhs.lastName, rhs.lastName) && _$isEqual(lhs.random, rhs.random)
                }
            }
            """.expectedExpansion(macroHasArguments: true),
            macroSpecs: macroSpecs,
            failureHandler: failureHander
        )
    }
    
    @Test
    func conformanceIsGeneratedForTypesWithGeneric() async throws {
        assertMacroExpansion(
            """
            @Equatable
            struct TestGenericContent<Content: View> {
                let name: String
                @EquatableIgnoredUnsafeClosure let closure: (() -> Content)?
            }
            """,
            expandedSource:
            """
            struct TestGenericContent<Content: View> {
                @_EquatableCheck(value: _$value(of: String.self))
                let name: String
                let closure: (() -> Content)?
            }

            extension TestGenericContent: Equatable {
                nonisolated public static func == (lhs: Self, rhs: Self) -> Bool {
                    _$isEqual(lhs.name, rhs.name)
                }
            }
            """,
            macroSpecs: macroSpecs,
            failureHandler: failureHander
        )
    }

    /// The compiler leaves `Hashable` out of the requested conformances if an extension declares it.
    @Test
    func hashableDeclaredInExtensionGeneratesHashing() {
        assertMacroExpansion(
            """
            @Equatable
            struct Model {
                let id: Int
                @EquatableIgnored var cache = 0
            }
            """,
            expandedSource: """
            struct Model {
                @_EquatableCheck(value: _$value(of: Int.self))
                let id: Int
                var cache = 0
            }

            extension Model: Equatable {
                nonisolated public static func == (lhs: Self, rhs: Self) -> Bool {
                    _$isEqual(lhs.id, rhs.id)
                }
            }

            extension Model {
                nonisolated public func hash(into hasher: inout Hasher) {
                    _$hash(self.id, into: &hasher)
                }
            }
            """,
            macroSpecs: macroSpecs.merging(
                ["Equatable": MacroSpec(type: EquatableMacro.self, conformances: ["Equatable"])]
            ) { $1 },
            failureHandler: failureHander
        )
    }

    @Test(arguments: ["Equatable.", "Equatable .", "Equatable /* module */ ."])
    func triviaInQualifiedMarkersDoesNotAffectExclusion(qualifier: String) throws {
        let declaration = try #require(DeclSyntax("""
        struct Model {
            @\(raw: qualifier)EquatableIgnored var cache = 0
            @\(raw: qualifier)EquatableIgnoredUnsafeClosure var action: () -> Void = {}
        }
        """).as(StructDeclSyntax.self))
        let variables = declaration.memberBlock.members.compactMap { $0.decl.as(VariableDeclSyntax.self) }
        try #require(variables.count == 2)
        #expect(EquatableMacro.shouldSkip(variables[0]))
        #expect(EquatableMacro.isMarkedWithEquatableIgnoredUnsafeClosure(variables[1]))
    }

    @Test
    func opaqueStoredTypeDoesNotGenerateInvalidMetatypeCheck() {
        assertMacroExpansion(
            """
            @Equatable
            struct Model {
                let value: some Equatable = 1
            }
            """,
            expandedSource: """
            struct Model {
                let value: some Equatable = 1
            }

            extension Model: Equatable {
                nonisolated public static func == (lhs: Self, rhs: Self) -> Bool {
                    _$isEqual(lhs.value, rhs.value)
                }
            }
            """,
            macroSpecs: macroSpecs,
            failureHandler: failureHander
        )
    }

    @Test
    func wrappedPropertyWithoutTypeOrInitializerIsComparedWithoutACheck() {
        assertMacroExpansion(
            """
            @Equatable
            struct Model {
                @Wrapped var value
            }
            """,
            expandedSource: """
            struct Model {
                @Wrapped var value
            }

            extension Model: Equatable {
                nonisolated public static func == (lhs: Self, rhs: Self) -> Bool {
                    _$isEqual(lhs.value, rhs.value)
                }
            }
            """,
            macroSpecs: macroSpecs,
            failureHandler: failureHander
        )
    }

    @Test
    func checkAttributeIsAttachedToComparedProperties() async throws {
        assertMacroExpansion(
            """
            @Equatable
            struct Shapes {
                let plain: Plain
                let optional: Plain?
                let unwrapped: Plain!
                let existential: any Shape
                let composition: Shape & AnyObject
                let tuple: (Int, String)
                let metatype: Plain.Type
                let dictionary: [String:Int]
                let nested: Outer.Inner
                var inferred = 0
                var inferredObject = Plain()
                var inferredTuple = (1, 2)
                @EquatableIgnored let ignored: Plain
                @State private var state = 0
                static let shared = Shapes()
                var computed: Int { 0 }
            }
            """,
            expandedSource:
            """
            struct Shapes {
                @_EquatableCheck(value: _$value(of: Plain.self))
                let plain: Plain
                @_EquatableCheck(value: _$value(of: Plain?.self))
                let optional: Plain?
                @_EquatableCheck(value: _$value(of: (Plain?).self))
                let unwrapped: Plain!
                @_EquatableCheck(value: _$value(of: (any Shape).self))
                let existential: any Shape
                @_EquatableCheck(value: _$value(of: (Shape & AnyObject).self))
                let composition: Shape & AnyObject
                let tuple: (Int, String)
                let metatype: Plain.Type
                @_EquatableCheck(value: _$value(of: [String: Int].self))
                let dictionary: [String:Int]
                @_EquatableCheck(value: _$value(of: Outer.Inner.self))
                let nested: Outer.Inner
                @_EquatableCheck(value: 0)
                var inferred = 0
                @_EquatableCheck(value: Plain())
                var inferredObject = Plain()
                var inferredTuple = (1, 2)
                let ignored: Plain
                @State private var state = 0
                static let shared = Shapes()
                var computed: Int { 0 }
            }

            extension Shapes: Equatable {
                nonisolated public static func == (lhs: Self, rhs: Self) -> Bool {
                    _$isEqual(lhs.dictionary, rhs.dictionary) && _$isEqual(lhs.plain, rhs.plain) && _$isEqual(lhs.unwrapped, rhs.unwrapped) && _$isEqual(lhs.existential, rhs.existential) && _$isEqual(lhs.composition, rhs.composition) && _$isEqual(lhs.tuple, rhs.tuple) && _$isEqual(lhs.metatype, rhs.metatype) && _$isEqual(lhs.nested, rhs.nested) && _$isEqual(lhs.optional, rhs.optional) && _$isEqual(lhs.inferred, rhs.inferred) && _$isEqual(lhs.inferredObject, rhs.inferredObject) && _$isEqual(lhs.inferredTuple, rhs.inferredTuple)
                }
            }
            """,
            macroSpecs: macroSpecs,
            failureHandler: failureHander
        )
    }

    @Test
    func checkAttributeIsNotAttachedToInitializersThatCannotBeMacroArguments() async throws {
        assertMacroExpansion(
            """
            @Equatable
            struct Initializers {
                let mapped = [1].map { v in v + 1 }
                let conditional = if flag { 1 } else { 2 }
                let switched = switch flag { case true: 1; case false: 2 }
                let plain = max(1, 2)
            }
            """,
            expandedSource:
            """
            struct Initializers {
                let mapped = [1].map { v in v + 1 }
                let conditional = if flag { 1 } else { 2 }
                let switched = switch flag { case true: 1; case false: 2 }
                @_EquatableCheck(value: max(1, 2))
                let plain = max(1, 2)
            }

            extension Initializers: Equatable {
                nonisolated public static func == (lhs: Self, rhs: Self) -> Bool {
                    _$isEqual(lhs.mapped, rhs.mapped) && _$isEqual(lhs.conditional, rhs.conditional) && _$isEqual(lhs.switched, rhs.switched) && _$isEqual(lhs.plain, rhs.plain)
                }
            }
            """,
            macroSpecs: macroSpecs,
            failureHandler: failureHander
        )
    }

    @Test
    func checkPassesForEquatableAndClassProperties() async throws {
        assertMacroExpansion(
            """
            struct Foo {
                @_EquatableCheck(value: _$value(of: Bar.self))
                let bar: Bar
                @_EquatableCheck(value: 0)
                var count = 0
            }
            """,
            expandedSource:
            """
            struct Foo {
                let bar: Bar
                var count = 0
            }
            """,
            macroSpecs: passCheckMacroSpecs,
            failureHandler: failureHander
        )
    }

    @Test
    func nonEquatablePropertyIsReportedOnTheProperty() async throws {
        assertMacroExpansion(
            """
            struct Foo {
                @_EquatableCheck(value: _$value(of: Bar.self))
                let bar: Bar
                @_EquatableCheck(value: Bar())
                var inferred = Bar()
            }
            """,
            expandedSource:
            """
            struct Foo {
                let bar: Bar
                var inferred = Bar()
            }
            """,
            diagnostics: [
                DiagnosticSpec(
                    message: "Property 'bar' of type 'Bar' does not conform to 'Equatable'",
                    line: 3,
                    column: 14,
                    fixIts: [
                        FixItSpec(message: "Mark 'bar' with @EquatableIgnored to exclude it from the equality comparison")
                    ]
                ),
                DiagnosticSpec(
                    message: "Property 'inferred' does not conform to 'Equatable'",
                    line: 5,
                    column: 9,
                    fixIts: [
                        FixItSpec(message: "Mark 'inferred' with @EquatableIgnored to exclude it from the equality comparison")
                    ]
                )
            ],
            macroSpecs: failCheckMacroSpecs,
            fixedSource:
            """
            struct Foo {
                @EquatableIgnored let bar: Bar
                @EquatableIgnored var inferred = Bar()
            }
            """,
            failureHandler: failureHander
        )
    }

    @Test
    func compilerPluginRegistersEveryMacroImplementation() {
        let registered = EquatablePlugin().providingMacros.map(ObjectIdentifier.init)
        let expected = [
            ObjectIdentifier(EquatableMacro.self),
            ObjectIdentifier(EquatableComparedMacro.self),
            ObjectIdentifier(EquatableIgnoredMacro.self),
            ObjectIdentifier(EquatableIgnoredUnsafeClosureMacro.self),
            ObjectIdentifier(EquatableCheckPassMacro.self),
            ObjectIdentifier(EquatableCheckFailMacro.self),
        ]
        #expect(Set(registered) == Set(expected))
        #expect(registered.count == expected.count)
    }

    @Test
    func checkCannotBeAppliedToNonProperties() async throws {
        assertMacroExpansion(
            """
            struct Foo {
                @_EquatableCheck(value: _$value(of: Int.self))
                func bar() {}
            }
            """,
            expandedSource:
            """
            struct Foo {
                func bar() {}
            }
            """,
            diagnostics: [
                DiagnosticSpec(message: "@_EquatableCheck can only be applied to properties", line: 2, column: 5)
            ],
            macroSpecs: failCheckMacroSpecs,
            failureHandler: failureHander
        )
    }

    @Test
    func observedStoredPropertiesAreComparedAndHashed() {
        assertMacroExpansion(
            """
            @Equatable
            struct Model: Hashable {
                var first: Int {
                    willSet {}
                }
                var second: Int {
                    didSet {}
                }
                var third: Int {
                    willSet {}
                    didSet {}
                }
                var inferred = 0 {
                    didSet {}
                }
            }
            """,
            expandedSource:
            """
            struct Model: Hashable {
                @_EquatableCheck(value: _$value(of: Int.self))
                var first: Int {
                    willSet {}
                }
                @_EquatableCheck(value: _$value(of: Int.self))
                var second: Int {
                    didSet {}
                }
                @_EquatableCheck(value: _$value(of: Int.self))
                var third: Int {
                    willSet {}
                    didSet {}
                }
                @_EquatableCheck(value: 0)
                var inferred = 0 {
                    didSet {}
                }
            }

            extension Model: Equatable {
                nonisolated public static func == (lhs: Self, rhs: Self) -> Bool {
                    _$isEqual(lhs.first, rhs.first) && _$isEqual(lhs.second, rhs.second) && _$isEqual(lhs.third, rhs.third) && _$isEqual(lhs.inferred, rhs.inferred)
                }
            }

            extension Model {
                nonisolated public func hash(into hasher: inout Hasher) {
                    _$hash(self.first, into: &hasher)
                    _$hash(self.second, into: &hasher)
                    _$hash(self.third, into: &hasher)
                    _$hash(self.inferred, into: &hasher)
                }
            }
            """,
            macroSpecs: macroSpecs,
            failureHandler: failureHander
        )
    }

    @Test
    func computedAndExcludedObservedPropertiesAreSkipped() {
        assertMacroExpansion(
            """
            @Equatable
            struct Model {
                let id: Int
                var shorthand: Int { 0 }
                var explicit: Int {
                    get { 0 }
                    set {}
                }
                @EquatableIgnored var ignored: Int {
                    didSet {}
                }
                @State var state: Int {
                    didSet {}
                }
                static var shared: Int = 0 {
                    didSet {}
                }
            }
            """,
            expandedSource:
            """
            struct Model {
                @_EquatableCheck(value: _$value(of: Int.self))
                let id: Int
                var shorthand: Int { 0 }
                var explicit: Int {
                    get { 0 }
                    set {}
                }
                var ignored: Int {
                    didSet {}
                }
                @State var state: Int {
                    didSet {}
                }
                static var shared: Int = 0 {
                    didSet {}
                }
            }

            extension Model: Equatable {
                nonisolated public static func == (lhs: Self, rhs: Self) -> Bool {
                    _$isEqual(lhs.id, rhs.id)
                }
            }
            """,
            macroSpecs: macroSpecs,
            failureHandler: failureHander
        )
    }

    @Test
    func lazyAndQualifiedMarkerPropertiesAreSkipped() {
        assertMacroExpansion(
            """
            @Equatable
            struct Model: Hashable {
                let id: Int
                lazy var cached = 0
                lazy var observed: Int = 0 {
                    didSet {}
                }
                @Equatable.EquatableIgnored var ignored = 0
                @Equatable.EquatableIgnored var observedIgnored = 0 {
                    didSet {}
                }
                @Equatable.EquatableIgnoredUnsafeClosure var action: () -> Void
                @Equatable.EquatableIgnoredUnsafeClosure var observedAction: () -> Void {
                    didSet {}
                }
            }
            """,
            expandedSource:
            """
            struct Model: Hashable {
                @_EquatableCheck(value: _$value(of: Int.self))
                let id: Int
                lazy var cached = 0
                lazy var observed: Int = 0 {
                    didSet {}
                }
                @Equatable.EquatableIgnored var ignored = 0
                @Equatable.EquatableIgnored var observedIgnored = 0 {
                    didSet {}
                }
                @Equatable.EquatableIgnoredUnsafeClosure var action: () -> Void
                @Equatable.EquatableIgnoredUnsafeClosure var observedAction: () -> Void {
                    didSet {}
                }
            }

            extension Model: Equatable {
                nonisolated public static func == (lhs: Self, rhs: Self) -> Bool {
                    _$isEqual(lhs.id, rhs.id)
                }
            }

            extension Model {
                nonisolated public func hash(into hasher: inout Hasher) {
                    _$hash(self.id, into: &hasher)
                }
            }
            """,
            macroSpecs: macroSpecs,
            failureHandler: failureHander
        )
    }

    @Test
    func observedClosuresRequireAnExplicitMarker() {
        assertMacroExpansion(
            """
            @Equatable
            struct Model {
                let id: Int
                var action: () -> Void {
                    didSet {}
                }
            }
            """,
            expandedSource:
            """
            struct Model {
                @_EquatableCheck(value: _$value(of: Int.self))
                let id: Int
                var action: () -> Void {
                    didSet {}
                }
            }

            extension Model: Equatable {
                nonisolated public static func == (lhs: Self, rhs: Self) -> Bool {
                    _$isEqual(lhs.id, rhs.id)
                }
            }
            """,
            diagnostics: [
                DiagnosticSpec(
                    message: "Arbitary closures are not supported in @Equatable",
                    line: 4,
                    column: 5,
                    fixIts: [
                        FixItSpec(message: "Consider marking the closure with@EquatableIgnoredUnsafeClosure if it doesn't effect the view's body output.")
                    ]
                )
            ],
            macroSpecs: macroSpecs,
            failureHandler: failureHander
        )
    }
}

// swiftlint:enable all
