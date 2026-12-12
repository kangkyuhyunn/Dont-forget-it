import SwiftUI

@MainActor
final class TaskListModel: ObservableObject {
    @Published private(set) var tasks: [Todo]
    @Published private(set) var errorMessage: String?
    @Published private(set) var editingID: UUID?
    @Published var editedTitle = ""

    var onCountChange: ((Int) -> Void)?
    private let store: TaskStore

    init(store: TaskStore) {
        self.store = store
        tasks = store.tasks
        errorMessage = store.errorMessage
    }

    @discardableResult
    func add(_ title: String) -> Bool {
        let saved = store.add(title)
        refresh(saved: saved)
        return saved
    }

    func complete(_ task: Todo) {
        refresh(saved: store.complete(task.id))
    }

    func beginEditing(_ task: Todo) {
        guard editingID == nil else { return }
        editedTitle = task.title
        editingID = task.id
    }

    func saveEdit() {
        guard let editingID else { return }
        let saved = store.rename(editingID, to: editedTitle)
        refresh(saved: saved)
        if saved { cancelEdit() }
    }

    @discardableResult
    func cancelEdit() -> Bool {
        guard editingID != nil else { return false }
        editingID = nil
        editedTitle = ""
        return true
    }

    private func refresh(saved: Bool) {
        errorMessage = store.errorMessage
        if saved && tasks != store.tasks {
            let countChanged = tasks.count != store.tasks.count
            tasks = store.tasks
            if countChanged { onCountChange?(tasks.count) }
        }
    }
}

struct PopoverView: View {
    static let width: CGFloat = 322
    private static let maxListHeight: CGFloat = 280

    @ObservedObject var model: TaskListModel
    let quit: () -> Void

    @State private var composing = false
    @State private var draft = ""
    @State private var listHeight: CGFloat = 0
    @FocusState private var inputFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack {
                Text("Don't forget it!")
                    .font(.system(size: 17, weight: .semibold))
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Menu {
                    Button("turn off ", action: quit)
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 22, height: 23)
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .accessibilityLabel("앱 메뉴")
            }

            if model.tasks.isEmpty {
                Text("Empty")
                    .font(.system(size: 15))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 46)
                    .onDisappear { listHeight = 0 }
            } else {
                taskList
            }

            if let message = model.errorMessage {
                Text(message)
                    .font(.system(size: 11))
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if composing {
                TextField("list it!", text: $draft)
                    .textFieldStyle(.roundedBorder)
                    .accessibilityIdentifier("task-input")
                    .focused($inputFocused)
                    .onSubmit(submit)
                    .onAppear { inputFocused = true }
            }

            HStack(spacing: 8) {
                if composing || model.editingID != nil {
                    Button(action: cancelEntry) {
                        Text("Cancel")
                            .font(.system(size: 13, weight: .semibold))
                            .padding(.vertical, 4)
                    }
                    .buttonStyle(.bordered)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    Spacer()
                }
                Button(action: primaryAction) {
                    Label(model.editingID == nil ? "Add" : "Save",
                          systemImage: model.editingID == nil ? "plus" : "checkmark")
                        .font(.system(size: 13, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4)
                }
                .buttonStyle(.borderedProminent)
                .tint(.blue)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .disabled(primaryActionDisabled)
                .accessibilityIdentifier(model.editingID == nil ? "add-task" : "save-task-edit")
            }
        }
        .padding(14)
        .frame(width: Self.width)
        .fixedSize(horizontal: true, vertical: true)
        .onChange(of: model.tasks.isEmpty) { isEmpty in
            if isEmpty { listHeight = 0 }
        }
        .onExitCommand { model.cancelEdit() }
    }

    private var taskList: some View {
        ScrollView {
            VStack(spacing: 0) {
                ForEach(Array(model.tasks.enumerated()), id: \.element.id) { index, task in
                    if index > 0 { Divider() }
                    TaskRow(number: index + 1, task: task, model: model, canStartEditing: !composing)
                }
            }
            .background {
                GeometryReader { geometry in
                    Color.clear.preference(key: TaskListHeightKey.self, value: geometry.size.height)
                }
            }
        }
        .frame(height: min(Self.maxListHeight, listHeight > 0 ? listHeight : CGFloat(model.tasks.count) * 41))
        .onPreferenceChange(TaskListHeightKey.self) { height in
            if height > 0 && abs(height - listHeight) > 0.5 { listHeight = height }
        }
    }

    private var primaryActionDisabled: Bool {
        if model.editingID != nil {
            return model.editedTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        return composing && draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func primaryAction() {
        if model.editingID != nil {
            model.saveEdit()
        } else if composing {
            submit()
        } else {
            composing = true
        }
    }

    private func submit() {
        guard model.add(draft) else { return }
        cancelEntry()
    }

    private func cancelEntry() {
        if model.cancelEdit() { return }
        inputFocused = false
        composing = false
        draft = ""
    }
}

private struct TaskListHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

private struct TaskRow: View {
    let number: Int
    let task: Todo
    @ObservedObject var model: TaskListModel
    let canStartEditing: Bool
    @State private var hovering = false
    @FocusState private var editFocused: Bool

    private var isEditing: Bool { model.editingID == task.id }

    var body: some View {
        HStack(spacing: 8) {
            Text("\(number).")
                .font(.system(size: 15, weight: .medium, design: .monospaced))
                .fixedSize(horizontal: true, vertical: false)
                .frame(minWidth: 23, alignment: .trailing)
                .accessibilityHidden(true)
            Group {
                if isEditing {
                    TextField("Edit task", text: $model.editedTitle)
                        .textFieldStyle(.roundedBorder)
                        .focused($editFocused)
                        .onAppear { editFocused = true }
                        .onSubmit { model.saveEdit() }
                        .accessibilityIdentifier("task-edit-field")
                } else {
                    Text(task.title)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                        .onTapGesture(count: 2, perform: startEditing)
                        .accessibilityAction(named: Text("할 일 수정"), startEditing)
                        .help("더블클릭하여 수정")
                }
            }
            .font(.system(size: 15, weight: .medium))
            .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: { model.complete(task) }) {
                Text("✔️")
                    .font(.system(size: 15))
                    .frame(width: 23, height: 23)

                    .frame(width: 34, height: 34)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(isEditing)
            .onHover { hovering = $0 }
            .accessibilityLabel("\(task.title) 완료")
            .help("완료")
        }
        .padding(.vertical, 3)
        .padding(.horizontal, 2)
    }

    private func startEditing() {
        if canStartEditing { model.beginEditing(task) }
    }
}

#if DEBUG
@MainActor
private struct TaskListPreview: View {
    @StateObject private var model: TaskListModel

    init(titles: [String]) {
        _model = StateObject(wrappedValue: TaskListModel(store: TaskStore(previewTitles: titles)))
    }

    var body: some View {
        VStack(alignment: .trailing, spacing: 6) {
            Image(nsImage: CounterArtwork.image(for: model.tasks.count))
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 6))

            PopoverView(model: model, quit: {})
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
        }
        .padding(12)
    }
}

@MainActor
struct PopoverViewPreviews: PreviewProvider {
    static var previews: some View {
        Group {
            TaskListPreview(titles: ["메일 답장하기", "책 빌리기", "장보기"])
                .previewDisplayName("할 일 3개")
            TaskListPreview(titles: [])
                .previewDisplayName("빈 목록")
        }
        .previewLayout(.sizeThatFits)
    }
}
#endif
