import UIKit

/// Offline dashboard preview and boot-animation player for the Yadea output settings.
/// Uses bundled HomeDashboards artwork and the same offline renderer as YadaFlow's home preview.
@MainActor
final class YadeaDashboardPreviewController: UIViewController {
    private let preview = UIImageView()
    private let styleControl = UISegmentedControl(items: DashboardStyle.selectableCases.map(\.shortTitle))
    private let sizeControl = UISegmentedControl(items: ["4.3 寸", "5 寸", "6 寸", "7 寸"])
    private let appearanceSwitch = UISwitch()
    private let playButton = UIButton(type: .system)
    private let statusLabel = UILabel()
    private let player = DashboardInlineBootPlayer()
    private let autoPlay: Bool
    private var didAutoPlay = false

    private var style: DashboardStyle
    private var profile: YadeaInstrumentProfile
    private var isDark: Bool
    private var stillImage: UIImage?
    private var aspectConstraint: NSLayoutConstraint?

    init(style: DashboardStyle, profile: YadeaInstrumentProfile, initialDark: Bool, autoPlay: Bool = false) {
        self.style = style
        self.profile = profile
        self.isDark = initialDark
        self.autoPlay = autoPlay
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = CWL("表盘预览与开机动画")
        view.backgroundColor = .systemGroupedBackground
        buildLayout()
        refreshPreview()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard autoPlay, !didAutoPlay else { return }
        didAutoPlay = true
        togglePlayback()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        stopPlayback()
    }

