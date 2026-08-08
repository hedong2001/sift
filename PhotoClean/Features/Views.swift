import AVKit
import Combine
import SwiftUI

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
        .tint(.blue)
        .onChange(of: scenePhase) { _, phase in if phase == .active { model.refreshAuthorization() } }
        .alert("无法完成操作", isPresented: Binding(get: { model.errorMessage != nil }, set: { if !$0 { model.dismissError() } })) {
            Button("知道了", role: .cancel) { model.dismissError() }
        } message: { Text(model.errorMessage ?? "") }
    }
}

private struct OnboardingView: View {
    @EnvironmentObject private var model: AppViewModel

    var body: some View {
        VStack(spacing: 20) {
            Spacer()
            Image(systemName: "photo.on.rectangle.angled")
                .font(.system(size: 44, weight: .regular))
                .foregroundStyle(.blue)
            Text("整理相册")
                .font(.title2.weight(.semibold))
            Text("随机回顾照片和视频。向上滑动加入待删除，完成后由你统一确认。")
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
            Button("允许访问照片") { model.requestAccess() }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .frame(maxWidth: .infinity)
            Text("媒体只在此设备处理，不会上传。")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding(24)
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
    }
}

private struct PermissionBlockedView: View {
    @EnvironmentObject private var model: AppViewModel

    var body: some View {
        VStack(spacing: 18) {
            Spacer()
            Image(systemName: "photo.badge.exclamationmark")
                .font(.system(size: 40, weight: .regular))
                .foregroundStyle(.secondary)
            Text("需要相册访问权限")
                .font(.title2.weight(.semibold))
            Text("PhotoClean 只能查看你允许访问的照片和视频；删除操作始终需要你的确认。")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Spacer()
            Button("前往设置") { model.openSettings() }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .frame(maxWidth: .infinity)
            Button("重新检查") { model.refreshAuthorization() }
                .buttonStyle(.bordered)
                .frame(maxWidth: .infinity)
        }
        .padding(24)
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
    }
}

private struct HomeView: View {
    @EnvironmentObject private var model: AppViewModel
    @State private var showSettings = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    LibrarySummary()
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }

                Section("媒体库") {
                    LibraryMetric(icon: "photo", title: "照片", count: model.libraryMetrics.photoCount, storage: model.estimatedPhotoStorage)
                    LibraryMetric(icon: "video", title: "视频", count: model.libraryMetrics.videoCount, storage: model.estimatedVideoStorage)
                }

                Section("回顾") {
                    LabeledContent("已回顾", value: "\(model.reviewedCount) / \(model.libraryMetrics.totalCount)")
                    ProgressView(value: model.reviewFraction)
                    LabeledContent("每轮数量", value: "\(model.sessionSize) 项")
                }

                Section("清理成果") {
                    LabeledContent("累计删除", value: "\(model.cleanupStats.deletedItemCount) 项")
                    LabeledContent("可释放空间", value: model.reclaimedStorage)
                    LabeledContent("清理次数", value: "\(model.cleanupStats.cleanupSessions) 次")
                    LabeledContent("最近清理", value: model.lastCleanupText)
                }

                if model.authorization == .limited {
                    Section {
                        Button { model.manageLimitedPhotos() } label: {
                            Label("管理可访问的照片", systemImage: "lock")
                        }
                    } footer: {
                        Text("统计仅包含你已允许 PhotoClean 访问的媒体。")
                    }
                }

                Section {
                    Label("空间根据照片尺寸、视频分辨率和时长估算。项目进入“最近删除”后，永久删除才会真正释放设备空间。", systemImage: "info.circle")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .listRowBackground(Color.clear)
            }
            .listStyle(.insetGrouped)
            .navigationTitle("PhotoClean")
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 8) {
                    if model.hasSavedSession {
                        Button { model.continueSession() } label: {
                            Label("继续上次回顾", systemImage: "play.fill")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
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
                        .controlSize(.large)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
                .background(.bar)
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showSettings = true } label: { Image(systemName: "gearshape.fill") }
                        .accessibilityLabel("设置")
                }
            }
            .sheet(isPresented: $showSettings) { SettingsView() }
        }
    }
}

private struct LibrarySummary: View {
    @EnvironmentObject private var model: AppViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("相册估算空间")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text(model.estimatedLibraryStorage)
                .font(.system(size: 34, weight: .semibold))
                .lineLimit(1)
            Divider()
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("\(model.libraryMetrics.totalCount) 项")
                        .font(.headline)
                    Text("可回顾媒体")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "photo.on.rectangle")
                    .font(.title2)
                    .foregroundStyle(.blue)
            }
        }
        .padding(20)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

