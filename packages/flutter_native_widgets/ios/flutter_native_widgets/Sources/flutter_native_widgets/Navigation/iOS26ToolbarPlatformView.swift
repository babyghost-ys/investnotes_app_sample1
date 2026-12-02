import UIKit
import Flutter

// MARK: - Factory
class iOS26ToolbarFactory: NSObject, FlutterPlatformViewFactory {
    private var messenger: FlutterBinaryMessenger

    init(messenger: FlutterBinaryMessenger) {
        self.messenger = messenger
        super.init()
    }

    func create(
        withFrame frame: CGRect,
        viewIdentifier viewId: Int64,
        arguments args: Any?
    ) -> FlutterPlatformView {
        return iOS26ToolbarPlatformView(
            frame: frame,
            viewIdentifier: viewId,
            arguments: args,
            binaryMessenger: messenger
        )
    }

    func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
        return FlutterStandardMessageCodec.sharedInstance()
    }
}

// MARK: - Native navigation state anchor
private final class ToolbarContainerView: UIView {
    var onWindowChange: (() -> Void)?
    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool { false }
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? { nil }
    override func didMoveToWindow() {
        super.didMoveToWindow()
        onWindowChange?()
    }
}

/// The platform view is a state/channel anchor. The real native bar belongs to
/// NativeNavigationHost, outside the Flutter surface that it navigates.
class iOS26ToolbarPlatformView: NSObject, FlutterPlatformView, NativeNavigationPage {
    private let containerView: ToolbarContainerView
    private let navigationItem = UINavigationItem()
    private let channel: FlutterMethodChannel
    private var configuredTint: UIColor?
    private var hidesButtonBackground = false
    private var barColor: Int?
    private var usesLargeTitle = false
    /// What VoiceOver says for the title in place of its text; nil reads
    /// the title as shown.
    private var semanticTitle: String?
    /// The title as drawn. Held apart from the item's title, which carries
    /// the spoken title while a semantic one is set.
    private var shownTitle: String?
    private var verticalNavigation = false
    private var scrollOffset: CGFloat = 0
    private var scrollGeneration = 0
    private var active = true
    private var covered = false
    private var isDark = false
    private var leadingText: String?
    private var perActionTintTags: Set<Int> = []
    private var configuredActions: NSArray?
    private var lastInset: CGFloat?
    private var lastBarBottom: CGFloat?
    private var lastViewSize: CGSize?
    private var metricsGeneration = -1

    var nativeNavigationItem: UINavigationItem { navigationItem }
    var nativeLargeTitle: Bool { usesLargeTitle }
    var nativeVerticalNavigation: Bool { verticalNavigation }
    var nativeNeedsBack: Bool { leadingText == "" }
    var nativeScrollOffset: CGFloat { scrollOffset }
    var nativeDark: Bool { isDark }
    var nativeTint: UIColor? { glassOnSolidBar ? .label : configuredTint }

    /// Whether the bar's buttons sit on the system's glass over a solid bar.
    /// Glass follows light and dark mode, not the bar's colour, so its symbols
    /// take label contrast; the bar's own foreground stays on the title.
    private var glassOnSolidBar: Bool {
        guard #available(iOS 26.0, *), barColor != nil else { return false }
        return !hidesButtonBackground || verticalNavigation
    }

    init(frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?, binaryMessenger messenger: FlutterBinaryMessenger) {
        containerView = ToolbarContainerView(frame: frame)
        channel = FlutterMethodChannel(name: "flutter_native_widgets/ios26_toolbar_\(viewId)", binaryMessenger: messenger)
        super.init()
        let params = args as? [String: Any] ?? [:]
        isDark = params["isDark"] as? Bool ?? false
        active = params["active"] as? Bool ?? true
        covered = params["covered"] as? Bool ?? false
        usesLargeTitle = params["largeTitle"] as? Bool ?? false
        semanticTitle = params["semanticTitle"] as? String
        verticalNavigation = params["verticalNavigation"] as? Bool ?? false
        scrollOffset = CGFloat(params["scrollOffset"] as? Double ?? 0)
        if let value = params["tint"] as? NSNumber { configuredTint = Self.colorFromARGB(value.intValue) }
        hidesButtonBackground = params["hidesNavigationButtonBackground"] as? Bool ?? false
        configureNavigationAppearance(params)
        configureItems(params)
        applySpokenTitle()
        containerView.onWindowChange = { [weak self] in
            guard let self, self.active, self.containerView.window != nil else { return }
            NativeNavigationHost.connect(self, from: self.containerView)
        }
        channel.setMethodCallHandler { [weak self] call, result in
            self?.handleMethodCall(call, result: result)
        }
    }

