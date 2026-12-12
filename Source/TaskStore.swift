import Foundation

struct Todo: Codable, Equatable, Identifiable {
    let id: UUID
    let title: String
}

final class TaskStore {
    private(set) var tasks: [Todo] = []
    private(set) var errorMessage: String?

    private let fileURL: URL?
    private var canSave = true

    init(fileURL: URL) {
        self.fileURL = fileURL
        do {
            let restored = try JSONDecoder().decode([Todo].self, from: Data(contentsOf: fileURL))
            guard Set(restored.map(\.id)).count == restored.count,
                  restored.allSatisfy({ !$0.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) else {
                markUnreadable()
                return
            }
            tasks = restored
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile || error.code == .fileNoSuchFile {
            // The first save creates the directory and the file.
        } catch {
            markUnreadable()
        }
    }

    #if DEBUG
    init(previewTitles: [String]) {
        fileURL = nil
        tasks = previewTitles.map { Todo(id: UUID(), title: $0) }
    }
    #endif

    @discardableResult
    func add(_ input: String) -> Bool {
        let title = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return false }
        return save(tasks + [Todo(id: UUID(), title: title)])
    }

    @discardableResult
    func rename(_ id: UUID, to input: String) -> Bool {
        let title = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty,
              let index = tasks.firstIndex(where: { $0.id == id }) else { return false }
        guard tasks[index].title != title else { return true }

        var updated = tasks
        updated[index] = Todo(id: id, title: title)
        return save(updated)
    }

    @discardableResult
    func complete(_ id: UUID) -> Bool {
        guard let index = tasks.firstIndex(where: { $0.id == id }) else { return false }
        var updated = tasks
        updated.remove(at: index)
        return save(updated)
    }

    private func save(_ updated: [Todo]) -> Bool {
        guard canSave else { return false }
        guard let fileURL else {
            tasks = updated
            return true
        }
        do {
            let data = try JSONEncoder().encode(updated)
            try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(),
                                                    withIntermediateDirectories: true)
            try data.write(to: fileURL, options: .atomic)
            tasks = updated
            errorMessage = nil
            return true
        } catch {
            errorMessage = "할 일을 저장하지 못했습니다. 다시 시도해 주세요."
            return false
        }
    }

    private func markUnreadable() {
        canSave = false
        errorMessage = "저장된 할 일을 읽을 수 없습니다. 앱을 다시 열어 주세요."
    }
}
