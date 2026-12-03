import AppKit
import UniformTypeIdentifiers

private enum AppConstants {
    static let githubURL = URL(string: "https://github.com/NSShannon/hazel")!
    static let allowedMovieTypes: [UTType] = [.movie, .mpeg4Movie, .quickTimeMovie]
}

// MARK: - View Controller
class ManagementViewController: NSViewController {
    private let store: WallpaperStore
    private let controller: WallpaperController

    private let collectionView = NSCollectionView()
    private let scrollView = NSScrollView()

    init(store: WallpaperStore, controller: WallpaperController) {
        self.store = store
        self.controller = controller
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    override func loadView() {
        view = NSView(frame: NSRect(x: 0, y: 0, width: 600, height: 340))
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        let header = makeHeader()
        setupCollectionView()

        view.addSubview(header)
        view.addSubview(scrollView)

        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: view.topAnchor, constant: 20),
            header.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            header.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),

            scrollView.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 16),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        NotificationCenter.default.addObserver(self, selector: #selector(reloadData), name: .wallpapersDidChange, object: store)
        NotificationCenter.default.addObserver(self, selector: #selector(reloadData), name: .activeWallpaperDidChange, object: store)
    }

    // MARK: - Header

    private var appVersionString: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.0"
        return "v\(version)"
    }

    private func makeHeader() -> NSView {
        let logo = NSImageView(image: NSImage(named: "Logo") ?? NSImage())
        logo.imageScaling = .scaleProportionallyUpOrDown
        logo.translatesAutoresizingMaskIntoConstraints = false
        logo.widthAnchor.constraint(equalToConstant: 120).isActive = true
        logo.heightAnchor.constraint(equalToConstant: 120).isActive = true

        let titleLabel = NSTextField(labelWithString: "Hazel")
        titleLabel.font = .systemFont(ofSize: 28, weight: .bold)
        titleLabel.alignment = .right

        let versionLabel = NSTextField(labelWithString: appVersionString)
        versionLabel.font = .systemFont(ofSize: 15)
        versionLabel.textColor = .secondaryLabelColor
        versionLabel.alignment = .right

        let githubButton = NSButton(image: NSImage(named: "GitHubLogo") ?? NSImage(), target: self, action: #selector(openGitHub))
        githubButton.isBordered = false
        githubButton.imageScaling = .scaleProportionallyDown
        githubButton.toolTip = "Visit the GitHub repository"
        githubButton.wantsLayer = true
        githubButton.layer?.backgroundColor = NSColor.white.cgColor
        githubButton.layer?.cornerRadius = 8
        githubButton.layer?.masksToBounds = true
        githubButton.translatesAutoresizingMaskIntoConstraints = false
        githubButton.widthAnchor.constraint(equalToConstant: 36).isActive = true
        githubButton.heightAnchor.constraint(equalToConstant: 36).isActive = true

        let addButton = NSButton(title: "Add Wallpaper", target: self, action: #selector(addWallpaperTapped))
        addButton.bezelStyle = .rounded

        let linksRow = NSStackView(views: [githubButton, addButton])
        linksRow.orientation = .horizontal
        linksRow.spacing = 8

        let textStack = NSStackView(views: [titleLabel, versionLabel, linksRow])
        textStack.orientation = .vertical
        textStack.alignment = .trailing
        textStack.spacing = 8

        let headerStack = NSStackView(views: [logo, NSView(), textStack])
        headerStack.orientation = .horizontal
        headerStack.spacing = 16
        headerStack.translatesAutoresizingMaskIntoConstraints = false
        return headerStack
    }

    @objc private func openGitHub() {
        NSWorkspace.shared.open(AppConstants.githubURL)
    }

    // MARK: - Collection view

    private func setupCollectionView() {
        let layout = NSCollectionViewFlowLayout()
        layout.itemSize = NSSize(width: 160, height: 140)
        layout.minimumInteritemSpacing = 16
        layout.minimumLineSpacing = 16
        layout.sectionInset = NSEdgeInsets(top: 0, left: 20, bottom: 20, right: 20)

        collectionView.collectionViewLayout = layout
        collectionView.dataSource = self
        collectionView.delegate = self
        collectionView.isSelectable = true
        collectionView.backgroundColors = [.clear]
        collectionView.register(WallpaperCollectionViewItem.self, forItemWithIdentifier: WallpaperCollectionViewItem.identifier)

        scrollView.documentView = collectionView
        scrollView.hasVerticalScroller = true
        scrollView.drawsBackground = false
        scrollView.translatesAutoresizingMaskIntoConstraints = false
    }

    @objc private func reloadData() {
        collectionView.reloadData()
    }

    // MARK: - Wallpaper actions

    private func toggleLoop(for item: WallpaperItem) {
        store.toggleLoop(for: item)
        if store.activeWallpaperID == item.id, let updated = store.wallpapers.first(where: { $0.id == item.id }) {
            controller.setWallpaper(updated)
        }
    }

    private func toggleMute(for item: WallpaperItem) {
        store.toggleMute(for: item)
        if store.activeWallpaperID == item.id, let updated = store.wallpapers.first(where: { $0.id == item.id }) {
            controller.setWallpaper(updated)
        }
    }

    private func removeWallpaper(_ item: WallpaperItem) {
        if store.activeWallpaperID == item.id {
            controller.clearWallpaper()
        }
        store.removeWallpaper(item)
    }

    // MARK: - Import

    @objc private func addWallpaperTapped() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = AppConstants.allowedMovieTypes
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.canChooseFiles = true

        guard let window = view.window else { return }
        panel.beginSheetModal(for: window) { [weak self] response in
            guard response == .OK else { return }
            self?.handleFileImport(urls: panel.urls)
        }
    }

    private func handleFileImport(urls: [URL]) {
        var lastAddedItem: WallpaperItem?
        var duplicateName: String?

        for url in urls {
            let fileName = url.deletingPathExtension().lastPathComponent
            if store.wallpapers.contains(where: { $0.title == fileName }) {
                duplicateName = fileName
                continue
            }
            if let item = store.addWallpaper(url: url) {
                lastAddedItem = item
            }
        }

        if let duplicateName {
            showAlert(title: "Wallpaper Already Exists", message: "The wallpaper \"\(duplicateName)\" is already in your library.")
        }

        if let itemToActivate = lastAddedItem {
            store.setActiveWallpaper(itemToActivate)
            controller.setWallpaper(itemToActivate)
        }
    }

    private func showAlert(title: String, message: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.addButton(withTitle: "OK")
        if let window = view.window {
            alert.beginSheetModal(for: window)
        } else {
            alert.runModal()
        }
    }
}

