import Equatable
import Testing

@Equatable
private struct ObservedProjection: Hashable {
    @EquatableCompared(by: \ComparisonDocument.identifier)
    var `default`: ComparisonDocument {
        didSet {}
    }
}

@Equatable
private struct ObservedValues: Hashable {
    var count: Int {
        willSet {}
        didSet {}
    }

    var name = "" {
        didSet {}
    }
}

private struct NonEquatableCache {
    var value: Int
}

@Equatable
private struct QualifiedMarkers: Hashable {
    let id: Int

    @Equatable.EquatableIgnored var cache = NonEquatableCache(value: 0)

    @Equatable.EquatableIgnored var observedCache = NonEquatableCache(value: 0) {
        didSet {}
    }

    @Equatable.EquatableIgnoredUnsafeClosure var action: () -> Void = {}

    @Equatable.EquatableIgnoredUnsafeClosure var observedAction: () -> Void = {} {
        didSet {}
    }
}

// swiftformat:disable spaceAroundOperators
/// Swift accepts trivia between the module and the macro name.
@Equatable .Equatable
private struct SpacedMarkers: Hashable {
    let id: Int

    @Equatable .EquatableIgnored var cache = NonEquatableCache(value: 0) {
        didSet {}
    }

    @Equatable .EquatableIgnoredUnsafeClosure var action: () -> Void = {}

    @Equatable .EquatableCompared(using: LowercasedString.self)
    var name = ""
}

// swiftformat:enable spaceAroundOperators

private class MetatypeBase {}
private final class MetatypeSubclass: MetatypeBase {}

@Equatable
private struct InferredMetatypes: Hashable {
    var plain = Int.self
    var observed = Int.self {
        didSet {}
    }

    var object = MetatypeBase.self {
        willSet {}
    }
}

@Equatable
private struct LazyValues: Hashable {
    let id: Int
    lazy var cached = 0
    lazy var observedCached = 0 {
        didSet {}
    }
}

/// The property names match the parameter of the generated `hash(into:)`.
@Equatable
private struct HasherNamed: Hashable {
    var hasher = ""
}

@Equatable
private struct ObservedHasherNamed: Hashable {
    var hasher = "" {
        willSet {}
    }
}

@Suite
struct EquatableStoredPropertyRuntimeTests {
    @Test
    func observersAndEscapedPropertyNamesParticipate() {
        var lhs = ObservedProjection(default: ComparisonDocument(1))
        let rhs = ObservedProjection(default: ComparisonDocument(1))
        #expect(lhs == rhs)
        #expect(Set([lhs]).contains(rhs))
        lhs.default = ComparisonDocument(2)
        #expect(lhs != rhs)
    }

    @Test
    func unannotatedObservedPropertiesParticipate() {
        let lhs = ObservedValues(count: 1, name: "A")
        let same = ObservedValues(count: 1, name: "A")
        #expect(lhs == same)
        #expect(lhs.hashValue == same.hashValue)
        #expect(lhs != ObservedValues(count: 2, name: "A"))
        #expect(lhs != ObservedValues(count: 1, name: "B"))
    }

    @Test
    func moduleQualifiedMarkersExcludeProperties() {
        let lhs = QualifiedMarkers(id: 1)
        var rhs = lhs
        rhs.cache.value = 1
        rhs.observedCache.value = 1
        #expect(lhs == rhs)
        #expect(lhs.hashValue == rhs.hashValue)
        #expect(lhs != QualifiedMarkers(id: 2))
    }

    @Test
    func triviaInQualifiedMarkersDoesNotAffectBehavior() {
        let lhs = SpacedMarkers(id: 1, name: "A")
        var rhs = SpacedMarkers(id: 1, name: "a")
        rhs.cache.value = 1
        #expect(lhs == rhs)
        #expect(lhs.hashValue == rhs.hashValue)
        #expect(lhs != SpacedMarkers(id: 1, name: "B"))
    }

    @Test
    func inferredMetatypesParticipate() {
        let lhs = InferredMetatypes()
        var rhs = lhs
        #expect(lhs == rhs)
        #expect(lhs.hashValue == rhs.hashValue)
        rhs.object = MetatypeSubclass.self
        #expect(lhs != rhs)
    }

    @Test
    func lazyPropertiesDoNotParticipate() {
        let lhs = LazyValues(id: 1)
        var rhs = lhs
        rhs.cached = 1
        rhs.observedCached = 1
        #expect(lhs == rhs)
        #expect(lhs.hashValue == rhs.hashValue)
        #expect(lhs != LazyValues(id: 2))
    }

    @Test
    func propertiesNamedHasherParticipate() {
        let lhs = HasherNamed(hasher: "A")
        let same = HasherNamed(hasher: "A")
        let other = HasherNamed(hasher: "B")
        #expect(lhs == same)
        #expect(lhs != other)
        #expect(lhs.hashValue == same.hashValue)
        #expect(lhs.hashValue != other.hashValue)

        let observedLhs = ObservedHasherNamed(hasher: "A")
        let observedSame = ObservedHasherNamed(hasher: "A")
        let observedOther = ObservedHasherNamed(hasher: "B")
        #expect(observedLhs == observedSame)
        #expect(observedLhs != observedOther)
        #expect(observedLhs.hashValue == observedSame.hashValue)
        #expect(observedLhs.hashValue != observedOther.hashValue)
    }
}
