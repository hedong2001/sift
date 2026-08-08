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
        .tint(.indigo)
        .onChange(of: scenePhase) { _, phase in if phase == .active { model.refreshAuthorization() } }
        .alert("无法完成操作", isPresented: Binding(get: { model.errorMessage != nil }, set: { if !$0 { model.dismissError() } })) {
            Button("知道了", role: .cancel) { model.dismissError() }
        } message: { Text(model.errorMessage ?? "") }
    }
}

private struct OnboardingView: View {
    @EnvironmentObject private var model: AppViewModel
    var body: some View {
        VStack(spacing: 26) {
            Spacer()
            Image(systemName: "sparkles.rectangle.stack.fill").font(.system(size: 58)).foregroundStyle(.indigo)
            Text("随机遇见旧照片").font(.largeTitle.bold())
            Text("照片和视频只在你的设备上处理。上滑加入待删除，本轮结束后再统一确认。")
                .multilineTextAlignment(.center).foregroundStyle(.secondary).padding(.horizontal, 32)
            Spacer()
            Button("开始回顾") { model.requestAccess() }.buttonStyle(.borderedProminent).controlSize(.large)
            Text("不会上传你的照片或视频").font(.footnote).foregroundStyle(.secondary)
        }.padding(28)
    }
}

private struct PermissionBlockedView: View {
    @EnvironmentObject private var model: AppViewModel
    var body: some View {
        VStack(spacing: 18) {
            Image(systemName: "photo.badge.exclamationmark").font(.system(size: 48)).foregroundStyle(.orange)
            Text("需要相册访问权限").font(.title2.bold())
            Text("PhotoClean 只能查看你允许访问的照片和视频，并且只会在你确认后发起删除。")
                .multilineTextAlignment(.center).foregroundStyle(.secondary)
            Button("前往设置") { model.openSettings() }.buttonStyle(.borderedProminent)
            Button("重新检查") { model.refreshAuthorization() }.buttonStyle(.bordered)
        }.padding(32)
    }
}

private struct HomeView: View {
    @EnvironmentObject private var model: AppViewModel
    @State private var showSettings = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    HStack(alignment: .center) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("PhotoClean")
                                .font(.largeTitle.bold())
                            Text("把相册整理成轻松的小习惯")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "sparkles.rectangle.stack.fill")
                            .font(.system(size: 28, weight: .semibold))
                            .foregroundStyle(.indigo)
                            .padding(13)
                            .background(.indigo.opacity(0.1), in: Circle())
                    }

                    if model.authorization == .limited {
                        LimitedAccessBanner { model.manageLimitedPhotos() }
                    }

                    LibraryOverviewCard()

                    VStack(alignment: .leading, spacing: 12) {
                        Text("清理成果")
                            .font(.title3.bold())
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                            DashboardMetricTile(
                                icon: "checkmark.circle.fill",
                                tint: .green,
                                value: "\(model.cleanupStats.deletedItemCount)",
                                label: "累计删除",
                                detail: "\(model.cleanupStats.deletedPhotoCount) 照片 · \(model.cleanupStats.deletedVideoCount) 视频"
                            )
                            DashboardMetricTile(
                                icon: "externaldrive.fill.badge.checkmark",
                                tint: .indigo,
                                value: model.reclaimedStorage,
                                label: "可释放空间",
                                detail: "\(model.cleanupStats.cleanupSessions) 次清理"
                            )
                        }
                    }

                    ReviewProgressCard()

                    Label("空间来自照片尺寸、视频分辨率和时长估算；项目进入“最近删除”后，永久删除才会真正释放设备空间。", systemImage: "info.circle")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 24)
            }
            .background(Color(.systemGroupedBackground).ignoresSafeArea())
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
                .background(.ultraThinMaterial)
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

