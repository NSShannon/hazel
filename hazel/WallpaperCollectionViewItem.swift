import AppKit

class WallpaperCollectionViewItem: NSCollectionViewItem {
    static let identifier = NSUserInterfaceItemIdentifier("WallpaperCollectionViewItem")

    private let cardWidth: CGFloat = 160
    private let cardHeight: CGFloat = 140
    private let thumbnailWidth: CGFloat = 140
    private let thumbnailHeight: CGFloat = 79

    private let containerView = NSView()
    private let thumbnailImageView = NSImageView()
    private let selectionBorderView = NSView()
    private let checkmarkImageView = NSImageView()
    private let titleField = NSTextField(labelWithString: "")

    var onToggleLoop: (() -> Void)?
    var onToggleMute: (() -> Void)?
    var onRemove: (() -> Void)?
    var thumbnailLoader: ((WallpaperItem) -> NSImage?)?

    private var wallpaperItem: WallpaperItem?

    override func loadView() {
        let root = NSView(frame: NSRect(x: 0, y: 0, width: cardWidth, height: cardHeight))

        containerView.frame = root.bounds
        containerView.autoresizingMask = [.width, .height]
        containerView.wantsLayer = true
        containerView.layer?.cornerRadius = 8
        root.addSubview(containerView)

        let thumbnailFrame = NSRect(
            x: (cardWidth - thumbnailWidth) / 2,
            y: cardHeight - 8 - thumbnailHeight,
            width: thumbnailWidth,
            height: thumbnailHeight
        )

        thumbnailImageView.frame = thumbnailFrame
        thumbnailImageView.imageScaling = .scaleProportionallyUpOrDown
        thumbnailImageView.wantsLayer = true
        thumbnailImageView.layer?.cornerRadius = 4
        thumbnailImageView.layer?.masksToBounds = true
        thumbnailImageView.layer?.backgroundColor = NSColor.gray.withAlphaComponent(0.3).cgColor
        containerView.addSubview(thumbnailImageView)

        selectionBorderView.frame = thumbnailFrame
        selectionBorderView.wantsLayer = true
        selectionBorderView.layer?.cornerRadius = 4
        selectionBorderView.layer?.borderWidth = 3
        selectionBorderView.layer?.borderColor = NSColor.controlAccentColor.cgColor
        selectionBorderView.isHidden = true
        containerView.addSubview(selectionBorderView)

        checkmarkImageView.frame = NSRect(x: thumbnailFrame.midX - 12, y: thumbnailFrame.midY - 12, width: 24, height: 24)
        checkmarkImageView.image = NSImage(systemSymbolName: "checkmark.circle.fill", accessibilityDescription: nil)
        checkmarkImageView.contentTintColor = .controlAccentColor
        checkmarkImageView.isHidden = true
        containerView.addSubview(checkmarkImageView)

        titleField.frame = NSRect(x: 8, y: 8, width: cardWidth - 16, height: 16)
        titleField.font = .systemFont(ofSize: 11)
        titleField.alignment = .center
        titleField.lineBreakMode = .byTruncatingMiddle
        titleField.autoresizingMask = [.width]
        containerView.addSubview(titleField)

        view = root
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        let menu = NSMenu()
        menu.delegate = self
        let loopItem = NSMenuItem(title: "Disable Loop", action: #selector(toggleLoop), keyEquivalent: "")
        let muteItem = NSMenuItem(title: "Mute", action: #selector(toggleMute), keyEquivalent: "")
        let removeItem = NSMenuItem(title: "Remove", action: #selector(remove), keyEquivalent: "")
        for menuItem in [loopItem, muteItem, removeItem] {
            menuItem.target = self
        }
        menu.addItem(loopItem)
        menu.addItem(muteItem)
        menu.addItem(NSMenuItem.separator())
        menu.addItem(removeItem)
        view.menu = menu
    }

    func configure(with item: WallpaperItem, isSelected: Bool) {
        wallpaperItem = item
        titleField.stringValue = item.title
        selectionBorderView.isHidden = !isSelected
        checkmarkImageView.isHidden = !isSelected
        containerView.layer?.backgroundColor = (isSelected
            ? NSColor.controlAccentColor.withAlphaComponent(0.15)
            : NSColor.gray.withAlphaComponent(0.1)).cgColor

        thumbnailImageView.image = NSImage(systemSymbolName: "video.fill", accessibilityDescription: nil)
        loadThumbnail(for: item)
    }

    private func loadThumbnail(for item: WallpaperItem) {
        guard let loader = thumbnailLoader else { return }
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let image = loader(item) else { return }
            DispatchQueue.main.async {
                // the item view may have been recycled for a different wallpaper by the time this returns
                guard self?.wallpaperItem?.id == item.id else { return }
                self?.thumbnailImageView.image = image
            }
        }
    }

    @objc private func toggleLoop() { onToggleLoop?() }
    @objc private func toggleMute() { onToggleMute?() }
    @objc private func remove() { onRemove?() }
}

extension WallpaperCollectionViewItem: NSMenuDelegate {
    func menuNeedsUpdate(_ menu: NSMenu) {
        guard let item = wallpaperItem else { return }
        menu.items[0].title = item.isLooping ? "Disable Loop" : "Enable Loop"
        menu.items[1].title = item.isMuted ? "Unmute" : "Mute"
    }
}