private struct LibraryMetric: View {
    let icon: String
    let title: String
    let count: Int
    let storage: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .foregroundStyle(.blue)
                .frame(width: 24)
            Text(title)
            Spacer()
            Text("\(count) 项")
                .foregroundStyle(.secondary)
            Text(storage)
                .foregroundStyle(.secondary)
        }
    }
}

private struct ReviewView: View {
    @EnvironmentObject private var model: AppViewModel
    @State private var drag = CGSize.zero

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if let asset = model.currentAsset {
                media(asset)
                    .offset(drag)
                    .contentShape(Rectangle())
                    .highPriorityGesture(
                        DragGesture(minimumDistance: 12)
                            .onChanged { drag = $0.translation }
                            .onEnded { value in
                                model.handleDrag(value.translation)
                                withAnimation(.snappy) { drag = .zero }
                            }
                    )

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
                    HStack(spacing: 16) {
                        Button { model.goBack() } label: { ReviewControl(symbol: "chevron.left") }
                            .disabled(!model.canGoBack)
                        if asset.isVideo {
                            Button { model.toggleMute() } label: {
                                ReviewControl(symbol: model.session?.muted == true ? "speaker.slash" : "speaker.wave.2")
                            }
                        }
                        Button { model.markForDeletion() } label: { ReviewControl(symbol: "trash", tint: .red) }
                        Button { model.advance() } label: { ReviewControl(symbol: "chevron.right") }
                    }
                    .padding(.bottom, 10)
                    Text("左滑下一项  ·  右滑上一项  ·  上滑待删除")
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.7))
                        .padding(.bottom, 12)
                }
            } else {
                ProgressView().tint(.white)
            }
        }
        .animation(.snappy, value: model.session?.currentIndex)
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
        }
    }

    @ViewBuilder private func media(_ asset: MediaAsset) -> some View {
        if asset.isVideo { VideoPlayerContainer(item: model.currentPlayerItem, muted: model.session?.muted ?? true).allowsHitTesting(false) }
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

private struct VideoPlayerContainer: View {
    let item: AVPlayerItem?; let muted: Bool
    @State private var player = AVPlayer()
    var body: some View {
        VideoPlayer(player: player).onAppear { configure(item) }
            .onChange(of: item) { _, newItem in configure(newItem) }
            .onDisappear { player.pause() }
            .onReceive(NotificationCenter.default.publisher(for: .AVPlayerItemDidPlayToEndTime)) { note in
                guard note.object as? AVPlayerItem === player.currentItem else { return }
                player.seek(to: .zero); player.play()
            }
    }
    private func configure(_ item: AVPlayerItem?) { player.replaceCurrentItem(with: item); player.isMuted = muted; if item != nil { player.play() } }
}

private struct DeletionReviewView: View {
    @EnvironmentObject private var model: AppViewModel
    @State private var selected: MediaAsset?
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 2), count: 3)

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
                        LazyVGrid(columns: columns, spacing: 2) {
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
    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()
                if asset.isVideo, let playerItem { VideoPlayerContainer(item: playerItem, muted: model.session?.muted ?? true) }
                else if let image { Image(uiImage: image).resizable().scaledToFit() }
                else { ProgressView().tint(.white) }
            }
            .navigationTitle(asset.formattedDate)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
            .task(id: asset.id) {
                if asset.isVideo { playerItem = await model.playerItem(for: asset.id) }
                else { image = await model.fullImage(for: asset.id) }
            }
        }
    }
}

private struct CompletionView: View {
    @EnvironmentObject private var model: AppViewModel
    var body: some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 54))
                .foregroundStyle(.green)
            Text("本轮已完成")
                .font(.title2.weight(.semibold))
            Text("已提交删除 \(model.completedDeletionCount) 项。它们会保留在系统“最近删除”中，直到系统清理或你手动永久删除。")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if model.completedDeletionBytes > 0 {
                Label("本轮约可释放 \(StorageText.format(model.completedDeletionBytes))", systemImage: "externaldrive.badge.checkmark")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            VStack(spacing: 10) {
                Button("再来一轮") { model.refreshLibrary(); model.startNewSession() }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .frame(maxWidth: .infinity)
                Button("返回首页") { model.endSession() }
                    .buttonStyle(.bordered)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(24)
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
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
                    Picker("每轮数量", selection: $model.sessionSize) { ForEach([10, 20, 30, 50], id: \.self) { Text("\($0) 项").tag($0) } }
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
