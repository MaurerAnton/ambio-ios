// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import AVFoundation

/// Metadata describing one validated bundled audio file.
public struct AudioAssetReport: Equatable, Sendable {
    public let resourceName: String
    public let fileURL: URL
    public let durationSeconds: Double
    public let sampleRate: Double
    public let channelCount: Int
    public let fileSizeBytes: Int64
    public let isReadable: Bool

    public init(
        resourceName: String,
        fileURL: URL,
        durationSeconds: Double,
        sampleRate: Double,
        channelCount: Int,
        fileSizeBytes: Int64,
        isReadable: Bool
    ) {
        self.resourceName = resourceName
        self.fileURL = fileURL
        self.durationSeconds = durationSeconds
        self.sampleRate = sampleRate
        self.channelCount = channelCount
        self.fileSizeBytes = fileSizeBytes
        self.isReadable = isReadable
    }

    public var isLoopableAmbient: Bool {
        isReadable && durationSeconds >= 10.0 && channelCount >= 1 && sampleRate >= 22050.0
    }

    public var isShortChime: Bool {
        isReadable && durationSeconds > 0.05 && durationSeconds <= 10.0
    }
}

/// Verifies integrity and decodability of all bundled AVFoundation audio assets using `AVAudioFile`.
public enum AudioDiagnostics {
    /// The 12 ambient loop resource names required by `SoundCatalogue`.
    public static let requiredAmbientNames: [String] = SoundCatalogue.all.map(\.audioResourceName)

    /// The 2 completion chime resource names.
    public static let requiredChimeNames: [String] = [
        ChimeResource.timerChime.rawValue,
        ChimeResource.successChime.rawValue
    ]

    public static let allRequiredResourceNames: [String] = requiredAmbientNames + requiredChimeNames

    /// Inspects a single audio file using `AVAudioFile` and returns a validation report.
    public static func inspect(resourceName: String, bundle: Bundle? = nil) -> AudioAssetReport? {
        guard let url = AudioResourceLocator.url(for: resourceName, bundle: bundle) else {
            return nil
        }
        let attrs = (try? FileManager.default.attributesOfItem(atPath: url.path)) ?? [:]
        let fileSize = (attrs[.size] as? NSNumber)?.int64Value ?? 0
        do {
            let file = try AVAudioFile(forReading: url)
            let format = file.processingFormat
            let sampleRate = format.sampleRate
            let channels = Int(format.channelCount)
            let duration = sampleRate > 0 ? Double(file.length) / sampleRate : 0
            return AudioAssetReport(
                resourceName: resourceName,
                fileURL: url,
                durationSeconds: duration,
                sampleRate: sampleRate,
                channelCount: channels,
                fileSizeBytes: fileSize,
                isReadable: true
            )
        } catch {
            return AudioAssetReport(
                resourceName: resourceName,
                fileURL: url,
                durationSeconds: 0,
                sampleRate: 0,
                channelCount: 0,
                fileSizeBytes: fileSize,
                isReadable: false
            )
        }
    }

    /// Inspects every required bundled audio resource (12 loops + 2 chimes).
    public static func inspectAllRequired(bundle: Bundle? = nil) -> [AudioAssetReport] {
        allRequiredResourceNames.compactMap { inspect(resourceName: $0, bundle: bundle) }
    }
}
