import AVKit
import Combine
import MapKit
import PhotosUI
import SwiftUI

private enum Brand {
    static let ink = Color(red: 22 / 255, green: 50 / 255, blue: 79 / 255)
    static let lake = Color(red: 57 / 255, green: 121 / 255, blue: 246 / 255)
    static let mint = Color(red: 191 / 255, green: 230 / 255, blue: 208 / 255)
    static let paper = Color(red: 244 / 255, green: 243 / 255, blue: 239 / 255)
}

struct RootView: View {
    @EnvironmentObject private var model: AppViewModel
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            switch model.route {
            case .onboarding: OnboardingView()
            case .blocked: PermissionBlockedView()
            case .home: HomeView()
            case .review: ReviewView()
            case .deletionReview: DeletionReviewView()
            case .completion: CompletionView()
            }
        }
        .tint(Brand.lake)
        .onChange(of: scenePhase) { _, phase in if phase == .active { model.refreshAuthorization() } }
        .alert("无法完成操作", isPresented: Binding(get: { model.errorMessage != nil }, set: { if !$0 { model.dismissError() } })) {
            Button("知道了", role: .cancel) { model.dismissError() }
        } message: { Text(model.errorMessage ?? "") }
    }
}

private struct OnboardingView: View {
    @EnvironmentObject private var model: AppViewModel

    var body: some View {
        ZStack {
            Brand.paper.ignoresSafeArea()
            Circle()
                .fill(Brand.mint.opacity(0.45))
                .frame(width: 260, height: 260)
                .blur(radius: 2)
                .offset(x: 150, y: -330)

            VStack(spacing: 0) {
                Spacer()
                PhotoStackMark(size: 132)
                    .padding(.bottom, 34)
                Text("给相册留一点呼吸")
                    .font(.system(size: 34, weight: .bold, design: .serif))
                    .multilineTextAlignment(.center)
                Text("随机重逢照片和视频，轻轻一滑完成取舍。删除前，你还会再确认一次。")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 14)
                Spacer()
                Button { model.requestAccess() } label: {
                    Text("开始整理")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .tint(Brand.lake)
                Text("照片与视频只在这台 iPhone 上处理")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.top, 12)
            }
            .padding(24)
        }
    }
}

private struct PermissionBlockedView: View {
    @EnvironmentObject private var model: AppViewModel

    var body: some View {
        ZStack {
            Brand.paper.ignoresSafeArea()
            VStack(spacing: 18) {
                Spacer()
                ZStack {
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .fill(.white)
                        .shadow(color: Brand.ink.opacity(0.08), radius: 24, y: 12)
                    Image(systemName: "photo.badge.exclamationmark")
                        .font(.system(size: 42, weight: .medium))
                        .foregroundStyle(Brand.ink)
                }
                .frame(width: 116, height: 116)
                Text("需要相册访问权限")
                    .font(.title2.weight(.semibold))
                Text("PhotoClean 只会查看你允许访问的内容；真正删除前，App 和系统都会再次请你确认。")
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer()
                Button("前往设置") { model.openSettings() }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .tint(Brand.lake)
                    .frame(maxWidth: .infinity)
                Button("重新检查") { model.refreshAuthorization() }
                    .buttonStyle(.bordered)
                    .frame(maxWidth: .infinity)
            }
            .padding(24)
        }
    }
}

private struct HomeView: View {
    @EnvironmentObject private var model: AppViewModel
    @State private var showSettings = false

    var body: some View {
        NavigationStack {
            ZStack {
                Color(.systemGroupedBackground).ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        HomeHeader { showSettings = true }
                        LibraryHeroCard()

                        SectionLabel(title: "媒体库", detail: "你允许访问的内容")
                        HStack(spacing: 12) {
                            MediaMetricCard(
                                icon: "photo",
                                title: "照片",
                                count: model.libraryMetrics.photoCount,
                                storage: model.estimatedPhotoStorage,
                                tint: Brand.lake
                            )
                            MediaMetricCard(
                                icon: "video",
                                title: "视频",
                                count: model.libraryMetrics.videoCount,
                                storage: model.estimatedVideoStorage,
                                tint: Brand.ink
                            )
                        }

                        CleanupAchievementCard()
                        ReviewProgressCard()

                        if model.authorization == .limited {
                            LimitedAccessCard()
                        }

                        Label("空间为本机估算值；内容永久移出“最近删除”后才会真正释放空间。", systemImage: "info.circle")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 4)
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 12)
                    .padding(.bottom, model.hasSavedSession ? 170 : 116)
                }
            }
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 8) {
                    if model.hasSavedSession {
                        Button { model.continueSession() } label: {
                            Label("继续上次回顾", systemImage: "play.fill")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(Brand.lake)
                        .controlSize(.large)
                        Button { model.startNewSession() } label: {
                            Label("开始新一轮", systemImage: "shuffle")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.large)
                    } else {
                        Button { model.startNewSession() } label: {
                            Label("随机回顾 \(model.sessionSize) 项", systemImage: "shuffle")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(Brand.lake)
                        .controlSize(.large)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
                .background(.bar)
            }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showSettings) { SettingsView() }
        }
    }
}