// MARK: - NSCollectionViewDataSource
extension ManagementViewController: NSCollectionViewDataSource {
    func collectionView(_ collectionView: NSCollectionView, numberOfItemsInSection section: Int) -> Int {
        store.wallpapers.count
    }

    func collectionView(_ collectionView: NSCollectionView, itemForRepresentedObjectAt indexPath: IndexPath) -> NSCollectionViewItem {
        let item = collectionView.makeItem(withIdentifier: WallpaperCollectionViewItem.identifier, for: indexPath)
        guard let cardItem = item as? WallpaperCollectionViewItem else { return item }

        let wallpaper = store.wallpapers[indexPath.item]
        cardItem.thumbnailLoader = { [store] item in store.loadThumbnailImage(for: item) }
        cardItem.configure(with: wallpaper, isSelected: store.activeWallpaperID == wallpaper.id)
        cardItem.onToggleLoop = { [weak self] in self?.toggleLoop(for: wallpaper) }
        cardItem.onToggleMute = { [weak self] in self?.toggleMute(for: wallpaper) }
        cardItem.onRemove = { [weak self] in self?.removeWallpaper(wallpaper) }
        return cardItem
    }
}

// MARK: - NSCollectionViewDelegate
extension ManagementViewController: NSCollectionViewDelegate {
    func collectionView(_ collectionView: NSCollectionView, didSelectItemsAt indexPaths: Set<IndexPath>) {
        guard let indexPath = indexPaths.first else { return }
        let wallpaper = store.wallpapers[indexPath.item]
        store.setActiveWallpaper(wallpaper)
        controller.setWallpaper(wallpaper)
    }
}

// MARK: - Window Controller
class ManagementWindowController: NSObject, NSWindowDelegate {
    private var panel: NSPanel?

    func showPanel(store: WallpaperStore, controller: WallpaperController) {
        if let existingPanel = panel {
            existingPanel.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        // Modern macOS Window Styling
        let newPanel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 600, height: 340),
            styleMask: [.titled, .closable, .resizable, .fullSizeContentView, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        newPanel.title = "hazel"
        newPanel.titleVisibility = .hidden // Hides the text title for a cleaner look
        newPanel.titlebarAppearsTransparent = true // Merges the titlebar with the content
        newPanel.isMovableByWindowBackground = true // User can drag the window from anywhere
        newPanel.contentViewController = ManagementViewController(store: store, controller: controller)
        newPanel.minSize = NSSize(width: 600, height: 340)
        newPanel.isReleasedWhenClosed = false
        newPanel.level = .floating // Keeps it above other windows
        newPanel.center()
        newPanel.delegate = self

        panel = newPanel
        newPanel.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func closePanel() {
        panel?.close()
    }

    // Listen for the user clicking the red 'X' button
    func windowWillClose(_ notification: Notification) {
        panel = nil
    }
}
