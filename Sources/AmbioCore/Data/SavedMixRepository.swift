// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// Manages user-created soundscape mix presets backed by JSON persistence.
public final class SavedMixRepository {
    private let storageURL: URL
    private let defaults: UserDefaults
    private let builtInKey = "ambio.saved_mix_builtin_overrides"
    private let userMixesKey = "ambio.saved_mix_user_items"
    private let deletedBuiltInKey = "ambio.saved_mix_deleted_builtin_ids"

    public init(storageURL: URL? = nil, defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let storageURL {
            self.storageURL = storageURL
        } else {
            let base = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
                ?? FileManager.default.temporaryDirectory
            self.storageURL = base.appendingPathComponent("ambio_saved_mixes.json")
        }
    }

    public func loadAll() -> [SavedMix] {
        let deletedIds = Set(defaults.stringArray(forKey: deletedBuiltInKey) ?? [])
        let builtIn = SavedMix.builtInPresets.filter { !deletedIds.contains($0.id.uuidString) }
        let user = loadUserMixes()
        return builtIn + user
    }

    public func save(name: String, encodedMix: String) -> SavedMix {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalName = trimmed.isEmpty ? "My Mix" : trimmed
        let mix = SavedMix(name: finalName, encodedMix: encodedMix, isBuiltIn: false)
        var items = loadUserMixes()
        items.append(mix)
        persistUserMixes(items)
        return mix
    }

    public func rename(id: UUID, newName: String) -> Bool {
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        var items = loadUserMixes()
        guard let idx = items.firstIndex(where: { $0.id == id }) else { return false }
        items[idx].name = trimmed
        persistUserMixes(items)
        return true
    }

    public func delete(id: UUID) -> Bool {
        var items = loadUserMixes()
        if let idx = items.firstIndex(where: { $0.id == id }) {
            items.remove(at: idx)
            persistUserMixes(items)
            return true
        }
        if SavedMix.builtInPresets.contains(where: { $0.id == id }) {
            var deleted = defaults.stringArray(forKey: deletedBuiltInKey) ?? []
            if !deleted.contains(id.uuidString) {
                deleted.append(id.uuidString)
                defaults.set(deleted, forKey: deletedBuiltInKey)
            }
            return true
        }
        return false
    }

    public func restoreBuiltInPresets() {
        defaults.removeObject(forKey: deletedBuiltInKey)
        defaults.removeObject(forKey: builtInKey)
    }

    private func loadUserMixes() -> [SavedMix] {
        guard let data = try? Data(contentsOf: storageURL),
              let decoded = try? JSONDecoder().decode([SavedMix].self, from: data)
        else {
            return []
        }
        return decoded
    }

    private func persistUserMixes(_ items: [SavedMix]) {
        if let data = try? JSONEncoder().encode(items) {
            try? data.write(to: storageURL, options: .atomic)
        }
    }
}