private struct HomeHeader: View {
    let openSettings: () -> Void

    var body: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 4) {
                Text("PhotoClean")
                    .font(.largeTitle.bold())
                Text("从记忆里，留下一点空间")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button(action: openSettings) {
                Image(systemName: "slider.horizontal.3")
                    .font(.headline)
                    .foregroundStyle(Brand.ink)
                    .frame(width: 44, height: 44)
                    .background(.background, in: Circle())
            }
            .accessibilityLabel("设置")
        }
    }
}

private struct LibraryHeroCard: View {
    @EnvironmentObject private var model: AppViewModel

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            LinearGradient(
                colors: [Brand.ink, Color(red: 25 / 255, green: 73 / 255, blue: 128 / 255), Brand.lake.opacity(0.92)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            Circle()
                .fill(Brand.mint.opacity(0.16))
                .frame(width: 220, height: 220)
                .blur(radius: 2)
                .offset(x: 70, y: 80)

            VStack(alignment: .leading, spacing: 0) {
                Text("相册概览")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white.opacity(0.72))
                Text(model.estimatedLibraryStorage)
                    .font(.system(size: 43, weight: .semibold, design: .serif))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .padding(.top, 8)
                Text("估算占用空间")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.68))
                    .padding(.top, 3)
                Spacer()
                HStack(spacing: 8) {
                    Image(systemName: "photo.stack")
                    Text("\(model.libraryMetrics.totalCount) 项可回顾媒体")
                }
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.white)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(24)

            PhotoStackMark(size: 92)
                .padding(.trailing, 24)
                .padding(.bottom, 18)
        }
        .frame(height: 232)
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .shadow(color: Brand.ink.opacity(0.18), radius: 24, y: 14)
    }
}

private struct SectionLabel: View {
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).font(.headline)
            Spacer()
            Text(detail).font(.caption).foregroundStyle(.secondary)
        }
        .padding(.horizontal, 2)
        .padding(.bottom, -10)
    }
}

