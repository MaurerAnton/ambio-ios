// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

public struct MixesUiState: Equatable, Sendable {
    public var presets: [SavedMix] = []
    public var lastAppliedPresetName: String? = nil

    public init() {}
}

/// Manages saved soundscape mix presets library (create, rename, apply, delete).
@MainActor
public final class MixesViewModel {
    public private(set) var uiState: MixesUiState = MixesUiState()
    public var onStateChanged: ((MixesUiState) -> Void)?

    private let repository: SavedMixRepository

    public init(repository: SavedMixRepository) {
        self.repository = repository
        reload()
    }

    public func reload() {
        uiState.presets = repository.loadAll()
        onStateChanged?(uiState)
    }

    @discardableResult
    public func saveMix(name: String, encodedMix: String) -> SavedMix {
        let created = repository.save(name: name, encodedMix: encodedMix)
        reload()
        return created
    }

    @discardableResult
    public func renameMix(id: UUID, newName: String) -> Bool {
        let success = repository.rename(id: id, newName: newName)
        if success { reload() }
        return success
    }

    @discardableResult
    public func deleteMix(id: UUID) -> Bool {
        let success = repository.delete(id: id)
        if success { reload() }
        return success
    }

    public func markApplied(_ preset: SavedMix) {
        uiState.lastAppliedPresetName = preset.name
        onStateChanged?(uiState)
    }

    public func restoreBuiltIns() {
        repository.restoreBuiltInPresets()
        reload()
    }
}
