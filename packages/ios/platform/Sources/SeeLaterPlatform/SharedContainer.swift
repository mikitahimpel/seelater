import Foundation

public enum SharedContainer {
    public static func directory(appGroupID: String, named name: String)
        throws(SharedContainerError) -> URL
    {
        let files = FileManager.default
        let root = files.containerURL(forSecurityApplicationGroupIdentifier: appGroupID)
        guard let root else {
            throw .unavailable(appGroupID)
        }
        let directory = root.appending(path: name, directoryHint: .isDirectory)
        do {
            try files.createDirectory(at: directory, withIntermediateDirectories: true)
        } catch {
            throw .cannotCreate(directory.path())
        }
        return directory
    }
}

public enum SharedContainerError: Error, Equatable, Sendable {
    case unavailable(String)
    case cannotCreate(String)
}
