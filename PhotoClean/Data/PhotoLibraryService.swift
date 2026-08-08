import AVFoundation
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
            assets.append(.init(id: asset.localIdentifier, kind: kind, creationDate: asset.creationDate, pixelWidth: asset.pixelWidth, pixelHeight: asset.pixelHeight, duration: asset.duration))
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
}

extension PhotoLibraryService: PHPhotoLibraryChangeObserver {
    nonisolated func photoLibraryDidChange(_ changeInstance: PHChange) {
        Task { @MainActor [weak self] in self?.onLibraryChanged?() }
    }
}