private struct MediaMetricCard: View {
    let icon: String
    let title: String
    let count: Int
    let storage: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Image(systemName: icon)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(tint)
                    .frame(width: 34, height: 34)
                    .background(tint.opacity(0.11), in: Circle())
                Spacer()
                Text(storage)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
            }
            Text("\(count)")
                .font(.system(size: 27, weight: .semibold))
                .monospacedDigit()
            Text(title)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(.background, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

private struct CleanupAchievementCard: View {
    @EnvironmentObject private var model: AppViewModel

    var body: some View {
        HStack(spacing: 16) {
            ZStack {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Brand.mint.opacity(0.52))
                Image(systemName: "sparkles")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Brand.ink)
            }
            .frame(width: 58, height: 58)

            VStack(alignment: .leading, spacing: 4) {
                Text("清理成果")
                    .font(.headline)
                Text("已整理 \(model.cleanupStats.deletedItemCount) 项 · \(model.cleanupStats.cleanupSessions) 轮")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text("最近：\(model.lastCleanupText)")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 3) {
                Text(model.reclaimedStorage)
                    .font(.headline)
                    .monospacedDigit()
                Text("预计释放")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(18)
        .background(.background, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

private struct ReviewProgressCard: View {
    @EnvironmentObject private var model: AppViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("回顾进度")
                        .font(.headline)
                    Text("每轮随机遇见 \(model.sessionSize) 项")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text("\(Int(model.reviewFraction * 100))%")
                    .font(.title3.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(Brand.lake)
            }
            ProgressView(value: model.reviewFraction)
                .tint(Brand.lake)
            HStack {
                Text("已回顾 \(model.reviewedCount) 项")
                Spacer()
                Text("共 \(model.libraryMetrics.totalCount) 项")
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .padding(18)
        .background(.background, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

private struct LimitedAccessCard: View {
    @EnvironmentObject private var model: AppViewModel

    var body: some View {
        Button { model.manageLimitedPhotos() } label: {
            HStack(spacing: 14) {
                Image(systemName: "lock.fill")
                    .foregroundStyle(Brand.ink)
                    .frame(width: 40, height: 40)
                    .background(Brand.mint.opacity(0.55), in: Circle())
                VStack(alignment: .leading, spacing: 3) {
                    Text("当前为有限访问")
                        .font(.headline)
                        .foregroundStyle(.primary)
                    Text("管理 PhotoClean 可以回顾的照片")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.tertiary)
            }
            .padding(16)
            .background(Brand.mint.opacity(0.22), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

private struct PhotoStackMark: View {
    let size: CGFloat

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.18, style: .continuous)
                .fill(Brand.mint)
                .frame(width: size * 0.82, height: size * 0.72)
                .rotationEffect(.degrees(-8))
                .offset(x: -size * 0.07, y: -size * 0.04)
            ZStack {
                RoundedRectangle(cornerRadius: size * 0.18, style: .continuous)
                    .fill(Brand.paper)
                GeometryReader { proxy in
                    let width = proxy.size.width
                    let height = proxy.size.height
                    Circle()
                        .fill(Brand.ink)
                        .frame(width: width * 0.15, height: width * 0.15)
                        .position(x: width * 0.31, y: height * 0.31)
                    Path { path in
                        path.move(to: CGPoint(x: 0, y: height * 0.76))
                        path.addQuadCurve(
                            to: CGPoint(x: width, y: height * 0.67),
                            control: CGPoint(x: width * 0.58, y: height * 0.38)
                        )
                        path.addLine(to: CGPoint(x: width, y: height))
                        path.addLine(to: CGPoint(x: 0, y: height))
                        path.closeSubpath()
                    }
                    .fill(Brand.ink)
                }
                .clipShape(RoundedRectangle(cornerRadius: size * 0.18, style: .continuous))
            }
            .frame(width: size * 0.82, height: size * 0.72)
            .rotationEffect(.degrees(5))
            .offset(x: size * 0.07, y: size * 0.05)
            .shadow(color: Brand.ink.opacity(0.14), radius: size * 0.08, y: size * 0.05)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

private struct ReviewView: View {
    @EnvironmentObject private var model: AppViewModel
    @State private var drag = CGSize.zero
    @State private var detailsAsset: MediaAsset?
    @State private var videoProgress = 0.0
    @State private var videoDuration = 0.0
    @State private var videoSeekTarget: Double?

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if let asset = model.currentAsset {
                ZoomableMedia(
                    onReviewDragChanged: { drag = $0 },
                    onReviewDragEnded: { translation in
                        model.handleDrag(translation)
                        withAnimation(.snappy) { drag = .zero }
                    }
                ) {
                    media(asset)
                }
                .id(asset.id)
                .offset(drag)

                VStack(spacing: 0) {
                    HStack {
                        Button { model.endSession() } label: { ReviewControl(symbol: "xmark") }
                            .accessibilityLabel("结束回顾")
                        Spacer()
                        VStack(spacing: 2) {
                            Text(asset.formattedDate)
                            Text("\(model.progress) / \(model.totalCount)")
                                .monospacedDigit()
                        }
                        .font(.caption)
                        .foregroundStyle(.white)
                        Spacer()
                        Label("\(model.deletionAssets.count)", systemImage: "trash")
                            .font(.caption)
                            .foregroundStyle(.white)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 10)

                    Spacer()

                    dragIndicator

                    Spacer()
                    if asset.isVideo, videoDuration > 0 {
                        VideoProgressBar(
                            progress: $videoProgress,
                            duration: videoDuration,
                            onSeek: { videoSeekTarget = $0 }
                        )
                        .padding(.horizontal, 24)
                        .padding(.bottom, 14)
                    }
                    HStack(spacing: 14) {
                        if asset.isVideo {
                            Button { model.toggleMute() } label: {
                                ReviewControl(symbol: model.session?.muted == true ? "speaker.slash" : "speaker.wave.2")
                            }
                            .accessibilityLabel(model.session?.muted == true ? "打开声音" : "静音")
                        }
                        Button { detailsAsset = asset } label: {
                            ReviewControl(symbol: "info.circle")
                        }
                        .accessibilityLabel("查看照片详情")
                    }
                    .padding(.bottom, 12)
                }
            } else {
                ProgressView().tint(.white)
            }
        }
        .animation(.snappy, value: model.session?.currentIndex)
        .sheet(item: $detailsAsset) { MediaDetailsSheet(asset: $0) }
        .onChange(of: model.currentAsset?.id) { _, _ in
            videoProgress = 0
            videoDuration = 0
            videoSeekTarget = nil
        }
    }

    @ViewBuilder private var dragIndicator: some View {
        if drag.width < -50 {
            Label("下一项", systemImage: "chevron.right")
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(.black.opacity(0.45), in: Capsule())
        } else if drag.width > 50 {
            Label("上一项", systemImage: "chevron.left")
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(.black.opacity(0.45), in: Capsule())
        } else if drag.height < -50 {
            Label("待删除", systemImage: "trash")
                .foregroundStyle(.red)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(.black.opacity(0.45), in: Capsule())
        } else if let asset = model.currentAsset, model.session?.pendingDeletionIDs.contains(asset.id) == true {
            Label("已加入待删除", systemImage: "trash.fill")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(Color.red.opacity(0.72), in: Capsule())
        }
    }

    @ViewBuilder private func media(_ asset: MediaAsset) -> some View {
        if asset.isVideo {
            VideoPlayerContainer(
                item: model.currentPlayerItem,
                muted: model.session?.muted ?? true,
                playbackProgress: $videoProgress,
                duration: $videoDuration,
                seekTarget: videoSeekTarget
            )
            .allowsHitTesting(false)
        }
        else if asset.isLivePhoto, let livePhoto = model.currentLivePhoto {
            LivePhotoPlayerContainer(livePhoto: livePhoto, muted: model.session?.muted ?? true)
                .allowsHitTesting(false)
        }
        else if let image = model.currentImage { Image(uiImage: image).resizable().scaledToFit().padding(.vertical, 44).allowsHitTesting(false) }
        else { ProgressView().tint(.white) }
    }
}

private struct ReviewControl: View {
    let symbol: String
    var tint: Color = .white

    var body: some View {
        Image(systemName: symbol)
            .font(.headline.weight(.semibold))
            .foregroundStyle(tint)
            .frame(width: 46, height: 46)
            .background(.ultraThinMaterial, in: Circle())
    }
}

private struct ZoomableMedia<Content: View>: View {
    private let content: Content
    private let onReviewDragChanged: ((CGSize) -> Void)?
    private let onReviewDragEnded: ((CGSize) -> Void)?
    @State private var scale: CGFloat = 1
    @State private var offset = CGSize.zero
    @State private var scaleAtGestureStart: CGFloat = 1
    @State private var offsetAtGestureStart = CGSize.zero

    init(
        onReviewDragChanged: ((CGSize) -> Void)? = nil,
        onReviewDragEnded: ((CGSize) -> Void)? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.onReviewDragChanged = onReviewDragChanged
        self.onReviewDragEnded = onReviewDragEnded
        self.content = content()
    }

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                transformedContent

                Rectangle()
                    .fill(.clear)
                    .contentShape(Rectangle())
                    .gesture(interactionGesture(in: proxy.size))
                    .simultaneousGesture(
                        TapGesture(count: 2)
                            .onEnded { reset() }
                    )
            }
        }
    }

    private var transformedContent: some View {
        content
            .scaleEffect(scale)
            .offset(offset)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
    }

    private func interactionGesture(in size: CGSize) -> some Gesture {
        DragGesture(coordinateSpace: .global)
            .simultaneously(with: MagnificationGesture())
            .onChanged { value in
                if let magnification = value.second {
                    scale = min(max(scaleAtGestureStart * magnification, 1), 4)
                    onReviewDragChanged?(.zero)
                    if let drag = value.first, scale > 1 {
                        updateOffset(using: drag.translation, in: size)
                    }
                } else if let drag = value.first {
                    if scale > 1 {
                        updateOffset(using: drag.translation, in: size)
                    } else {
                        onReviewDragChanged?(drag.translation)
                    }
                }
            }
            .onEnded { value in
                if value.second != nil {
                    finishMagnification()
                    onReviewDragChanged?(.zero)
                } else if scale > 1 {
                    offsetAtGestureStart = offset
                } else if let drag = value.first {
                    onReviewDragEnded?(drag.translation)
                }
            }
    }

    private func updateOffset(using translation: CGSize, in size: CGSize) {
        offset = limitedOffset(
            CGSize(
                width: offsetAtGestureStart.width + translation.width,
                height: offsetAtGestureStart.height + translation.height
            ),
            in: size
        )
    }

    private func finishMagnification() {
        if scale < 1.01 {
            reset()
        } else {
            scaleAtGestureStart = scale
            offsetAtGestureStart = offset
        }
    }

    private func limitedOffset(_ candidate: CGSize, in size: CGSize) -> CGSize {
        let horizontalLimit = max(0, size.width * (scale - 1) / 2)
        let verticalLimit = max(0, size.height * (scale - 1) / 2)
        return CGSize(
            width: min(max(candidate.width, -horizontalLimit), horizontalLimit),
            height: min(max(candidate.height, -verticalLimit), verticalLimit)
        )
    }

    private func reset() {
        withAnimation(.snappy) {
            scale = 1
            offset = .zero
        }
        scaleAtGestureStart = 1
        offsetAtGestureStart = .zero
    }
}

private struct VideoPlayerContainer: View {
    let item: AVPlayerItem?
    let muted: Bool
    @Binding var playbackProgress: Double
    @Binding var duration: Double
    let seekTarget: Double?
    @State private var player = AVPlayer()
    @State private var timeObserver: Any?

    var body: some View {
        VideoPlayer(player: player)
            .onAppear {
                configure(item)
                installTimeObserver()
            }
            .onChange(of: item) { _, newItem in configure(newItem) }
            .onChange(of: muted) { _, isMuted in player.isMuted = isMuted }
            .onChange(of: seekTarget) { _, target in seek(to: target) }
            .onDisappear {
                removeTimeObserver()
                player.pause()
            }
            .onReceive(NotificationCenter.default.publisher(for: .AVPlayerItemDidPlayToEndTime)) { note in
                guard note.object as? AVPlayerItem === player.currentItem else { return }
                player.seek(to: .zero)
                playbackProgress = 0
                player.play()
            }
    }

    private func configure(_ item: AVPlayerItem?) {
        player.replaceCurrentItem(with: item)
        player.isMuted = muted
        playbackProgress = 0
        duration = 0
        if item != nil { player.play() }
    }

    private func installTimeObserver() {
        guard timeObserver == nil else { return }
        timeObserver = player.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 0.25, preferredTimescale: 600),
            queue: .main
        ) { time in
            let total = player.currentItem?.duration.seconds ?? 0
            guard total.isFinite, total > 0 else { return }
            duration = total
            playbackProgress = min(1, max(0, time.seconds / total))
        }
    }

    private func removeTimeObserver() {
        guard let timeObserver else { return }
        player.removeTimeObserver(timeObserver)
        self.timeObserver = nil
    }

    private func seek(to target: Double?) {
        guard let target, duration > 0 else { return }
        let targetTime = CMTime(seconds: duration * min(1, max(0, target)), preferredTimescale: 600)
        player.seek(to: targetTime, toleranceBefore: .zero, toleranceAfter: .zero)
    }
}

private struct VideoProgressBar: View {
    @Binding var progress: Double
    let duration: Double
    let onSeek: (Double) -> Void

    var body: some View {
        VStack(spacing: 5) {
            Slider(value: $progress, in: 0...1, onEditingChanged: { editing in
                if !editing { onSeek(progress) }
            })
            .tint(.white)
            HStack {
                Text(formattedTime(duration * progress))
                Spacer()
                Text(formattedTime(duration))
            }
            .font(.caption2.monospacedDigit())
            .foregroundStyle(.white.opacity(0.78))
        }
    }

    private func formattedTime(_ time: Double) -> String {
        let seconds = max(0, Int(time.rounded(.down)))
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }
}

private struct LivePhotoPlayerContainer: UIViewRepresentable {
    let livePhoto: PHLivePhoto?
    let muted: Bool

    func makeUIView(context: Context) -> PHLivePhotoView {
        let view = PHLivePhotoView()
        view.backgroundColor = .black
        view.contentMode = .scaleAspectFit
        return view
    }

    func updateUIView(_ view: PHLivePhotoView, context: Context) {
        view.isMuted = muted
        guard view.livePhoto !== livePhoto else { return }
        view.livePhoto = livePhoto
        if livePhoto != nil { view.startPlayback(with: .full) }
    }
}

private struct DeletionReviewView: View {
    @EnvironmentObject private var model: AppViewModel
    @State private var selected: MediaAsset?
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 7), count: 3)

    var body: some View {
        NavigationStack {
            Group {
                if model.deletionAssets.isEmpty {
                    ContentUnavailableView(
                        "没有待删除项目",
                        systemImage: "trash",
                        description: Text("继续回顾，向上滑动可将项目加入这里。")
                    )
                } else {
                    ScrollView {
                        VStack(spacing: 18) {
                            DeletionSummaryCard()
                            LazyVGrid(columns: columns, spacing: 7) {
                                ForEach(model.deletionAssets) { asset in
                                AssetThumbnail(asset: asset)
                                    .contentShape(Rectangle())
                                    .onTapGesture { selected = asset }
                                    .overlay(alignment: .topTrailing) {
                                        Button { model.removeFromDeletion(asset.id) } label: {
                                            Image(systemName: "xmark")
                                                .font(.caption.weight(.bold))
                                                .foregroundStyle(.white)
                                                .padding(7)
                                                .background(.black.opacity(0.45), in: Circle())
                                        }
                                        .buttonStyle(.plain)
                                        .padding(6)
                                        .accessibilityLabel("移出待删除")
                                    }
                                }
                            }
                        }
                        .padding(20)
                    }
                }
            }
            .navigationTitle("待删除")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("继续回顾") { model.resumeReview() }
                }
            }
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 7) {
                    Text("删除后会移入系统“最近删除”")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Button(model.deletionAssets.isEmpty ? "完成本轮" : "删除 \(model.deletionAssets.count) 项") {
                        model.commitDeletion()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.red)
                    .controlSize(.large)
                    .frame(maxWidth: .infinity)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
                .background(.bar)
            }
            .sheet(item: $selected) { asset in FullPreview(asset: asset) }
        }
    }
}

