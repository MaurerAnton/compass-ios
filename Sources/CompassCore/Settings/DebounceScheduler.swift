// SPDX-License-Identifier: GPL-3.0-only
// Testable debounce scheduler used by ViewModels for settings and sensor accuracy debouncing.

import Foundation

/// Schedules cancellable delayed callbacks so ViewModels can debounce setting writes
/// and sensor accuracy updates deterministically in both production and unit tests.
public protocol DebounceScheduler: AnyObject {
    @discardableResult
    func schedule(after delay: TimeInterval, action: @escaping () -> Void) -> UUID
    func cancel(_ id: UUID)
}

/// Production scheduler backed by `DispatchWorkItem` on the main queue.
public final class DispatchDebounceScheduler: DebounceScheduler {
    private let queue: DispatchQueue
    private let lock = NSLock()
    private var items: [UUID: DispatchWorkItem] = [:]

    public init(queue: DispatchQueue = .main) {
        self.queue = queue
    }

    @discardableResult
    public func schedule(after delay: TimeInterval, action: @escaping () -> Void) -> UUID {
        let id = UUID()
        let work = DispatchWorkItem { [weak self] in
            self?.lock.lock()
            self?.items.removeValue(forKey: id)
            self?.lock.unlock()
            action()
        }
        lock.lock()
        items[id] = work
        lock.unlock()
        queue.asyncAfter(deadline: .now() + max(0, delay), execute: work)
        return id
    }

    public func cancel(_ id: UUID) {
        lock.lock()
        let work = items.removeValue(forKey: id)
        lock.unlock()
        work?.cancel()
    }
}

/// Deterministic manual scheduler for tests: advances virtual time instantly.
public final class ManualDebounceScheduler: DebounceScheduler {
    private struct Entry {
        let id: UUID
        let dueTime: TimeInterval
        let order: Int
        let action: () -> Void
    }

    private var now: TimeInterval = 0
    private var entries: [Entry] = []
    private var nextOrder: Int = 0

    public init() {}

    @discardableResult
    public func schedule(after delay: TimeInterval, action: @escaping () -> Void) -> UUID {
        let id = UUID()
        let entry = Entry(
            id: id,
            dueTime: now + max(0, delay),
            order: nextOrder,
            action: action
        )
        nextOrder += 1
        entries.append(entry)
        return id
    }

    public func cancel(_ id: UUID) {
        entries.removeAll { $0.id == id }
    }

    /// Advances virtual time by `interval` seconds and executes all callbacks due within that span.
    public func advance(by interval: TimeInterval) {
        now += max(0, interval)
        fireDueEntries()
    }

    /// Executes all currently scheduled callbacks regardless of their due time.
    public func flushAll() {
        while !entries.isEmpty {
            entries.sort { ($0.dueTime, $0.order) < ($1.dueTime, $1.order) }
            let next = entries.removeFirst()
            now = max(now, next.dueTime)
            next.action()
        }
    }

    private func fireDueEntries() {
        while true {
            entries.sort { ($0.dueTime, $0.order) < ($1.dueTime, $1.order) }
            guard let first = entries.first, first.dueTime <= now else { break }
            entries.removeFirst()
            first.action()
        }
    }
}