    private func buildLayout() {
        let scroll = UIScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scroll)
        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scroll.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            scroll.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 16
        stack.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor, constant: 16),
            stack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -24),
            stack.leadingAnchor.constraint(equalTo: scroll.frameLayoutGuide.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: scroll.frameLayoutGuide.trailingAnchor, constant: -16)
        ])

        preview.contentMode = .scaleAspectFit
        preview.backgroundColor = .black
        preview.layer.cornerRadius = 12
        preview.clipsToBounds = true
        preview.isUserInteractionEnabled = true
        preview.isAccessibilityElement = true
        preview.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(togglePlayback)))
        applyAspectConstraint()
        stack.addArrangedSubview(preview)

        statusLabel.font = .preferredFont(forTextStyle: .footnote)
        statusLabel.textColor = .secondaryLabel
        statusLabel.numberOfLines = 0
        statusLabel.adjustsFontForContentSizeCategory = true
        stack.addArrangedSubview(statusLabel)

        styleControl.selectedSegmentIndex = style.segmentIndex
        styleControl.accessibilityLabel = CWL("表盘主题")
        styleControl.addTarget(self, action: #selector(styleChanged), for: .valueChanged)
        stack.addArrangedSubview(labeled(CWL("表盘主题"), styleControl))

        let sizeIndex = YadeaInstrumentProfile.settingsOrder.firstIndex(of: profile) ?? 1
        sizeControl.selectedSegmentIndex = sizeIndex
        sizeControl.accessibilityLabel = CWL("仪表尺寸")
        sizeControl.addTarget(self, action: #selector(sizeChanged), for: .valueChanged)
        stack.addArrangedSubview(labeled(CWL("仪表尺寸"), sizeControl))

        appearanceSwitch.isOn = isDark
        appearanceSwitch.addTarget(self, action: #selector(appearanceChanged), for: .valueChanged)
        let appearanceRow = UIStackView(arrangedSubviews: [makeLabel(CWL("夜间配色预览")), UIView(), appearanceSwitch])
        appearanceRow.axis = .horizontal
        appearanceRow.alignment = .center
        stack.addArrangedSubview(appearanceRow)

        var config = UIButton.Configuration.filled()
        config.title = CWL("播放开机动画")
        config.image = UIImage(systemName: "play.fill")
        config.imagePadding = 8
        playButton.configuration = config
        playButton.addTarget(self, action: #selector(togglePlayback), for: .touchUpInside)
        stack.addArrangedSubview(playButton)

        let footer = makeLabel(CWL("表盘预览为离线渲染，不会连接仪表或投屏。M Power 为静态预览；领航与 F1 支持开机动画播放入口，播放在离开本页后自动停止。"))
        footer.font = .preferredFont(forTextStyle: .footnote)
        footer.textColor = .secondaryLabel
        stack.addArrangedSubview(footer)
    }

    private func makeLabel(_ text: String) -> UILabel {
        let label = UILabel()
        label.text = text
        label.font = .preferredFont(forTextStyle: .body)
        label.adjustsFontForContentSizeCategory = true
        label.numberOfLines = 0
        return label
    }

    private func labeled(_ title: String, _ control: UIView) -> UIView {
        let stack = UIStackView(arrangedSubviews: [makeLabel(title), control])
        stack.axis = .vertical
        stack.spacing = 8
        return stack
    }

    private func applyAspectConstraint() {
        aspectConstraint?.isActive = false
        let constraint = preview.heightAnchor.constraint(equalTo: preview.widthAnchor,
            multiplier: CGFloat(profile.height) / CGFloat(profile.width))
        constraint.priority = .defaultHigh
        constraint.isActive = true
        aspectConstraint = constraint
    }

    private var profileIndex: Int {
        YadeaInstrumentProfile.settingsOrder.firstIndex(of: profile) ?? 1
    }

    private func refreshPreview() {
        stillImage = DashboardHomeArtwork.image(style: style, index: profileIndex, dark: isDark)
        preview.image = stillImage
        preview.accessibilityLabel = "\(style.shortTitle) \(profile.title) \(isDark ? CWL("夜间") : CWL("日间"))"
        let supported = style == .track || style == .navFirst
        playButton.isEnabled = supported
        playButton.configuration?.title = player.isPlaying ? CWL("停止播放") : CWL("播放开机动画")
        playButton.configuration?.image = UIImage(systemName: player.isPlaying ? "stop.fill" : "play.fill")
        statusLabel.text = supported
            ? CWL("当前：{1} · {2} · {3}", [style.shortTitle, profile.title, isDark ? CWL("夜间") : CWL("日间")])
            : CWL("当前：{1} · {2} · {3}。M Power 主题暂无开机动画，可切换到领航或 F1 预览。", [style.shortTitle, profile.title, isDark ? CWL("夜间") : CWL("日间")])
    }

    @objc private func styleChanged() {
        stopPlayback()
        style = DashboardStyle.fromSegmentIndex(styleControl.selectedSegmentIndex)
        refreshPreview()
    }

    @objc private func sizeChanged() {
        stopPlayback()
        let profiles = YadeaInstrumentProfile.settingsOrder
        let index = sizeControl.selectedSegmentIndex
        guard profiles.indices.contains(index) else { return }
        profile = profiles[index]
        applyAspectConstraint()
        refreshPreview()
    }

    @objc private func appearanceChanged() {
        stopPlayback()
        isDark = appearanceSwitch.isOn
        refreshPreview()
    }

    @objc private func togglePlayback() {
        if player.isPlaying {
            stopPlayback()
            return
        }
        guard style == .track || style == .navFirst else { return }
        preview.layer.removeAllAnimations()
        let started = player.play(style: style, profile: profile, isLight: !isDark, onFrame: { [weak self] image in
            self?.preview.image = image
        }, completion: { [weak self] in
            self?.finishPlaybackUI()
        })
        if started {
            playButton.configuration?.title = CWL("停止播放")
            playButton.configuration?.image = UIImage(systemName: "stop.fill")
            statusLabel.text = CWL("正在播放开机动画演示（离线渲染）…")
            preview.accessibilityLabel = CWL("离线开机演示，非实时数据")
        }
    }

    private func stopPlayback() {
        guard player.isPlaying else { return }
        player.stop()
        finishPlaybackUI()
    }

    private func finishPlaybackUI() {
        preview.image = stillImage
        preview.accessibilityLabel = "\(style.shortTitle) \(profile.title) \(isDark ? CWL("夜间") : CWL("日间"))"
        let supported = style == .track || style == .navFirst
        playButton.isEnabled = supported
        playButton.configuration?.title = CWL("播放开机动画")
        playButton.configuration?.image = UIImage(systemName: "play.fill")
        statusLabel.text = CWL("当前：{1} · {2} · {3}", [style.shortTitle, profile.title, isDark ? CWL("夜间") : CWL("日间")])
    }
}