private struct DeletionSummaryCard: View {
    @EnvironmentObject private var model: AppViewModel

    var body: some View {
        ZStack(alignment: .topTrailing) {
            LinearGradient(
                colors: [Brand.ink, Color(red: 36 / 255, green: 75 / 255, blue: 112 / 255)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            Circle()
                .fill(Brand.mint.opacity(0.18))
                .frame(width: 150, height: 150)
                .offset(x: 45, y: -55)
            VStack(alignment: .leading, spacing: 16) {
                Text("这轮的取舍")
                    .font(.headline)
                    .foregroundStyle(.white.opacity(0.76))
                HStack(alignment: .lastTextBaseline) {
                    Text("\(model.deletionAssets.count)")
                        .font(.system(size: 40, weight: .semibold, design: .serif))
                    Text("项待确认")
                        .font(.subheadline)
                    Spacer()
                    VStack(alignment: .trailing, spacing: 3) {
                        Text(model.pendingDeletionStorage)
                            .font(.headline)
                        Text("预计空间")
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.62))
                    }
                }
                .foregroundStyle(.white)
                Text("点按可以预览，右上角可移出待删除。")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.62))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
        }
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

private struct AssetThumbnail: View {
    @EnvironmentObject private var model: AppViewModel
    let asset: MediaAsset
    @State private var image: UIImage?
    var body: some View {
        ZStack(alignment: .bottomLeading) {
            Rectangle().fill(.tertiary)
            if let image { Image(uiImage: image).resizable().scaledToFill() }
            if asset.isVideo {
                Label(asset.formattedDuration, systemImage: "play.fill")
                    .font(.caption2)
                    .padding(4)
                    .foregroundStyle(.white)
                    .background(.black.opacity(0.6), in: Capsule())
                    .padding(5)
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .clipped()
        .task(id: asset.id) { image = await model.image(for: asset.id) }
    }
}

private struct FullPreview: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var model: AppViewModel
    let asset: MediaAsset
    @State private var image: UIImage?
    @State private var playerItem: AVPlayerItem?
    @State private var livePhoto: PHLivePhoto?
    @State private var detailsAsset: MediaAsset?
    @State private var videoProgress = 0.0
    @State private var videoDuration = 0.0
    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()
                if asset.isVideo, let playerItem {
                    ZoomableMedia {
                        VideoPlayerContainer(
                            item: playerItem,
                            muted: model.session?.muted ?? true,
                            playbackProgress: $videoProgress,
                            duration: $videoDuration,
                            seekTarget: nil
                        )
                        .allowsHitTesting(false)
                    }
                }
                else if asset.isLivePhoto, let livePhoto {
                    ZoomableMedia {
                        LivePhotoPlayerContainer(livePhoto: livePhoto, muted: model.session?.muted ?? true)
                            .allowsHitTesting(false)
                    }
                }
                else if let image {
                    ZoomableMedia {
                        Image(uiImage: image).resizable().scaledToFit()
                    }
                }
                else { ProgressView().tint(.white) }
            }
            .navigationTitle(asset.formattedDate)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { detailsAsset = asset } label: { Image(systemName: "info.circle") }
                        .accessibilityLabel("查看照片详情")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
            .task(id: asset.id) {
                if asset.isVideo { playerItem = await model.playerItem(for: asset.id) }
                else if asset.isLivePhoto { livePhoto = await model.livePhoto(for: asset.id) }
                else { image = await model.fullImage(for: asset.id) }
            }
            .sheet(item: $detailsAsset) { MediaDetailsSheet(asset: $0) }
        }
    }
}