private struct LibraryOverviewCard: View {
    @EnvironmentObject private var model: AppViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Label("相册估算空间", systemImage: "chart.pie.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white.opacity(0.85))
            Text(model.estimatedLibraryStorage)
                .font(.system(size: 38, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .minimumScaleFactor(0.75)
                .lineLimit(1)

            HStack(spacing: 12) {
                MediaBreakdown(icon: "photo.fill", count: model.libraryMetrics.photoCount, storage: model.estimatedPhotoStorage, label: "照片")
                Divider().overlay(.white.opacity(0.25))
                MediaBreakdown(icon: "video.fill", count: model.libraryMetrics.videoCount, storage: model.estimatedVideoStorage, label: "视频")
            }
        }
        .padding(22)
        .background(
            LinearGradient(
                colors: [Color(red: 0.26, green: 0.20, blue: 0.92), Color(red: 0.45, green: 0.22, blue: 0.92), Color(red: 0.12, green: 0.48, blue: 0.95)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 26, style: .continuous)
        )
        .overlay(alignment: .topTrailing) {
            Image(systemName: "sparkles")
                .font(.system(size: 54))
                .foregroundStyle(.white.opacity(0.12))
                .padding(18)
        }
        .shadow(color: .indigo.opacity(0.22), radius: 18, y: 10)
    }
}

private struct MediaBreakdown: View {
    let icon: String
    let count: Int
    let storage: String
    let label: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.headline)
                .frame(width: 32, height: 32)
                .background(.white.opacity(0.16), in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text("\(count) \(label)")
                    .font(.subheadline.weight(.semibold))
                Text(storage)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.75))
            }
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct DashboardMetricTile: View {
    let icon: String
    let tint: Color
    let value: String
    let label: String
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(tint)
                .frame(width: 36, height: 36)
                .background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 11))
            Text(value)
                .font(.title2.bold())
                .lineLimit(1)
                .minimumScaleFactor(0.72)
            Text(label)
                .font(.subheadline.weight(.semibold))
            Text(detail)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .frame(minHeight: 28, alignment: .topLeading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

private struct ReviewProgressCard: View {
    @EnvironmentObject private var model: AppViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("回顾进度", systemImage: "clock.arrow.circlepath")
                    .font(.headline)
                Spacer()
                Text("\(model.reviewedCount) / \(model.libraryMetrics.totalCount)")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            ProgressView(value: model.reviewFraction)
                .tint(.indigo)
            HStack {
                Text("每轮 \(model.sessionSize) 项")
                Spacer()
                Text("最近清理：\(model.lastCleanupText)")
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .padding(18)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

private struct LimitedAccessBanner: View {
    let action: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "lock.fill")
                .foregroundStyle(.orange)
            Text("当前统计仅包含你允许访问的媒体")
                .font(.footnote)
            Spacer()
            Button("管理", action: action)
                .font(.footnote.weight(.semibold))
        }
        .padding(14)
        .background(.orange.opacity(0.1), in: RoundedRectangle(cornerRadius: 16))
    }
}

