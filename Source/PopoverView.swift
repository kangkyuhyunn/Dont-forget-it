import SwiftUI

@MainActor
final class TaskListModel: ObservableObject {
    @Published private(set) var tasks: [Todo]
    @Published private(set) var errorMessage: String?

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

    private func refresh(saved: Bool) {
        errorMessage = store.errorMessage
        if saved {
            tasks = store.tasks
            onCountChange?(tasks.count)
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
                if composing {
                    Button("Cancel", action: cancel)
                    Spacer()
                }
                Button(action: addPressed) {
                    Label("Add", systemImage: "plus")
                        .font(.system(size: 13, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4)
                }
                .buttonStyle(.borderedProminent)
                .tint(.blue)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .disabled(composing && draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .accessibilityIdentifier("add-task")
            }
        }
        .padding(14)
        .frame(width: Self.width)
        .fixedSize(horizontal: true, vertical: true)
        .onChange(of: model.tasks.isEmpty) { isEmpty in
            if isEmpty { listHeight = 0 }
        }
    }

    private var taskList: some View {
        ScrollView {
            VStack(spacing: 0) {
                ForEach(Array(model.tasks.enumerated()), id: \.element.id) { index, task in
                    if index > 0 { Divider() }
                    TaskRow(number: index + 1, task: task) { model.complete(task) }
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

    private func addPressed() {
        if composing {
            submit()
        } else {
            composing = true
        }
    }

    private func submit() {
        guard model.add(draft) else { return }
        cancel()
    }

    private func cancel() {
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
    let complete: () -> Void
    @State private var hovering = false

    var body: some View {
        HStack(spacing: 8) {
            Text("\(number).")
                .font(.system(size: 15, weight: .medium, design: .monospaced))
                .fixedSize(horizontal: true, vertical: false)
                .frame(minWidth: 23, alignment: .trailing)
                .accessibilityHidden(true)
            Text(task.title)
                .font(.system(size: 15, weight: .medium))
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: complete) {
                Text("✔️")
                    .font(.system(size: 15))
                    .frame(width: 23, height: 23)

                    .frame(width: 34, height: 34)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .onHover { hovering = $0 }
            .accessibilityLabel("\(task.title) 완료")
            .help("완료")
        }
        .padding(.vertical, 3)
        .padding(.horizontal, 2)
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
