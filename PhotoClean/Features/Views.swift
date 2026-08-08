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
            VStack(alignment: .leading, spacing: 20) {
                Text("PhotoClean").font(.largeTitle.bold())
                Text("把相册整理变成一场轻松的随机回顾。") .foregroundStyle(.secondary)
                if model.authorization == .limited {
                    Label("当前仅可访问你选择的部分媒体", systemImage: "lock.fill")
                        .font(.footnote).foregroundStyle(.orange)
                    Button("管理可访问照片") { model.manageLimitedPhotos() }.buttonStyle(.bordered)
                }
                HStack(spacing: 14) {
                    StatTile(value: "\(model.assets.count)", label: "可回顾媒体", icon: "photo.on.rectangle")
                    StatTile(value: "\(model.sessionSize)", label: "每一轮", icon: "shuffle")
                }
                Spacer()
                Button { model.startNewSession() } label: { Label("随机回顾 \(model.sessionSize) 项", systemImage: "shuffle") }
                    .buttonStyle(.borderedProminent).controlSize(.large).frame(maxWidth: .infinity)
                if model.hasSavedSession {
                    Button("继续上次回顾") { model.continueSession() }.frame(maxWidth: .infinity)
                }
            }
            .padding(24)
            .toolbar { Button { showSettings = true } label: { Image(systemName: "gearshape") } }
            .sheet(isPresented: $showSettings) { SettingsView() }
        }
    }
}

private struct StatTile: View {
    let value: String; let label: String; let icon: String
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: icon).foregroundStyle(.indigo)
            Text(value).font(.title.bold())
            Text(label).font(.caption).foregroundStyle(.secondary)
        }.frame(maxWidth: .infinity, alignment: .leading).padding().background(.thinMaterial, in: RoundedRectangle(cornerRadius: 18))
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
            if asset.isVideo { Label(asset.duration.formatted(.time(pattern: .minuteSecond)), systemImage: "play.fill").font(.caption2).padding(4).foregroundStyle(.white).background(.black.opacity(0.6), in: Capsule()).padding(5) }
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
    var body: some View {
        NavigationStack {
            Form {
                Section("回顾") { Picker("每轮数量", selection: $model.sessionSize) { ForEach([10, 20, 30, 50], id: \.self) { Text("\($0) 项").tag($0) } }; Toggle("视频默认静音", isOn: $model.defaultMuted); Toggle("触感反馈", isOn: $model.hapticsEnabled) }
                Section("隐私") { if model.authorization == .limited { Button("管理可访问照片") { model.manageLimitedPhotos() } }; Button("重置浏览历史", role: .destructive) { confirmReset = true } }
            }.navigationTitle("设置").toolbar { Button("完成") { dismiss() } }
            .confirmationDialog("重置浏览历史？", isPresented: $confirmReset, titleVisibility: .visible) { Button("重置", role: .destructive) { model.resetHistory() } } message: { Text("这不会删除系统相册中的任何照片或视频。") }
        }
    }
}
