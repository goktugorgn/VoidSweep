import Foundation

public struct ReviewMarks: Sendable {
    private let groups: [DuplicateGroup]
    private let groupIndices: [URL: Int]
    private var keepers: [Int: URL] = [:]
    public private(set) var marked: Set<URL> = []

    public private(set) var locked: Set<URL>

    public init(groups: [DuplicateGroup], locked: Set<URL> = []) {
        self.locked = locked
        self.groups = groups
        var indices: [URL: Int] = [:]
        for (index, group) in groups.enumerated() {
            for file in group.files {
                indices[file.id] = index
            }
        }
        groupIndices = indices
    }

    public func groupID(for id: URL) -> String? {
        group(for: id)?.id
    }

    public func group(for id: URL) -> DuplicateGroup? {
        groupIndices[id].map { groups[$0] }
    }

    public func isKeeper(_ id: URL) -> Bool {
        guard let index = groupIndices[id] else { return false }
        return locked.contains(id) || keepers[index] == id
    }

    public mutating func markAutomatically() {
        for (index, group) in groups.enumerated() {
            guard let first = group.files.first else { continue }
            if let protected = group.files.first(where: { locked.contains($0.id) }) {
                keep(protected.id, in: index)
                continue
            }
            let best = group.files.dropFirst().reduce(first) { best, candidate in
                DuplicateGroup.prefer(candidate, over: best) ? candidate : best
            }
            keep(best.id, in: index)
        }
    }

    public mutating func preserve(_ id: URL) {
        guard let index = groupIndices[id] else { return }
        locked.insert(id)
        keep(id, in: index)
    }

    public mutating func unlock(_ id: URL) {
        guard let index = groupIndices[id], locked.remove(id) != nil else { return }
        // Unlocking alone must never schedule a file for removal.
        updateKeeper(in: index)
    }

    public mutating func clearMarks() {
        marked.removeAll()
        keepers.removeAll()
    }

    @discardableResult
    public mutating func mark(_ selection: Set<URL>) -> Int {
        let touchedGroups = Set(selection.compactMap { groupIndices[$0] })
        var keptCount = 0
        for index in touchedGroups {
            let files = groups[index].files.map(\.id)
            let selectedInGroup = selection.intersection(files).subtracting(locked)
            let unmarkedFiles = files.filter { !marked.contains($0) }
            if unmarkedFiles.allSatisfy(selectedInGroup.contains), let keeper = unmarkedFiles.first {
                marked.formUnion(selectedInGroup.subtracting([keeper]))
                keptCount += 1
            } else {
                marked.formUnion(selectedInGroup)
            }
            updateKeeper(in: index)
        }
        return keptCount
    }

    public mutating func unmark(_ selection: Set<URL>) {
        marked.subtract(selection)
        for index in Set(selection.compactMap { groupIndices[$0] }) {
            updateKeeper(in: index)
        }
    }

    private mutating func keep(_ id: URL, in index: Int) {
        marked.remove(id)
        for file in groups[index].files where file.id != id && !locked.contains(file.id) {
            marked.insert(file.id)
        }
        keepers[index] = id
    }

    private mutating func updateKeeper(in index: Int) {
        var remaining: URL?
        for file in groups[index].files where !marked.contains(file.id) {
            if remaining != nil {
                remaining = nil
                break
            }
            remaining = file.id
        }
        keepers[index] = remaining
    }
}
