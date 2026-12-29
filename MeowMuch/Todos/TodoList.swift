import Foundation

struct Todo: Identifiable, Codable, Equatable {
    var id = UUID()
    var title: String
    var isDone = false
}

/// Your to-dos, saved after every change.
@MainActor
final class TodoList: ObservableObject {
    @Published private(set) var items: [Todo] {
        didSet { defaults.set(try? JSONEncoder().encode(items), forKey: Self.key) }
    }

    private static let key = "todos"
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        items = defaults.data(forKey: Self.key)
            .flatMap { try? JSONDecoder().decode([Todo].self, from: $0) } ?? []
    }

    var hasDone: Bool { items.contains(where: \.isDone) }

    /// Newest first. Returns false if there was nothing to add.
    @discardableResult
    func add(_ title: String) -> Bool {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return false }
        items.insert(Todo(title: title), at: 0)
        return true
    }

    func toggle(_ todo: Todo) {
        guard let index = items.firstIndex(where: { $0.id == todo.id }) else { return }
        items[index].isDone.toggle()
    }

    func remove(_ todo: Todo) { items.removeAll { $0.id == todo.id } }
    func clearDone() { items.removeAll(where: \.isDone) }
}
