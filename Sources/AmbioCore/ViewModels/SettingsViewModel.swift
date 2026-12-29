// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

public struct SettingsUiState: Equatable, Sendable {
    public var hapticsEnabled: Bool = true
    public var chimeEnabled: Bool = true
    public var effectsEnabled: Bool = true
    public var breakSoundEnabled: Bool = false

    public init(
        hapticsEnabled: Bool = true,
        chimeEnabled: Bool = true,
        effectsEnabled: Bool = true,
        breakSoundEnabled: Bool = false
    ) {
        self.hapticsEnabled = hapticsEnabled
        self.chimeEnabled = chimeEnabled
        self.effectsEnabled = effectsEnabled
        self.breakSoundEnabled = breakSoundEnabled
    }
}

/// Mirrors upstream `SettingsViewModel.kt`.
@MainActor
public final class SettingsViewModel {
    public private(set) var uiState: SettingsUiState
    public var onStateChanged: ((SettingsUiState) -> Void)?
    private let preferencesRepository: PreferencesRepositoryProtocol

    public init(preferencesRepository: PreferencesRepositoryProtocol) {
        self.preferencesRepository = preferencesRepository
        let prefs = preferencesRepository.preferences
        self.uiState = SettingsUiState(
            hapticsEnabled: prefs.hapticsEnabled,
            chimeEnabled: prefs.chimeEnabled,
            effectsEnabled: prefs.effectsEnabled,
            breakSoundEnabled: prefs.breakSoundEnabled
        )
        preferencesRepository.onPreferencesChanged = { [weak self] updated in
            self?.apply(updated)
        }
    }

    private func apply(_ prefs: UserPreferences) {
        uiState = SettingsUiState(
            hapticsEnabled: prefs.hapticsEnabled,
            chimeEnabled: prefs.chimeEnabled,
            effectsEnabled: prefs.effectsEnabled,
            breakSoundEnabled: prefs.breakSoundEnabled
        )
        onStateChanged?(uiState)
    }

    public func onHapticsChanged(enabled: Bool) {
        preferencesRepository.setHapticsEnabled(enabled: enabled)
    }

    public func onChimeChanged(enabled: Bool) {
        preferencesRepository.setChimeEnabled(enabled: enabled)
    }

    public func onEffectsChanged(enabled: Bool) {
        preferencesRepository.setEffectsEnabled(enabled: enabled)
    }

    public func onBreakSoundChanged(enabled: Bool) {
        preferencesRepository.setBreakSoundEnabled(enabled: enabled)
    }
}
