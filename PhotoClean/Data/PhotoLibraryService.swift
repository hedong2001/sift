import AVFoundation
import ImageIO
import Photos
import PhotosUI
import UIKit

@MainActor final class PhotoLibraryService: NSObject {
    private let imageManager = PHCachingImageManager()
    var onLibraryChanged: (() -> Void)?

    override init() {
        super.init()
        PHPhotoLibrary.shared().register(self)
    }

    deinit { PHPhotoLibrary.shared().unregisterChangeObserver(self) }

    func authorizationStatus() -> LibraryAuthorization {
        mapAuthorization(PHPhotoLibrary.authorizationStatus(for: .readWrite))
    }

    func requestAuthorization() async -> LibraryAuthorization {
        let status: PHAuthorizationStatus = await withCheckedContinuation { continuation in
            PHPhotoLibrary.requestAuthorization(for: .readWrite) { status in
                continuation.resume(returning: status)
            }
        }
        return mapAuthorization(status)
    }

    private func mapAuthorization(_ status: PHAuthorizationStatus) -> LibraryAuthorization {
        switch status {
        case .notDetermined: .notDetermined
        case .authorized: .authorized
        case .limited: .limited
        case .denied: .denied
        case .restricted: .restricted
        @unknown default: .denied
        }
    }

    func fetchAssets() -> [MediaAsset] {
        let options = PHFetchOptions()
        options.predicate = NSPredicate(format: "mediaType == %d OR mediaType == %d", PHAssetMediaType.image.rawValue, PHAssetMediaType.video.rawValue)
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        let result = PHAsset.fetchAssets(with: options)
        var assets: [MediaAsset] = []
        result.enumerateObjects { asset, _, _ in
            let kind: MediaKind
            if asset.mediaType == .video { kind = .video }
            else if asset.mediaSubtypes.contains(.photoLive) { kind = .livePhoto }
            else { kind = .photo }
            let addedDate: Date?
            if #available(iOS 26, *) { addedDate = asset.addedDate }
            else { addedDate = nil }
            assets.append(.init(
                id: asset.localIdentifier,
                kind: kind,
                creationDate: asset.creationDate,
                pixelWidth: asset.pixelWidth,
                pixelHeight: asset.pixelHeight,
                duration: asset.duration,
                modificationDate: asset.modificationDate,
                addedDate: addedDate,
                latitude: asset.location?.coordinate.latitude,
                longitude: asset.location?.coordinate.longitude,
                isFavorite: asset.isFavorite,
                isHidden: asset.isHidden,
                hasAdjustments: asset.hasAdjustments,
                mediaSubtypes: self.subtypeNames(for: asset.mediaSubtypes)
            ))
        }
        return assets
    }

    func image(for id: String, targetSize: CGSize) async -> UIImage? {
        guard let asset = asset(for: id) else { return nil }
        let options = PHImageRequestOptions()
        options.deliveryMode = .highQualityFormat
        options.resizeMode = .fast
        options.isNetworkAccessAllowed = true
        return await withCheckedContinuation { (continuation: CheckedContinuation<UIImage?, Never>) in
            imageManager.requestImage(for: asset, targetSize: targetSize, contentMode: .aspectFit, options: options) { image, _ in
                continuation.resume(returning: image)
            }
        }
    }

    func playerItem(for id: String) async -> AVPlayerItem? {
        guard let asset = asset(for: id) else { return nil }
        let options = PHVideoRequestOptions()
        options.deliveryMode = .automatic
        options.isNetworkAccessAllowed = true
        return await withCheckedContinuation { (continuation: CheckedContinuation<AVPlayerItem?, Never>) in
            imageManager.requestPlayerItem(forVideo: asset, options: options) { item, _ in
                continuation.resume(returning: item)
            }
        }
    }

    func livePhoto(for id: String, targetSize: CGSize) async -> PHLivePhoto? {
        guard let asset = asset(for: id), asset.mediaSubtypes.contains(.photoLive) else { return nil }
        let options = PHLivePhotoRequestOptions()
        options.deliveryMode = .highQualityFormat
        options.isNetworkAccessAllowed = true
        return await withCheckedContinuation { continuation in
            imageManager.requestLivePhoto(
                for: asset,
                targetSize: targetSize,
                contentMode: .aspectFit,
                options: options
            ) { livePhoto, _ in
                continuation.resume(returning: livePhoto)
            }
        }
    }

    func captureMetadata(for id: String) async -> CaptureMetadata? {
        guard let asset = asset(for: id), asset.mediaType == .image else { return nil }
        let options = PHImageRequestOptions()
        options.deliveryMode = .highQualityFormat
        options.isNetworkAccessAllowed = true
        return await withCheckedContinuation { continuation in
            imageManager.requestImageDataAndOrientation(for: asset, options: options) { data, _, _, _ in
                guard let data, let imageSource = CGImageSourceCreateWithData(data as CFData, nil) else {
                    continuation.resume(returning: nil)
                    return
                }
                continuation.resume(returning: Self.captureMetadata(from: imageSource))
            }
        }
    }

    func resourceMetadata(for id: String) -> AssetResourceMetadata? {
        guard let asset = asset(for: id), let resource = preferredResource(for: asset) else { return nil }
        return AssetResourceMetadata(originalFilename: resource.originalFilename)
    }

