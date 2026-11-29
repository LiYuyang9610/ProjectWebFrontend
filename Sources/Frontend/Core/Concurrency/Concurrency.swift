/// Lets a non-Sendable value (e.g. a `JSObject`) cross a concurrency boundary.
///
/// `@unchecked Sendable`: wasm in the browser is single-threaded and every task runs on JavaScriptEventLoop.
struct UncheckedSendable<Value>: @unchecked Sendable {
    let value: Value

    init(_ value: Value) {
        self.value = value
    }
}

/// Thrown when an operation exceeds its time limit.
struct TimeoutError: Error {}

/// Runs an async operation with a time limit. The operation and a timer race as two child tasks
/// of the same task group; the first to finish decides the result and the other is cancelled
/// with the group (structured concurrency, nothing is left running in the background).
func withTimeout<T: Sendable>(
    _ duration: Duration,
    operation: @escaping @Sendable () async throws -> T
) async throws -> T {
    try await withThrowingTaskGroup(of: T.self) { group in
        group.addTask {
            try await operation()
        }
        group.addTask {
            try await Task.sleep(for: duration)
            throw TimeoutError()
        }
        defer { group.cancelAll() }
        guard let result = try await group.next() else {
            throw CancellationError()
        }
        return result
    }
}

/// Holds the latest task for one kind of operation: starting a new task cancels the previous one.
/// Used for "only the last one matters" user actions such as searching or switching stations.
///
/// `@unchecked Sendable`: wasm in the browser is single-threaded and every task runs on JavaScriptEventLoop.
final class LatestTask: @unchecked Sendable {
    private var task: Task<Void, Never>?

    func run(_ operation: @escaping @Sendable () async -> Void) {
        task?.cancel()
        task = Task {
            await operation()
        }
    }

    func cancel() {
        task?.cancel()
        task = nil
    }
}