    func view() -> UIView { containerView }

    func nativeNavigationLayout(contentInset: CGFloat, barBottom: CGFloat) {
        guard contentInset > 0, barBottom > 0 else { return }
        // The size of the Flutter view the bar was measured against. While
        // the screen turns UIKit measures the new size before Flutter draws
        // it; Dart holds the reading until it does.
        let viewSize = NativeNavigationHost.installed?.flutter.view.bounds.size ?? .zero
        if metricsGeneration != scrollGeneration || lastInset != contentInset
            || lastBarBottom != barBottom || lastViewSize != viewSize {
            metricsGeneration = scrollGeneration
            lastInset = contentInset
            lastBarBottom = barBottom
            lastViewSize = viewSize
            var arguments: [String: Any] = [
                "contentInset": Double(contentInset), "barBottom": Double(barBottom),
                "generation": scrollGeneration
            ]
            if viewSize.width > 0, viewSize.height > 0 {
                arguments["viewWidth"] = Double(viewSize.width)
                arguments["viewHeight"] = Double(viewSize.height)
            }
            channel.invokeMethod("onNavigationMetrics", arguments: arguments)
        }
    }

    func nativeNavigationBack() { leadingTapped() }

    private func layoutScrollController() {
        guard active else { return }
        NativeNavigationHost.connect(self, from: containerView)
        publish()
        NativeNavigationHost.setCovered(self, covered)
    }

    private func applyScrollOffset() {
        guard active else { return }
        NativeNavigationHost.scroll(self)
    }

    deinit {
        channel.setMethodCallHandler(nil)
        NativeNavigationHost.deactivate(self)
    }

    private func configureNavigationAppearance(_ params: [String: Any]) {
        barColor = (params["navigationBarColor"] as? NSNumber)?.intValue
        NativeBarAppearance.apply(
            NativeBarAppearance.make(
                color: barColor,
                shadow: params["navigationBarShadow"] as? Bool == true,
                foreground: configuredTint,
                titleStyle: params["titleStyle"] as? [String: Any]),
            to: navigationItem)
    }

