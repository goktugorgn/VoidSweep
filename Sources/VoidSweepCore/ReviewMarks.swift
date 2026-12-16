import Foundation

public struct ReviewMarks: Sendable {
    private let groups: [DuplicateGroup]
    private let groupIndices: [URL: Int]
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
        }
        return keptCount
    }

    public mutating func unmark(_ selection: Set<URL>) {
        marked.subtract(selection)
    }
}
