import AppKit
import ServiceManagement
import SwiftUI

private let accent = Color(nsColor: NSColor(hex: "9C5146"))
private let paper = Color(nsColor: NSColor(hex: "F8F7F3"))

@MainActor
final class LoginItemController: ObservableObject {
    @Published var enabled = SMAppService.mainApp.status == .enabled
    @Published var requiresApproval = SMAppService.mainApp.status == .requiresApproval
    @Published var errorMessage: String?

    func refresh() {
        enabled = SMAppService.mainApp.status == .enabled
        requiresApproval = SMAppService.mainApp.status == .requiresApproval
    }
    func setEnabled(_ value: Bool) {
        do {
            if value { try SMAppService.mainApp.register() }
            else { try SMAppService.mainApp.unregister() }
        } catch { errorMessage = "登录启动未能更新：\(error.localizedDescription)" }
        refresh()
    }
}

struct SettingsView: View {
    @ObservedObject var store: PoemStore
    @ObservedObject var login: LoginItemController
    var onExport: () -> Void
    @State private var tab = 0
    @State private var showingAdd = false
    @State private var selectedPoem: Poem?
    @State private var search = ""
    @State private var filter = 0
    @State private var libraryScope: ReadingScope = .all
    @State private var wallpaper: NSImage?

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 14) {
                Text("诗").font(Font(Typography.font(.brush, size: 32)))
                    .frame(width: 48, height: 48)
                    .foregroundStyle(.white)
                    .background(accent, in: RoundedRectangle(cornerRadius: 14))
                VStack(alignment: .leading, spacing: 4) {
                    Text("诗在桌面").font(.system(size: 22, weight: .semibold, design: .serif))
                    Text("给日常，留一点诗意。").font(.system(size: 12)).foregroundStyle(.secondary)
                }
                Spacer()
                Picker("页面", selection: $tab) {
                    Text("桌面").tag(0)
                    Text("诗库 · \(store.poems.count)").tag(1)
                }.pickerStyle(.segmented).frame(width: 190).labelsHidden()
            }.padding(.horizontal, 30).padding(.top, 24).padding(.bottom, 23)
            Divider().opacity(0.5)
            if tab == 0 { desktopSettings } else { library }
            Divider().opacity(0.5)
            HStack {
                Circle().fill(store.preferences.visible ? Color(nsColor: NSColor(hex: "6E8C77")) : .gray).frame(width: 6, height: 6)
                Text(store.preferences.visible ? "已显示在桌面 · 修改即时生效" : "桌面显示已隐藏").font(.system(size: 11)).foregroundStyle(.secondary)
                Spacer()
                Button(store.preferences.visible ? "隐藏桌面显示" : "显示在桌面") { store.preferences.visible.toggle() }
                    .buttonStyle(.borderless).font(.system(size: 11))
                Text("·").foregroundStyle(.tertiary)
                Text("v\(appVersion)").font(.system(size: 11)).foregroundStyle(.tertiary)
            }.padding(.horizontal, 30).padding(.vertical, 14)
        }
        .background(paper)
        .tint(accent)
        .preferredColorScheme(.light)
        .frame(minWidth: 980, minHeight: 680)
        .sheet(isPresented: $showingAdd) { AddPoemView(store: store) }
        .sheet(item: $selectedPoem) { PoemDetailView(poem: $0, store: store) }
        .alert("登录启动", isPresented: Binding(get: { login.errorMessage != nil }, set: { if !$0 { login.errorMessage = nil } })) {
            Button("好", role: .cancel) { login.errorMessage = nil }
        } message: { Text(login.errorMessage ?? "") }
        .onAppear { loadWallpaper(); login.refresh() }
    }

    private var desktopSettings: some View {
        HStack(alignment: .top, spacing: 30) {
            VStack(alignment: .leading, spacing: 17) {
                HStack {
                    sectionLabel("桌面预览")
                    Spacer()
                    Text(store.preferences.mode == .artwork ? (store.preferences.adaptsAtmosphere ? PoemAtmosphere.resolve(store.current, forceNight: store.preferences.adaptsSystemAppearance && PoemCanvas.isSystemDarkMode).caption : store.preferences.theme.subtitle) : "诗句轻轻落在原来的壁纸上")
                        .font(.system(size: 10)).foregroundStyle(.secondary)
                }
                CanvasPreview(poem: store.current, preferences: store.preferences, wallpaper: wallpaper)
                    .aspectRatio(screenAspect, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 9))
                    .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(.black.opacity(0.06)))
                    .shadow(color: .black.opacity(0.06), radius: 16, y: 6)
                    .accessibilityLabel("当前桌面预览：\(store.current.quote)")
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 7) {
                        Text("此 刻 一 句").font(.system(size: 9, weight: .medium)).foregroundStyle(.secondary)
                        Text(store.current.quote.replacingOccurrences(of: "\n", with: ""))
                            .font(.system(size: 16, design: .serif)).lineLimit(2).textSelection(.enabled)
                        Text(store.current.attribution).font(.system(size: 11)).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 8)
                    Button { store.toggleFavorite() } label: {
                        Image(systemName: store.isFavorite ? "heart.fill" : "heart").font(.system(size: 17))
                            .foregroundStyle(store.isFavorite ? accent : .secondary)
                    }.buttonStyle(.plain).help("收藏这首诗").accessibilityLabel("收藏当前诗词")
                }.padding(.top, 4)
                HStack(spacing: 10) {
                    Button { store.next() } label: { Label("换一首", systemImage: "arrow.triangle.2.circlepath").frame(width: 92) }
                        .buttonStyle(.borderedProminent).controlSize(.large)
                        .accessibilityIdentifier("nextPoem")
                    Button { store.previous() } label: { Image(systemName: "arrow.uturn.backward") }
                        .buttonStyle(.bordered).controlSize(.large).disabled(!store.canGoBack)
                        .help("回到上一首").accessibilityLabel("上一首")
                    Button("读全诗") { selectedPoem = store.current }.buttonStyle(.bordered).controlSize(.large)
                    Spacer()
                    Button { store.toggleHidden() } label: { Image(systemName: "eye.slash") }
                        .buttonStyle(.borderless).help("不再轮换这首诗").accessibilityLabel("隐藏当前诗词")
                    Button { onExport() } label: { Image(systemName: "square.and.arrow.down") }
                        .buttonStyle(.borderless).help("导出当前画面为壁纸").accessibilityLabel("导出壁纸")
                }
                Text("从菜单栏的「诗」可以随时换一首。桌面文件照常点击；退出应用后，恢复原来的桌面。")
                    .font(.system(size: 11)).foregroundStyle(.secondary).lineSpacing(4)
            }.frame(maxWidth: .infinity)

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    setting("显示方式") {
                        Picker("显示方式", selection: $store.preferences.mode) {
                            ForEach(DesktopMode.allCases) { Text($0.name).tag($0) }
                        }.pickerStyle(.segmented).labelsHidden()
                    }
                    if store.preferences.mode == .artwork {
                        Toggle("壁纸随诗意变化", isOn: Binding(get: { store.preferences.adaptsAtmosphere }, set: { store.preferences.followsPoem = $0 }))
                            .font(.system(size: 12))
                        Toggle("深色模式自动夜调", isOn: Binding(get: { store.preferences.adaptsSystemAppearance }, set: { store.preferences.followsSystemDarkMode = $0 }))
                            .font(.system(size: 12))
                        if store.preferences.adaptsAtmosphere {
                            let style = PoemAtmosphere.resolve(store.current, forceNight: store.preferences.adaptsSystemAppearance && PoemCanvas.isSystemDarkMode)
                            HStack(spacing: 10) {
                                Circle().fill(Color(nsColor: NSColor(hex: style.mountainHex))).frame(width: 20, height: 20)
                                VStack(alignment: .leading, spacing: 5) {
                                    Text("此刻：\(style.mood.name)\(style.isNight ? " · 夜" : "")").font(.system(size: 12, weight: .medium))
                                    Text("换诗时，配色与景物一起变化。").font(.system(size: 10)).foregroundStyle(.secondary)
                                }
                            }.padding(12).frame(maxWidth: .infinity, alignment: .leading)
                                .background(Color(nsColor: NSColor(hex: style.backgroundHex)), in: RoundedRectangle(cornerRadius: 8))
                                .foregroundStyle(Color(nsColor: NSColor(hex: style.foregroundHex)))
                        } else {
                        setting("画境配色") {
                            HStack(spacing: 9) {
                                ForEach(ArtworkTheme.allCases) { theme in
                                    Button { store.preferences.theme = theme } label: {
                                        VStack(spacing: 6) {
                                            ZStack(alignment: .bottom) {
                                                RoundedRectangle(cornerRadius: 7).fill(Color(nsColor: NSColor(hex: theme.backgroundHex)))
                                                MountainSwatch().fill(Color(nsColor: NSColor(hex: theme.mountainHex)).opacity(0.7)).clipShape(RoundedRectangle(cornerRadius: 7))
                                            }.frame(height: 39)
                                                .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(store.preferences.theme == theme ? accent : .black.opacity(0.06), lineWidth: store.preferences.theme == theme ? 2 : 1))
                                            Text(theme.name).font(.system(size: 11)).foregroundStyle(store.preferences.theme == theme ? accent : .secondary)
                                        }
                                    }.buttonStyle(.plain).accessibilityLabel("配色\(theme.name)")
                                }
                            }
                        }
                        }
                    } else {
                        setting("文字颜色") {
                            Picker("文字颜色", selection: $store.preferences.overlayInk) {
                                ForEach(OverlayInk.allCases) { Text($0.name).tag($0) }
                            }.pickerStyle(.segmented).labelsHidden()
                        }
                    }
                    setting("排版方向") {
                        Picker("排版方向", selection: Binding(get: { store.preferences.layout }, set: { store.preferences.layoutDirection = $0 })) {
                            ForEach(PoemLayout.allCases) { Text($0.name).tag($0) }
                        }.pickerStyle(.segmented).labelsHidden()
                    }
                    setting("字体") {
                        Picker("字体", selection: $store.preferences.font) { ForEach(PoemFont.allCases) { Text($0.name).tag($0) } }
                            .pickerStyle(.segmented).labelsHidden()
                    }
                    setting("字重") {
                        Picker("字重", selection: Binding(get: { store.preferences.weight }, set: { store.preferences.fontWeight = $0 })) {
                            ForEach(PoemWeight.allCases) { Text($0.name).tag($0) }
                        }.pickerStyle(.segmented).labelsHidden()
                    }
                    setting("垂直位置") {
                        Picker("垂直位置", selection: $store.preferences.position) { ForEach(PoemPosition.allCases) { Text($0.name).tag($0) } }
                            .pickerStyle(.segmented).labelsHidden()
                    }
                    setting("水平位置") {
                        Picker("水平位置", selection: Binding(get: { store.preferences.alignment }, set: { store.preferences.horizontalAlignment = $0 })) {
                            ForEach(PoemAlignment.allCases) { Text($0.name).tag($0) }
                        }.pickerStyle(.segmented).labelsHidden()
                    }
                    setting("字号", trailing: "\(Int(store.preferences.fontScale * 100))%") {
                        Slider(value: $store.preferences.fontScale, in: 0.6...1.6, step: 0.05).accessibilityLabel("诗句字号")
                    }
                    Toggle("极简留白标点", isOn: Binding(get: { store.preferences.usesMinimalPunctuation }, set: { store.preferences.minimalPunctuation = $0 }))
                        .font(.system(size: 12))
                    Divider().opacity(0.6)
                    setting("轮换诗库", trailing: "\(store.rotationCount) 首") {
                        Picker("轮换诗库", selection: Binding(get: { store.preferences.scope }, set: { store.setReadingScope($0) })) {
                            ForEach(ReadingScope.allCases) { scope in Text("\(scope.name) · \(store.count(in: scope))").tag(scope) }
                        }.labelsHidden()
                        Text(store.preferences.scope.detail).font(.system(size: 10)).foregroundStyle(.secondary)
                    }
                    HStack {
                        sectionLabel("自动换诗")
                        Spacer()
                        Picker("自动换诗", selection: Binding(get: { store.preferences.rotation }, set: { store.setRotation($0) })) {
                            ForEach(Rotation.allCases) { Text($0.name).tag($0) }
                        }.labelsHidden().frame(width: 145)
                    }
                    Toggle("暂停自动换诗", isOn: $store.preferences.paused).font(.system(size: 12))
                    Toggle("只轮换收藏的诗", isOn: $store.preferences.favoritesOnly).font(.system(size: 12))
                    if store.preferences.favoritesOnly && store.favoriteCount == 0 {
                        Text("收藏后生效；目前仍从所选诗库中轮换。").font(.system(size: 10)).foregroundStyle(.secondary)
                    }
                    Divider().opacity(0.6)
                    if store.preferences.mode == .artwork {
                        Toggle("显示淡字点缀", isOn: $store.preferences.showWatermark).font(.system(size: 12))
                    }
                    Toggle("所有显示器都显示", isOn: $store.preferences.allDisplays).font(.system(size: 12))
                    Toggle("登录 Mac 时启动", isOn: Binding(get: { login.enabled || login.requiresApproval }, set: { login.setEnabled($0) }))
                        .font(.system(size: 12))
                    if login.requiresApproval {
                        Button("前往系统设置允许启动") { SMAppService.openSystemSettingsLoginItems() }.font(.system(size: 11))
                    }
                    Text("\(store.poems.count) 首离线诗词 · 无需联网\n设置会自动保存")
                        .font(.system(size: 10)).foregroundStyle(.tertiary).lineSpacing(4).padding(.top, 1)
                }.padding(.trailing, 5).padding(.bottom, 10)
            }.frame(width: 290)
        }.padding(30).frame(maxHeight: .infinity, alignment: .top)
    }

    private var library: some View {
        VStack(spacing: 17) {
            HStack(spacing: 14) {
                TextField("搜索诗句、篇名或作者", text: $search).textFieldStyle(.roundedBorder).frame(maxWidth: 320)
                Picker("筛选", selection: $filter) {
                    Text("全部").tag(0)
                    Text("收藏 \(store.favoriteCount)").tag(1)
                    Text("自选").tag(2)
                    Text("隐藏 \(store.hiddenCount)").tag(3)
                }.pickerStyle(.segmented).frame(width: 310).labelsHidden()
                Spacer()
                Button { showingAdd = true } label: { Label("添加诗词", systemImage: "plus") }.buttonStyle(.bordered)
            }
            HStack {
                Picker("浏览诗库", selection: $libraryScope) {
                    ForEach([ReadingScope.all, .discovery, .classics]) { scope in Text("\(scope.name) · \(store.count(in: scope))").tag(scope) }
                }.labelsHidden().frame(width: 200)
                Text("\(Set(filteredPoems.map(\.author)).count) 位作者 · \(filteredPoems.count) 首")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
                Spacer()
                Text("轮换中：\(store.preferences.scope.name)").font(.system(size: 11)).foregroundStyle(.secondary)
            }
            ScrollView {
                LazyVStack(spacing: 0) {
                    if filteredPoems.isEmpty {
                        VStack(spacing: 10) {
                            Image(systemName: "book.closed").font(.system(size: 28)).foregroundStyle(.tertiary)
                            Text(filter == 1 ? "喜欢的诗，点一下爱心就会留在这里。" : (filter == 3 ? "还没有隐藏任何诗词。" : "这里还没有诗词。")).font(.system(size: 13)).foregroundStyle(.secondary)
                        }.frame(maxWidth: .infinity).padding(.top, 80)
                    }
                    ForEach(filteredPoems) { poem in
                        HStack(spacing: 18) {
                            Button { store.toggleFavorite(poem) } label: {
                                Image(systemName: store.preferences.favoriteIDs.contains(poem.id) ? "heart.fill" : "heart")
                                    .foregroundStyle(store.preferences.favoriteIDs.contains(poem.id) ? accent : .secondary)
                            }.buttonStyle(.plain).accessibilityLabel("收藏\(poem.title)")
                            VStack(alignment: .leading, spacing: 7) {
                                Text(poem.quote.replacingOccurrences(of: "\n", with: "")).font(.system(size: 16, design: .serif))
                                Text(poem.attribution).font(.system(size: 11)).foregroundStyle(.secondary)
                            }.frame(maxWidth: .infinity, alignment: .leading)
                            if store.isHidden(poem) {
                                Button("恢复轮换") { store.toggleHidden(poem) }.buttonStyle(.borderless)
                            }
                            Button("全文") { selectedPoem = poem }.buttonStyle(.borderless)
                            Button(store.current.id == poem.id ? "正在显示" : "放到桌面") { store.select(poem) }
                                .buttonStyle(.bordered).disabled(store.current.id == poem.id)
                            if poem.id.hasPrefix("custom-") {
                                Button { store.delete(poem) } label: { Image(systemName: "trash") }
                                    .buttonStyle(.borderless).help("删除自己添加的诗词")
                            }
                        }.padding(.vertical, 18).padding(.horizontal, 13)
                            .background(store.current.id == poem.id ? accent.opacity(0.045) : .clear)
                        Divider().opacity(0.35)
                    }
                }
            }
        }.padding(30).frame(maxHeight: .infinity)
    }

    private var filteredPoems: [Poem] {
        store.poems.filter {
            libraryScope.contains($0) &&
            (filter != 1 || store.preferences.favoriteIDs.contains($0.id)) &&
            (filter != 2 || $0.id.hasPrefix("custom-")) &&
            (filter != 3 || store.isHidden($0)) &&
            (search.isEmpty || ($0.quote + $0.title + $0.author).localizedCaseInsensitiveContains(search))
        }
    }
    private var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.5"
    }
    private var screenAspect: CGFloat {
        let frame = NSScreen.screens.first?.frame ?? NSRect(x: 0, y: 0, width: 1600, height: 1000)
        return frame.width / frame.height
    }
    private func loadWallpaper() {
        guard let screen = NSScreen.screens.first, let url = NSWorkspace.shared.desktopImageURL(for: screen) else { return }
        wallpaper = NSImage(contentsOf: url)
    }
    private func sectionLabel(_ title: String) -> some View {
        Text(title).font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary)
    }
    private func setting<Content: View>(_ title: String, trailing: String = "", @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack { sectionLabel(title); Spacer(); Text(trailing).font(.system(size: 10)).foregroundStyle(.tertiary) }
            content()
        }
    }
}