private struct ReviewView: View {
    @EnvironmentObject private var model: AppViewModel
    @State private var drag = CGSize.zero
    var body: some View {
        ZStack {
            Rectangle().fill(.black).ignoresSafeArea()
            if let asset = model.currentAsset {
                media(asset).offset(drag).rotationEffect(.degrees(drag.width / 28))
                    .gesture(DragGesture().onChanged { drag = $0.translation }.onEnded { value in
                        model.handleDrag(value.translation)
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.78)) { drag = .zero }
                    })
                VStack {
                    HStack {
                        Button { model.endSession() } label: { Image(systemName: "xmark") }.accessibilityLabel("结束回顾")
                        Spacer()
                        VStack(spacing: 2) {
                            Text(asset.formattedDate).font(.caption)
                            Text("\(model.progress) / \(model.totalCount)").font(.caption2)
                        }.foregroundStyle(.white)
                        Spacer()
                        Label("\(model.deletionAssets.count)", systemImage: "trash").font(.caption).foregroundStyle(.white)
                    }.padding()
                    Spacer()
                    HStack(spacing: 26) {
                        Button { model.undo() } label: { Label("撤销", systemImage: "arrow.uturn.backward") }
                        if asset.isVideo { Button { model.toggleMute() } label: { Label("切换静音", systemImage: model.session?.muted == true ? "speaker.slash" : "speaker.wave.2") } }
                        Button { model.markForDeletion() } label: { Label("待删除", systemImage: "trash") }.foregroundStyle(.red)
                        Button { model.advance() } label: { Label("下一项", systemImage: "arrow.right") }
                    }.labelStyle(.iconOnly).font(.title2).padding().background(.ultraThinMaterial, in: Capsule())
                }
            } else {
                ProgressView().tint(.white)
            }
        }
        .animation(.spring(response: 0.32, dampingFraction: 0.82), value: model.session?.currentIndex)
    }

    @ViewBuilder private func media(_ asset: MediaAsset) -> some View {
        if asset.isVideo { VideoPlayerContainer(item: model.currentPlayerItem, muted: model.session?.muted ?? true) }
        else if let image = model.currentImage { Image(uiImage: image).resizable().scaledToFit().padding(.vertical, 40) }
        else { ProgressView().tint(.white) }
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
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 3)
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text("确认待删除项").font(.largeTitle.bold())
                    Text("\(model.deletionAssets.count) 项会在系统确认后移入“最近删除”。你可以先移除不想删的内容。").foregroundStyle(.secondary)
                    LazyVGrid(columns: columns, spacing: 8) {
                        ForEach(model.deletionAssets) { asset in
                            AssetThumbnail(asset: asset).onTapGesture { selected = asset }
                                .overlay(alignment: .topTrailing) { Button { model.removeFromDeletion(asset.id) } label: { Image(systemName: "xmark.circle.fill") }.padding(5) }
                        }
                    }
                }.padding()
            }
            .toolbar { ToolbarItem(placement: .topBarLeading) { Button("继续回顾") { model.resumeReview() } } }
            .safeAreaInset(edge: .bottom) {
                Button(model.deletionAssets.isEmpty ? "完成本轮" : "删除 \(model.deletionAssets.count) 项") { model.commitDeletion() }
                    .buttonStyle(.borderedProminent).tint(.red).controlSize(.large).padding().frame(maxWidth: .infinity).background(.bar)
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
            Rectangle().fill(.gray.opacity(0.25))
            if let image { Image(uiImage: image).resizable().scaledToFill() }
            if asset.isVideo { Label(asset.formattedDuration, systemImage: "play.fill").font(.caption2).padding(4).foregroundStyle(.white).background(.black.opacity(0.6), in: Capsule()).padding(5) }
        }.aspectRatio(1, contentMode: .fit).clipShape(RoundedRectangle(cornerRadius: 10)).task(id: asset.id) { image = await model.image(for: asset.id) }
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
            .navigationTitle(asset.formattedDate).toolbar { Button("完成") { dismiss() } }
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
        VStack(spacing: 20) {
            Spacer(); Image(systemName: "checkmark.circle.fill").font(.system(size: 72)).foregroundStyle(.green)
            Text("这一轮完成了").font(.title.bold())
            Text("已提交删除 \(model.completedDeletionCount) 项。它们会保留在系统“最近删除”中，直到系统清理或你手动永久删除。").multilineTextAlignment(.center).foregroundStyle(.secondary).padding(.horizontal, 28)
            if model.completedDeletionBytes > 0 {
                Label("本轮约可释放 \(StorageText.format(model.completedDeletionBytes))", systemImage: "externaldrive.badge.checkmark")
                    .font(.headline)
                    .foregroundStyle(.indigo)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(.indigo.opacity(0.1), in: Capsule())
            }
            Spacer()
            Button("再来一轮") { model.refreshLibrary(); model.startNewSession() }.buttonStyle(.borderedProminent).controlSize(.large)
            Button("返回首页") { model.endSession() }
        }.padding()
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
            }.navigationTitle("设置").toolbar { Button("完成") { dismiss() } }
            .confirmationDialog("重置浏览历史？", isPresented: $confirmReset, titleVisibility: .visible) { Button("重置", role: .destructive) { model.resetHistory() } } message: { Text("这不会删除系统相册中的任何照片或视频。") }
            .confirmationDialog("重置清理统计？", isPresented: $confirmResetStats, titleVisibility: .visible) { Button("重置", role: .destructive) { model.resetCleanupStats() } } message: { Text("只清空 PhotoClean 的累计数字，不会改动系统相册。") }
        }
    }
}