private struct MediaDetailsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var model: AppViewModel
    let asset: MediaAsset
    @State private var captureMetadata: CaptureMetadata?
    @State private var resourceMetadata: AssetResourceMetadata?

    private var originalFilename: String? { resourceMetadata?.originalFilename ?? asset.originalFilename }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    HStack(spacing: 16) {
                        Image(systemName: asset.isVideo ? "video.fill" : asset.kind == .livePhoto ? "livephoto" : "photo.fill")
                            .font(.title2.weight(.semibold))
                            .foregroundStyle(Brand.lake)
                            .frame(width: 54, height: 54)
                            .background(Brand.lake.opacity(0.12), in: RoundedRectangle(cornerRadius: 17, style: .continuous))
                        VStack(alignment: .leading, spacing: 3) {
                            Text(asset.mediaTypeName)
                                .font(.title3.weight(.semibold))
                            Text(asset.formattedDimensions)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                    }

                    DetailSection(title: "拍摄信息", rows: captureInfoRows)
                    DetailSection(title: "文件信息", rows: fileInfoRows)

                    if let coordinate {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("拍摄地点")
                                .font(.headline)
                            Map(initialPosition: .region(MKCoordinateRegion(
                                center: coordinate,
                                span: MKCoordinateSpan(latitudeDelta: 0.012, longitudeDelta: 0.012)
                            ))) {
                                Marker("拍摄地点", coordinate: coordinate)
                            }
                            .frame(height: 180)
                            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                        }
                    }

                    if let captureMetadata, captureMetadata.hasDetails {
                        DetailSection(title: "拍摄参数", rows: captureSettingsRows(captureMetadata))
                    }

                    Label("“预计占用”根据分辨率和视频时长计算，并非原始文件大小。", systemImage: "info.circle")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(20)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("照片详情")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
            .task(id: asset.id) {
                resourceMetadata = model.resourceMetadata(for: asset.id)
                captureMetadata = await model.captureMetadata(for: asset.id)
            }
        }
        .presentationDetents([.medium, .large])
    }

    private var coordinate: CLLocationCoordinate2D? {
        guard let latitude = asset.latitude, let longitude = asset.longitude else { return nil }
        return CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    private var captureInfoRows: [DetailItem] {
        var rows = [DetailItem(label: "拍摄时间", value: asset.formattedDateTime, icon: "calendar")]
        if asset.addedDate != nil {
            rows.append(.init(label: "添加到图库", value: asset.formattedAddedDate, icon: "plus.circle"))
        }
        rows.append(.init(label: "最后修改", value: asset.formattedModificationDate, icon: "pencil.line"))
        return rows
    }

    private var fileInfoRows: [DetailItem] {
        var rows: [DetailItem] = []
        if let originalFilename { rows.append(.init(label: "文件名", value: originalFilename, icon: "doc")) }
        rows.append(.init(label: "分辨率", value: asset.formattedDimensions, icon: "viewfinder"))
        if asset.isVideo { rows.append(.init(label: "时长", value: asset.formattedDuration, icon: "clock")) }
        if !asset.mediaSubtypes.isEmpty {
            rows.append(.init(label: "媒体特性", value: asset.mediaSubtypes.joined(separator: "、"), icon: "sparkles"))
        }
        if asset.isFavorite || asset.isHidden || asset.hasAdjustments {
            rows.append(.init(label: "状态", value: asset.statusText, icon: "checkmark.seal"))
        }
        rows.append(.init(label: "预计占用", value: StorageText.format(asset.estimatedByteSize), icon: "internaldrive"))
        return rows
    }

    private func captureSettingsRows(_ metadata: CaptureMetadata) -> [DetailItem] {
        [
            .init(label: "相机", value: metadata.camera, icon: "camera"),
            .init(label: "镜头", value: metadata.lens, icon: "viewfinder"),
            .init(label: "光圈", value: metadata.aperture, icon: "circle.lefthalf.filled"),
            .init(label: "快门", value: metadata.shutterSpeed, icon: "timer"),
            .init(label: "感光度", value: metadata.iso, icon: "sun.max"),
            .init(label: "焦距", value: metadata.focalLength, icon: "arrow.left.and.right")
        ]
        .compactMap { $0 }
    }
}