private struct MountainSwatch: Shape {
    func path(in r: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: 0, y: r.height * 0.65))
            p.addCurve(to: CGPoint(x: r.width * 0.6, y: r.height * 0.65), control1: CGPoint(x: r.width * 0.2, y: r.height * 0.10), control2: CGPoint(x: r.width * 0.3, y: r.height))
            p.addQuadCurve(to: CGPoint(x: r.width, y: r.height * 0.5), control: CGPoint(x: r.width * 0.83, y: r.height * 0.30))
            p.addLine(to: CGPoint(x: r.width, y: r.height))
            p.addLine(to: CGPoint(x: 0, y: r.height))
            p.closeSubpath()
        }
    }
}

struct PoemDetailView: View {
    let poem: Poem
    @ObservedObject var store: PoemStore
    @Environment(\.dismiss) var dismiss
    var body: some View {
        VStack(spacing: 20) {
            Text(poem.title).font(.system(size: 23, weight: .medium, design: .serif)).multilineTextAlignment(.center)
            Text("〔\(poem.dynasty)〕\(poem.author)").font(.system(size: 12)).foregroundStyle(.secondary)
            if let collection = poem.sourceCollection {
                HStack(spacing: 8) {
                    Text(collection).font(.system(size: 10)).foregroundStyle(.secondary)
                    if let source = poem.sourceURL, let url = URL(string: source) {
                        Link("原文来源", destination: url).font(.system(size: 10))
                    }
                }
            }
            ScrollView {
                Text(poem.fullText.isEmpty ? poem.quote : poem.fullText)
                    .font(.system(size: 18, design: .serif)).lineSpacing(13).multilineTextAlignment(.center)
                    .textSelection(.enabled).frame(maxWidth: .infinity).padding(.vertical, 12)
            }
            HStack {
                Button(store.preferences.favoriteIDs.contains(poem.id) ? "取消收藏" : "收藏") { store.toggleFavorite(poem) }
                Spacer()
                Button("放到桌面") { store.select(poem); dismiss() }.buttonStyle(.borderedProminent)
                Button("关闭") { dismiss() }.keyboardShortcut(.cancelAction)
            }
        }.padding(35).frame(width: 570, height: 560).background(paper).tint(accent).preferredColorScheme(.light)
    }
}