    func thumbnail(for id: String) async -> UIImage? {
        await image(for: id, targetSize: CGSize(width: 260, height: 260))
    }

    func startCaching(ids: [String], targetSize: CGSize) {
        let assets = ids.compactMap(asset(for:))
        imageManager.startCachingImages(for: assets, targetSize: targetSize, contentMode: .aspectFit, options: nil)
    }

    func stopCaching() { imageManager.stopCachingImagesForAllAssets() }

    func delete(ids: Set<String>) async throws -> DeletionResult {
        let valid = ids.filter { asset(for: $0) != nil }
        let missing = ids.subtracting(valid)
        guard !valid.isEmpty else { return .init(deletedIDs: [], missingIDs: missing) }
        let assets = valid.compactMap(asset(for:))
        do {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                PHPhotoLibrary.shared().performChanges({
                    PHAssetChangeRequest.deleteAssets(assets as NSArray)
                }, completionHandler: { success, error in
                    if success { continuation.resume() }
                    else { continuation.resume(throwing: error ?? PhotoCleanError.deletionCancelled) }
                })
            }
            return .init(deletedIDs: Set(valid), missingIDs: missing)
        } catch let error as PhotoCleanError { throw error }
        catch { throw PhotoCleanError.deletionFailed(error.localizedDescription) }
    }

    func presentLimitedPicker() {
        guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first,
              let controller = scene.windows.first(where: { $0.isKeyWindow })?.rootViewController else { return }
        PHPhotoLibrary.shared().presentLimitedLibraryPicker(from: controller)
    }

    private func asset(for id: String) -> PHAsset? {
        PHAsset.fetchAssets(withLocalIdentifiers: [id], options: nil).firstObject
    }

    private func preferredResource(for asset: PHAsset) -> PHAssetResource? {
        let resources = PHAssetResource.assetResources(for: asset)
        let preferredTypes: [PHAssetResourceType] = asset.mediaType == .video
            ? [.fullSizeVideo, .video]
            : [.fullSizePhoto, .photo]
        return preferredTypes.lazy.compactMap { type in resources.first { $0.type == type } }.first ?? resources.first
    }

    private func subtypeNames(for subtypes: PHAssetMediaSubtype) -> [String] {
        var names: [String] = []
        if subtypes.contains(.photoPanorama) { names.append("全景") }
        if subtypes.contains(.photoHDR) { names.append("HDR") }
        if subtypes.contains(.photoScreenshot) { names.append("屏幕截图") }
        if subtypes.contains(.photoLive) { names.append("实况照片") }
        if subtypes.contains(.photoDepthEffect) { names.append("人像") }
        if subtypes.contains(.spatialMedia) { names.append("空间媒体") }
        if subtypes.contains(.videoStreamed) { names.append("流媒体视频") }
        if subtypes.contains(.videoHighFrameRate) { names.append("慢动作") }
        if subtypes.contains(.videoTimelapse) { names.append("延时摄影") }
        if subtypes.contains(.videoScreenRecording) { names.append("屏幕录制") }
        if subtypes.contains(.videoCinematic) { names.append("电影效果") }
        return names
    }

    private nonisolated static func captureMetadata(from imageSource: CGImageSource) -> CaptureMetadata? {
        guard let properties = CGImageSourceCopyPropertiesAtIndex(imageSource, 0, nil) as? [CFString: Any] else { return nil }
        let tiff = properties[kCGImagePropertyTIFFDictionary] as? [CFString: Any]
        let exif = properties[kCGImagePropertyExifDictionary] as? [CFString: Any]

        let make = tiff?[kCGImagePropertyTIFFMake] as? String
        let model = tiff?[kCGImagePropertyTIFFModel] as? String
        let camera = [make, model]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: " ")

        let aperture = number(exif?[kCGImagePropertyExifFNumber]).map { String(format: "ƒ/%.1f", $0) }
        let exposureTime = number(exif?[kCGImagePropertyExifExposureTime]).map(formattedShutterSpeed)
        let iso = (exif?[kCGImagePropertyExifISOSpeedRatings] as? [NSNumber])?.first.map { "ISO \($0.intValue)" }
        let focalLength = number(exif?[kCGImagePropertyExifFocalLength]).map { String(format: "%.1f mm", $0) }
        let lens = exif?[kCGImagePropertyExifLensModel] as? String

        let metadata = CaptureMetadata(
            camera: camera.isEmpty ? nil : camera,
            lens: lens?.trimmingCharacters(in: .whitespacesAndNewlines),
            aperture: aperture,
            shutterSpeed: exposureTime,
            iso: iso,
            focalLength: focalLength
        )
        return metadata.hasDetails ? metadata : nil
    }

    private nonisolated static func number(_ value: Any?) -> Double? {
        if let number = value as? NSNumber { return number.doubleValue }
        if let value = value as? Double { return value }
        return nil
    }

    private nonisolated static func formattedShutterSpeed(_ seconds: Double) -> String {
        guard seconds > 0 else { return "0 秒" }
        if seconds < 1 { return "1/\(Int((1 / seconds).rounded())) 秒" }
        return String(format: "%.1f 秒", seconds)
    }
}

extension PhotoLibraryService: PHPhotoLibraryChangeObserver {
    nonisolated func photoLibraryDidChange(_ changeInstance: PHChange) {
        Task { @MainActor [weak self] in self?.onLibraryChanged?() }
    }
}