    private func configureButtonBackgrounds() {
        if #available(iOS 26.0, *) {
            for item in (navigationItem.leftBarButtonItems ?? []) + (navigationItem.rightBarButtonItems ?? []) {
                item.hidesSharedBackground = hidesButtonBackground && !verticalNavigation
            }
        }
        // Duo places the bar's controls in the side rail, outside the coloured
        // title bar. Use system label contrast on that page-coloured surface,
        // and on glass over a solid bar.
        let label = glassOnSolidBar || (hidesButtonBackground && verticalNavigation)
        guard label || configuredTint != nil else { return }
        for item in (navigationItem.leftBarButtonItems ?? []) + (navigationItem.rightBarButtonItems ?? [])
        where !perActionTintTags.contains(item.tag) {
            item.tintColor = label ? .label : configuredTint
        }
    }

    /// Hands the item to the navigation host, its spoken title up to date.
    private func publish() {
        applySpokenTitle()
        NativeNavigationHost.update(self)
    }

    /// The bar speaks the item's title and ignores a title view's own label.
    /// With a semantic title, the title text is drawn by a title view styled
    /// with the bar's title attributes, so it looks the same, and the item's
    /// title, which UIKit no longer draws, carries the semantic title for
    /// VoiceOver. Without one, the title is drawn and read as given.
    private func applySpokenTitle() {
        let shown = shownTitle ?? navigationItem.title
        if let image = navigationItem.titleView as? UIImageView {
            image.isAccessibilityElement = true
            image.accessibilityLabel = semanticTitle ?? shown
            image.accessibilityTraits = .header
            navigationItem.title = shown
            return
        }
        guard let spoken = semanticTitle, !usesLargeTitle,
              let title = shown, !title.isEmpty else {
            if navigationItem.titleView is SpokenTitleLabel { navigationItem.titleView = nil }
            navigationItem.title = shown
            return
        }
        var attributes = navigationItem.standardAppearance?.titleTextAttributes ?? [:]
        if attributes[.font] == nil {
            attributes[.font] = UIFont.preferredFont(forTextStyle: .headline)
        }
        if attributes[.foregroundColor] == nil { attributes[.foregroundColor] = UIColor.label }
        let label = (navigationItem.titleView as? SpokenTitleLabel) ?? SpokenTitleLabel()
        label.attributedText = NSAttributedString(string: title, attributes: attributes)
        label.spokenTitle = spoken
        label.sizeToFit()
        navigationItem.titleView = label
        navigationItem.title = spoken
    }

    private func configureItems(_ params: [String: Any]) {
        // Title
        if let title = params["title"] as? String {
            shownTitle = title
            navigationItem.title = title
        }

        configuredActions = params["actions"] as? NSArray
        if params.keys.contains("leading") { leadingText = params["leading"] as? String }
        var leadingItems: [UIBarButtonItem] = []
        if let leading = leadingText {
            if !leading.isEmpty {
                leadingItems.append(UIBarButtonItem(title: leading, style: .plain, target: self, action: #selector(leadingTapped)))
            } else if hidesButtonBackground {
                // A regular native item supports hidesSharedBackground; the
                // automatically generated Back item ignores it on current iOS.
                // On Duo it keeps its glass, but as a regular item it replaces
                // the outgoing leading control in place. The generated item
                // arrives only after the push, so the outgoing control's glass
                // first merged into the status cluster above it.
                let back = UIBarButtonItem(image: UIImage(systemName: "chevron.backward"), style: .plain, target: self, action: #selector(leadingTapped))
                back.accessibilityLabel = "Back"
                leadingItems.append(back)
            }
        }

        // Process actions
        var leftGroup: [UIBarButtonItem] = []
        var rightGroup: [UIBarButtonItem] = []

        if let actions = params["actions"] as? [[String: Any]] {
            // First pass: check if any flexible spacer exists
            let hasFlexible = actions.contains { ($0["spacerAfter"] as? Int) == 2 }

            // Second pass: build buttons
            var foundFlexible = false

            for (index, action) in actions.enumerated() {
                var button: UIBarButtonItem?

                if let menuEntries = action["menu"] as? [[String: Any]] {
                    let menu = makeMenu(menuEntries, actionIndex: index)
                    if let icon = action["icon"] as? String {
                        button = UIBarButtonItem(
                            image: UIImage(systemName: icon) ?? UIImage(named: icon),
                            menu: menu
                        )
                    } else {
                        button = UIBarButtonItem(
                            title: action["title"] as? String,
                            menu: menu
                        )
                    }
                } else if let icon = action["icon"] as? String {
                    button = UIBarButtonItem(
                        image: UIImage(systemName: icon) ?? UIImage(named: icon),
                        style: .plain,
                        target: self,
                        action: #selector(actionTapped(_:))
                    )
                } else if let title = action["title"] as? String {
                    button = UIBarButtonItem(
                        title: title,
                        style: .plain,
                        target: self,
                        action: #selector(actionTapped(_:))
                    )
                }

                if let btn = button {
                    btn.tag = index
                    if let label = action["label"] as? String {
                        btn.accessibilityLabel = label
                        // An icon item still shows only its icon in the bar,
                        // but when the bar runs out of room (the Duo's
                        // vertical bar above a tall tab rail) UIKit folds it
                        // into a "more" menu, which lists it by this title.
                        if btn.image != nil, btn.title == nil { btn.title = label }
                    }

                    // Apply prominent style (iOS 26+)
                    if action["prominent"] as? Bool == true {
                        if #available(iOS 26.0, *) {
                            btn.style = .prominent
                        }
                    }

                    // Apply per-action tint color
                    if let n = action["tint"] as? NSNumber {
                        btn.tintColor = Self.colorFromARGB(n.intValue)
                        perActionTintTags.insert(index)
                    }

                    // If no flexible spacer exists, all go to right
                    // If flexible exists, split by it
                    if !hasFlexible {
                        rightGroup.append(btn)
                    } else if !foundFlexible {
                        leftGroup.append(btn)
                    } else {
                        rightGroup.append(btn)
                    }

                    // Check for spacers
                    if let spacerAfter = action["spacerAfter"] as? Int {
                        if spacerAfter == 1 {
                            // Fixed space
                            if #available(iOS 16.0, *) {
                                if !hasFlexible {
                                    rightGroup.append(.fixedSpace(12))
                                } else if !foundFlexible {
                                    leftGroup.append(.fixedSpace(12))
                                } else {
                                    rightGroup.append(.fixedSpace(12))
                                }
                            }
                        } else if spacerAfter == 2 {
                            // Flexible spacer - mark split point
                            foundFlexible = true
                        }
                    }
                }
            }
        }

        // Assign to navigation item
        // On Duo, match each page's first leading control across pushes and
        // pops, so UIKit morphs one glass item (menu into Back) instead of
        // dissolving the outgoing glass before the incoming one appears.
        // Without glass, a match only swaps the symbol ahead of the titles.
        if #available(iOS 26.0, *), verticalNavigation {
            (leadingItems + leftGroup).first?.identifier = Self.leadingIdentifier
        }
        navigationItem.leftBarButtonItems = leadingItems + leftGroup
        navigationItem.rightBarButtonItems = rightGroup.reversed()
        if let configuredTint {
            for item in (navigationItem.leftBarButtonItems ?? []) + (navigationItem.rightBarButtonItems ?? []) {
                if !perActionTintTags.contains(item.tag) { item.tintColor = configuredTint }
            }
        }
        configureButtonBackgrounds()
        publish()
    }

    /// Builds the menu of a bar button; dividers split it into inline groups
    private func makeMenu(_ entries: [[String: Any]], actionIndex: Int) -> UIMenu {
        var groups: [[UIMenuElement]] = []
        var current: [UIMenuElement] = []

        for (itemIndex, entry) in entries.enumerated() {
            if entry["divider"] as? Bool == true {
                if !current.isEmpty { groups.append(current); current = [] }
                continue
            }

            let title = entry["title"] as? String ?? ""
            let image = (entry["icon"] as? String).flatMap {
                UIImage(systemName: $0) ?? UIImage(named: $0)
            }
            var attributes: UIMenuElement.Attributes = []
            if entry["enabled"] as? Bool == false { attributes.insert(.disabled) }
            if entry["destructive"] as? Bool == true { attributes.insert(.destructive) }

            let subtitle = entry["subtitle"] as? String
            let action = UIAction(
                title: title,
                subtitle: subtitle?.isEmpty == false ? subtitle : nil,
                image: image,
                attributes: attributes,
                state: entry["selected"] as? Bool == true ? .on : .off
            ) { [weak self] _ in
                self?.channel.invokeMethod(
                    "onMenuItemTapped",
                    arguments: ["action": actionIndex, "item": itemIndex]
                )
            }
            current.append(action)
        }
        if !current.isEmpty { groups.append(current) }

        return UIMenu(
            title: "",
            children: groups.map { UIMenu(title: "", options: .displayInline, children: $0) }
        )
    }

    @objc private func leadingTapped() {
        channel.invokeMethod("onLeadingTapped", arguments: nil)
    }

    @objc private func actionTapped(_ sender: UIBarButtonItem) {
        channel.invokeMethod("onActionTapped", arguments: ["index": sender.tag])
    }

    private func handleMethodCall(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        switch call.method {
        case "setActive":
            if let args = call.arguments as? [String: Any], let value = args["active"] as? Bool {
                active = value
                if value { layoutScrollController() } else { NativeNavigationHost.deactivate(self) }
            }
            result(nil)
        case "setCovered":
            if let args = call.arguments as? [String: Any], let value = args["covered"] as? Bool {
                covered = value
                if active { NativeNavigationHost.setCovered(self, value) }
            }
            result(nil)
        case "syncLargeTitleLayout":
            metricsGeneration = -1
            layoutScrollController()
            result(nil)
        case "setNavigationPage":
            if let args = call.arguments as? [String: Any],
               let generation = args["generation"] as? Int,
               generation >= scrollGeneration,
               let offset = args["offset"] as? Double, offset.isFinite {
                scrollGeneration = generation
                scrollOffset = CGFloat(offset)
                metricsGeneration = -1
                UIView.performWithoutAnimation {
                    shownTitle = args["title"] as? String ?? ""
                    navigationItem.title = shownTitle
                    applySpokenTitle()
                    layoutScrollController()
                }
            }
            result(nil)
        case "setScrollOffset":
            if let args = call.arguments as? [String: Any],
               args["generation"] as? Int == scrollGeneration,
               let offset = args["offset"] as? Double, offset.isFinite {
                scrollOffset = CGFloat(offset)
                applyScrollOffset()
            }
            result(nil)
        case "setTitleImage":
            let args = call.arguments as? [String: Any]
            if let data = (args?["bytes"] as? FlutterStandardTypedData)?.data,
               let scale = (args?["scale"] as? NSNumber)?.doubleValue,
               let image = UIImage(data: data, scale: CGFloat(scale)) {
                navigationItem.titleView = UIImageView(image: image)
            } else {
                navigationItem.titleView = nil
            }
            publish()
            NativeNavigationHost.setTitleView(self, navigationItem.titleView)
            result(nil)
        case "setSemanticTitle":
            semanticTitle = (call.arguments as? [String: Any])?["semanticTitle"] as? String
            publish()
            result(nil)
        case "updateTitle":
            if let args = call.arguments as? [String: Any], let title = args["title"] as? String {
                shownTitle = title
                navigationItem.title = title
                publish()
                result(nil)
            } else {
                result(FlutterMethodNotImplemented)
            }
        case "setBrightness":
            if let args = call.arguments as? [String: Any],
               let dark = args["isDark"] as? Bool {
                isDark = dark
                if #available(iOS 13.0, *) {
                    containerView.overrideUserInterfaceStyle = dark ? .dark : .light
                    publish()
                }
            }
            result(nil)
        case "updateActions":
            // Dart resends its actions whenever an anchor is created. Keep the
            // existing items when nothing changed: new instances restart their
            // glass and flash right after a push or pop.
            if let args = call.arguments as? [String: Any],
               (args["actions"] as? NSArray) != configuredActions {
                perActionTintTags.removeAll()
                configureItems(args)
                // Re-apply global tint to items without per-action tint
                if let globalTint = configuredTint {
                    for item in (navigationItem.leftBarButtonItems ?? []) + (navigationItem.rightBarButtonItems ?? []) {
                        if !perActionTintTags.contains(item.tag) {
                            item.tintColor = globalTint
                        }
                    }
                }
            }
            configureButtonBackgrounds()
            result(nil)
        case "setButtonBackground":
            if let args = call.arguments as? [String: Any] {
                let hidden = args["hidden"] as? Bool ?? false
                let changed = hidden != hidesButtonBackground
                hidesButtonBackground = hidden
                // Recreate only the leading item, and only when this policy
                // changes. A new instance on every resync restarts the item's
                // glass, which shows as a flash right after a push.
                if changed, leadingText == "" {
                    var items = navigationItem.leftBarButtonItems ?? []
                    items.removeAll { $0.accessibilityLabel == "Back" }
                    if hidesButtonBackground {
                        let back = UIBarButtonItem(image: UIImage(systemName: "chevron.backward"), style: .plain, target: self, action: #selector(leadingTapped))
                        back.accessibilityLabel = "Back"
                        back.tintColor = configuredTint
                        if #available(iOS 26.0, *), verticalNavigation { back.identifier = Self.leadingIdentifier }
                        items.insert(back, at: 0)
                    }
                    navigationItem.leftBarButtonItems = items
                }
                configureButtonBackgrounds()
                publish()
            }
            result(nil)
        case "setNavigationBarColor":
            if let args = call.arguments as? [String: Any] {
                configureNavigationAppearance(args)
                publish()
            }
            result(nil)
        case "setStyle":
            if let args = call.arguments as? [String: Any] {
                if let tintValue = args["tint"] {
                    if let n = tintValue as? NSNumber {
                        let color = Self.colorFromARGB(n.intValue)
                        containerView.tintColor = color
                        configuredTint = color
                        for item in (navigationItem.leftBarButtonItems ?? []) + (navigationItem.rightBarButtonItems ?? []) {
                            if !perActionTintTags.contains(item.tag) {
                                item.tintColor = color
                            }
                        }
                    } else if tintValue is NSNull {
                        containerView.tintColor = .label
                        configuredTint = nil
                        for item in (navigationItem.leftBarButtonItems ?? []) + (navigationItem.rightBarButtonItems ?? []) {
                            if !perActionTintTags.contains(item.tag) {
                                item.tintColor = nil
                            }
                        }
                    }
                }
            }
            configureButtonBackgrounds()
            publish()
            result(nil)
        default:
            result(FlutterMethodNotImplemented)
        }
    }

    /// Marks the leading control UIKit morphs between pages on Duo.
    static let leadingIdentifier = "flutter_native_widgets.leading"

    private static func colorFromARGB(_ argb: Int) -> UIColor {
        let a = CGFloat((argb >> 24) & 0xFF) / 255.0
        let r = CGFloat((argb >> 16) & 0xFF) / 255.0
        let g = CGFloat((argb >> 8) & 0xFF) / 255.0
        let b = CGFloat(argb & 0xFF) / 255.0
        return UIColor(red: r, green: g, blue: b, alpha: a)
    }
}

/// The bar's title shown as a title view so it can carry a spoken label.
final class SpokenTitleLabel: UILabel {
    /// Said in place of the drawn text. A stored label is not enough: the
    /// bar reads the text of its title view unless the getter answers.
    var spokenTitle: String?

    override var accessibilityLabel: String? {
        get { spokenTitle ?? super.accessibilityLabel }
        set { super.accessibilityLabel = newValue }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        isAccessibilityElement = true
        accessibilityTraits = .header
        adjustsFontForContentSizeCategory = false
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}