private struct AddPoemView: View {
    @ObservedObject var store: PoemStore
    @Environment(\.dismiss) var dismiss
    @State private var quote = ""
    @State private var title = ""
    @State private var author = ""
    @State private var dynasty = ""
    @State private var fullText = ""
    @State private var error = ""
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("留一句，给自己").font(.system(size: 23, weight: .medium, design: .serif))
            Text("加入喜欢的诗词，和内置诗词一起轮换。").font(.system(size: 12)).foregroundStyle(.secondary)
            Form {
                TextField("桌面诗句", text: $quote)
                TextField("篇名", text: $title)
                TextField("作者", text: $author)
                TextField("朝代（可选）", text: $dynasty)
            }.textFieldStyle(.roundedBorder)
            Text("全文（可选）").font(.system(size: 12)).foregroundStyle(.secondary)
            TextEditor(text: $fullText).font(.system(size: 14, design: .serif)).frame(height: 140)
                .padding(5).background(.white).clipShape(RoundedRectangle(cornerRadius: 6))
            if !error.isEmpty { Text(error).font(.system(size: 11)).foregroundStyle(.red) }
            HStack {
                Text("诗句最多 100 字").font(.system(size: 10)).foregroundStyle(.secondary)
                Spacer()
                Button("取消") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("添加并显示") {
                    do { try store.add(quote: quote, title: title, author: author, dynasty: dynasty, fullText: fullText); dismiss() }
                    catch { self.error = error.localizedDescription }
                }.buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
            }
        }.padding(30).frame(width: 470).background(paper).tint(accent).preferredColorScheme(.light)
    }
}
