import SwiftUI

/// The To-dos tab: a box to type in, then the list.
struct TodoView: View {
    @ObservedObject var todos: TodoList
    /// Tells the island whether you're typing, so it stays open.
    let onTyping: (Bool) -> Void
    let onEscape: () -> Void

    @State private var draft = ""
    @FocusState private var isTyping: Bool

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                TextField("Add a to-do", text: $draft)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .focused($isTyping)
                    .onSubmit {
                        if todos.add(draft) { draft = "" }
                        // Stay in the box, ready for the next one.
                        isTyping = true
                    }
                    .onExitCommand(perform: onEscape)
                    .padding(.horizontal, 12)
                    .frame(height: 28)
                    .background(Capsule().fill(.white.opacity(0.12)))
                if todos.hasDone {
                    PillButton(title: "Clear done") {
                        withAnimation(IslandMetrics.spring) { todos.clearDone() }
                    }
                }
            }
            if todos.items.isEmpty {
                Text("Nothing to do")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.4))
                    .frame(maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 2) {
                        ForEach(todos.items) { TodoRow(todo: $0, todos: todos) }
                    }
                }
                .scrollIndicators(.never)
            }
        }
        .padding(.horizontal, 28)
        .padding(.top, 10)
        .padding(.bottom, 12)
        .onChange(of: isTyping) { _, isTyping in onTyping(isTyping) }
        .onDisappear { onTyping(false) }
    }
}

private struct TodoRow: View {
    let todo: Todo
    let todos: TodoList
    @State private var isHovering = false

    var body: some View {
        HStack(spacing: 8) {
            Button {
                withAnimation(.easeOut(duration: 0.15)) { todos.toggle(todo) }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: todo.isDone ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(todo.isDone ? .green : .white.opacity(0.5))
                    Text(todo.title)
                        .strikethrough(todo.isDone)
                        .foregroundStyle(.white.opacity(todo.isDone ? 0.45 : 1))
                        .lineLimit(1)
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(todo.isDone ? "Done" : "Not done")
            if isHovering {
                RemoveButton(label: "Delete") {
                    withAnimation(IslandMetrics.spring) { todos.remove(todo) }
                }
            }
        }
        .font(.system(size: 13, weight: .medium, design: .rounded))
        .frame(height: 24)
        .onHover { isHovering = $0 }
    }
}
