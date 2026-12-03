import AppKit
import Combine

@MainActor
final class PoemStore: ObservableObject {
    @Published var preferences: Preferences { didSet { persist(); onChange?() } }
    @Published private(set) var customPoems: [Poem]
    @Published private(set) var backStack: [String] = []
    let builtInPoems: [Poem]
    let defaults: UserDefaults
    var onChange: (() -> Void)?
    var poems: [Poem] { builtInPoems + customPoems }
    var current: Poem { poems.first { $0.id == preferences.currentID } ?? builtInPoems[0] }
    var isFavorite: Bool { preferences.favoriteIDs.contains(current.id) }
    var favoriteCount: Int { preferences.favoriteIDs.count }
    var hiddenCount: Int { preferences.hidden.count }
    var canGoBack: Bool { !backStack.isEmpty }
    var rotationCount: Int { PoemSelection.pool(from: poems, preferences: preferences).count }
    func count(in scope: ReadingScope) -> Int { poems.filter { scope.contains($0) }.count }
    func isHidden(_ poem: Poem) -> Bool { preferences.hidden.contains(poem.id) }

    init(poems: [Poem], defaults: UserDefaults = .standard) {
        self.defaults = defaults
        builtInPoems = poems
        let custom = defaults.data(forKey: "customPoems.v1").flatMap { try? JSONDecoder().decode([Poem].self, from: $0) } ?? []
        let builtInIDs = Set(poems.map(\.id))
        var acceptedIDs = builtInIDs
        let acceptedCustom = custom.filter { poem in
            guard (try? poem.validated()) != nil, !acceptedIDs.contains(poem.id) else { return false }
            acceptedIDs.insert(poem.id)
            return true
        }
        customPoems = acceptedCustom
        var loaded = defaults.data(forKey: "preferences.v1").flatMap { try? JSONDecoder().decode(Preferences.self, from: $0) } ?? Preferences()
        loaded.sanitize(validIDs: Set((poems + acceptedCustom).map(\.id)))
        loaded.fontWeight = loaded.fontWeight ?? .medium
        if !defaults.bool(forKey: "expandedLibrary.v2") {
            loaded.readingScope = .discovery
            let pool = PoemSelection.pool(from: poems + acceptedCustom, preferences: loaded)
            if let opening = pool.first(where: { $0.editorPick == true && $0.author == "姜夔" && $0.fullText.contains("商略黄昏雨") }) ?? pool.first {
                loaded.currentID = opening.id
                loaded.lastChange = Date()
                if !loaded.usedIDs.contains(opening.id) { loaded.usedIDs.append(opening.id) }
            }
            defaults.set(true, forKey: "expandedLibrary.v2")
        }
        if !defaults.bool(forKey: "adaptiveArtwork.v3") {
            loaded.followsPoem = true
            loaded.mode = .artwork
            defaults.set(true, forKey: "adaptiveArtwork.v3")
        }
        preferences = loaded
        persist()
    }

    private func persist() {
        if let encoded = try? JSONEncoder().encode(preferences) { defaults.set(encoded, forKey: "preferences.v1") }
    }

    private func pushBackHistory(_ id: String) {
        guard !id.isEmpty, backStack.last != id else { return }
        backStack.append(id)
        if backStack.count > 30 { backStack.removeFirst(backStack.count - 30) }
    }

    func next(now: Date = Date()) {
        guard let selection = PoemSelection.next(from: poems, preferences: preferences) else { return }
        if selection.id != preferences.currentID { pushBackHistory(preferences.currentID) }
        var updated = preferences
        updated.currentID = selection.id
        updated.usedIDs = selection.used
        updated.lastChange = now
        preferences = updated
    }

    func previous(now: Date = Date()) {
        let validIDs = Set(poems.map(\.id))
        while let prior = backStack.popLast() {
            if validIDs.contains(prior) && prior != preferences.currentID {
                var updated = preferences
                updated.currentID = prior
                updated.lastChange = now
                preferences = updated
                return
            }
        }
    }

    func checkRotation(now: Date = Date()) {
        guard !preferences.paused, preferences.rotation.isDue(lastChange: preferences.lastChange, now: now) else { return }
        next(now: now)
    }

    func select(_ poem: Poem) {
        if poem.id != preferences.currentID { pushBackHistory(preferences.currentID) }
        var updated = preferences
        updated.currentID = poem.id
        updated.lastChange = Date()
        if !updated.usedIDs.contains(poem.id) { updated.usedIDs.append(poem.id) }
        preferences = updated
    }

    func toggleFavorite(_ poem: Poem? = nil) {
        let id = (poem ?? current).id
        if preferences.favoriteIDs.contains(id) { preferences.favoriteIDs.remove(id) }
        else { preferences.favoriteIDs.insert(id) }
    }

    func toggleHidden(_ poem: Poem? = nil) {
        let target = poem ?? current
        var updated = preferences
        var hidden = updated.hidden
        let hiding: Bool
        if hidden.contains(target.id) {
            hidden.remove(target.id)
            hiding = false
        } else {
            hidden.insert(target.id)
            hiding = true
        }
        updated.hiddenIDs = hidden.isEmpty ? nil : hidden
        preferences = updated
        if hiding && target.id == current.id {
            next()
        }
    }

    func setRotation(_ rotation: Rotation) {
        var updated = preferences
        updated.rotation = rotation
        updated.lastChange = Date()
        preferences = updated
    }

    func setReadingScope(_ scope: ReadingScope) {
        preferences.readingScope = scope
        if !scope.contains(current) && !preferences.favoritesOnly { next() }
    }

    func add(quote: String, title: String, author: String, dynasty: String, fullText: String) throws {
        let trim: (String) -> String = { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        let poem = try Poem(id: "custom-" + UUID().uuidString, quote: trim(quote), title: trim(title), author: trim(author), dynasty: trim(dynasty), fullText: trim(fullText)).validated()
        customPoems.append(poem)
        saveCustomPoems()
        select(poem)
    }

    func delete(_ poem: Poem) {
        guard customPoems.contains(where: { $0.id == poem.id }) else { return }
        customPoems.removeAll { $0.id == poem.id }
        saveCustomPoems()
        backStack.removeAll { $0 == poem.id }
        var updated = preferences
        updated.sanitize(validIDs: Set(poems.map(\.id)))
        preferences = updated
    }

    private func saveCustomPoems() {
        if let encoded = try? JSONEncoder().encode(customPoems) { defaults.set(encoded, forKey: "customPoems.v1") }
    }

    func copyCurrent() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString("\(current.quote)\n——\(current.attribution)", forType: .string)
    }
}