private struct DetailItem: Identifiable {
    let label: String
    let value: String
    let icon: String

    var id: String { label }

    init(label: String, value: String, icon: String) {
        self.label = label
        self.value = value
        self.icon = icon
    }

    init?(label: String, value: String?, icon: String) {
        guard let value, !value.isEmpty else { return nil }
        self.init(label: label, value: value, icon: icon)
    }
}

private struct DetailSection: View {
    let title: String
    let rows: [DetailItem]

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text(title)
                .font(.headline)
                .padding(.horizontal, 2)
            VStack(spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                    if index > 0 { Divider().padding(.leading, 42) }
                    DetailRow(label: row.label, value: row.value, icon: row.icon)
                }
            }
            .padding(.horizontal, 16)
            .background(.background, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
    }
}

private struct DetailRow: View {
    let label: String
    let value: String
    let icon: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .foregroundStyle(Brand.lake)
                .frame(width: 18)
            Text(label)
                .foregroundStyle(.secondary)
            Spacer(minLength: 12)
            Text(value)
                .multilineTextAlignment(.trailing)
        }
        .font(.subheadline)
        .padding(.vertical, 14)
    }
}

private struct CompletionView: View {
    @EnvironmentObject private var model: AppViewModel
    var body: some View {
        ZStack {
            Brand.paper.ignoresSafeArea()
            Circle()
                .fill(Brand.mint.opacity(0.38))
                .frame(width: 300, height: 300)
                .offset(x: 170, y: -360)

            VStack(spacing: 16) {
                Spacer()
                ZStack {
                    Circle().fill(Brand.mint)
                    Circle()
                        .stroke(Brand.ink.opacity(0.12), lineWidth: 1)
                    Image(systemName: "checkmark")
                        .font(.system(size: 38, weight: .bold))
                        .foregroundStyle(Brand.ink)
                }
                .frame(width: 104, height: 104)
                .shadow(color: Brand.ink.opacity(0.10), radius: 24, y: 12)
                Text("这一轮，整理好了")
                    .font(.system(size: 31, weight: .bold, design: .serif))
                Text("已提交删除 \(model.completedDeletionCount) 项")
                    .font(.headline)

                if model.completedDeletionBytes > 0 {
                    Text(StorageText.format(model.completedDeletionBytes))
                        .font(.system(size: 34, weight: .semibold))
                        .foregroundStyle(Brand.lake)
                    Text("本轮预计可释放空间")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.top, -10)
                }

                Text("这些内容会先保留在系统“最近删除”中，直到系统清理或你手动永久删除。")
                    .font(.subheadline)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 12)
                Spacer()
                VStack(spacing: 10) {
                    Button("再来一轮") { model.refreshLibrary(); model.startNewSession() }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                        .tint(Brand.lake)
                        .frame(maxWidth: .infinity)
                    Button("返回首页") { model.endSession() }
                        .buttonStyle(.bordered)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(24)
        }
    }
}

