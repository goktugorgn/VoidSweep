import Foundation

public struct ReviewMarks: Sendable {
    private let groups: [DuplicateGroup]
    private let groupIndices: [URL: Int]
    private var keepers: [Int: URL] = [:]
    public private(set) var marked: Set<URL> = []

    public init(groups: [DuplicateGroup]) {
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
        groupIndices[id].map { groups[$0].id }
    }

    public func isKeeper(_ id: URL) -> Bool {
        guard let index = groupIndices[id] else { return false }
        return keepers[index] == id
    }

    public mutating func markAutomatically() {
        marked.removeAll(keepingCapacity: true)
        keepers.removeAll(keepingCapacity: true)
        for (index, group) in groups.enumerated() {
            guard let first = group.files.first else { continue }
            // These groups contain identical bytes, including resolution and embedded capture time.
            // Use the freshest filesystem modification time; preserve view order for exact ties.
            let newest = group.files.dropFirst().reduce(first) { best, candidate in
                let current = best.snapshot
                let next = candidate.snapshot
                return (next.modifiedSeconds, next.modifiedNanoseconds)
                    > (current.modifiedSeconds, current.modifiedNanoseconds) ? candidate : best
            }
            keep(newest.id, in: index)
        }
    }

    public mutating func preserve(_ id: URL) {
        guard let index = groupIndices[id] else { return }
        keep(id, in: index)
    }

    @discardableResult
    public mutating func mark(_ selection: Set<URL>) -> Int {
        let touchedGroups = Set(selection.compactMap { groupIndices[$0] })
        var keptCount = 0
        for index in touchedGroups {
            let files = groups[index].files.map(\.id)
            let selectedInGroup = selection.intersection(files)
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
        for file in groups[index].files where file.id != id {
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