private struct SettingsView: View {
    @EnvironmentObject private var model: AppViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var confirmReset = false
    @State private var confirmResetStats = false
    var body: some View {
        NavigationStack {
            Form {
                Section("回顾") {
                    Picker("每轮数量", selection: $model.sessionSize) { ForEach([5, 10, 30], id: \.self) { Text("\($0) 项").tag($0) } }
                    Toggle("视频默认静音", isOn: $model.defaultMuted)
                    Toggle("触感反馈", isOn: $model.hapticsEnabled)
                    if model.hapticsEnabled { Button("测试触感") { model.testHaptics() } }
                }
                Section("清理统计") {
                    LabeledContent("累计删除", value: "\(model.cleanupStats.deletedItemCount) 项")
                    LabeledContent("可释放空间", value: model.reclaimedStorage)
                    Button("重置清理统计", role: .destructive) { confirmResetStats = true }
                }
                Section("隐私") { if model.authorization == .limited { Button("管理可访问照片") { model.manageLimitedPhotos() } }; Button("重置浏览历史", role: .destructive) { confirmReset = true } }
            }
            .navigationTitle("设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
            .confirmationDialog("重置浏览历史？", isPresented: $confirmReset, titleVisibility: .visible) { Button("重置", role: .destructive) { model.resetHistory() } } message: { Text("这不会删除系统相册中的任何照片或视频。") }
            .confirmationDialog("重置清理统计？", isPresented: $confirmResetStats, titleVisibility: .visible) { Button("重置", role: .destructive) { model.resetCleanupStats() } } message: { Text("只清空 PhotoClean 的累计数字，不会改动系统相册。") }
        }
    }
}
