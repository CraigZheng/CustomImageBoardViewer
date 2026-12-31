//
//  CIVDesignSystem.swift
//  CustomImageBoardViewer
//
//  Warm paper + signal orange design tokens and shared native components for the
//  4.45 UI uplift. Colors are dynamic so light and dark appearances share the
//  same semantic layer.
//

import UIKit

private extension UIColor {
    convenience init(civHex hex: UInt32, alpha: CGFloat = 1) {
        self.init(
            red: CGFloat((hex & 0xFF0000) >> 16) / 255.0,
            green: CGFloat((hex & 0x00FF00) >> 8) / 255.0,
            blue: CGFloat(hex & 0x0000FF) / 255.0,
            alpha: alpha
        )
    }
}

@objcMembers
final class CIVPalette: NSObject {
    private static func dynamic(light: UInt32, dark: UInt32) -> UIColor {
        UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(civHex: dark)
                : UIColor(civHex: light)
        }
    }

    @objc static func canvas() -> UIColor { dynamic(light: 0xF4F2EE, dark: 0x0F1012) }
    @objc static func surface() -> UIColor { dynamic(light: 0xFFFFFF, dark: 0x191A1D) }
    @objc static func surface2() -> UIColor { dynamic(light: 0xFAF8F5, dark: 0x202226) }
    @objc static func ink() -> UIColor { dynamic(light: 0x17181A, dark: 0xF3F2EF) }
    @objc static func secondaryInk() -> UIColor { dynamic(light: 0x5E636A, dark: 0xA8ADB5) }
    @objc static func tertiaryInk() -> UIColor { dynamic(light: 0x666B73, dark: 0x8F949C) }
    @objc static func line() -> UIColor { dynamic(light: 0xE4E0D8, dark: 0x2B2D32) }
    @objc static func lineStrong() -> UIColor { dynamic(light: 0xD5D0C7, dark: 0x383B42) }
    @objc static func chip() -> UIColor { dynamic(light: 0xEDEAE4, dark: 0x24262B) }
    @objc static func accent() -> UIColor { dynamic(light: 0xC93D18, dark: 0xFF6B44) }
    @objc static func accentSoft() -> UIColor { dynamic(light: 0xFCE8E1, dark: 0x3A211A) }
    @objc static func accentInk() -> UIColor { dynamic(light: 0xB23717, dark: 0xFF9B7E) }
    @objc static func accentOn() -> UIColor { dynamic(light: 0xFFFFFF, dark: 0x17181A) }
    @objc static func success() -> UIColor { dynamic(light: 0x187A4C, dark: 0x58C993) }
    @objc static func successSoft() -> UIColor { dynamic(light: 0xE6F2EB, dark: 0x162C22) }
    @objc static func danger() -> UIColor { dynamic(light: 0xB93024, dark: 0xFF7468) }
    @objc static func dangerSoft() -> UIColor { dynamic(light: 0xFBE9E6, dark: 0x3B1D1A) }
    @objc static func amber() -> UIColor { dynamic(light: 0x875A12, dark: 0xE7B865) }
    @objc static func amberSoft() -> UIColor { dynamic(light: 0xFBF0DA, dark: 0x332913) }
    @objc static func navBackground() -> UIColor { dynamic(light: 0xFFFFFF, dark: 0x111215) }
    @objc static func barBackground() -> UIColor { dynamic(light: 0xFFFFFF, dark: 0x111215) }
    @objc static func overlay() -> UIColor {
        UIColor { traits in
            UIColor.black.withAlphaComponent(traits.userInterfaceStyle == .dark ? 0.58 : 0.42)
        }
    }
    @objc static func shadow() -> UIColor {
        UIColor { traits in
            UIColor.black.withAlphaComponent(traits.userInterfaceStyle == .dark ? 0.45 : 0.14)
        }
    }
}

@objcMembers
final class CIVTypography: NSObject {
    private static func scaled(baseSize: CGFloat, weight: UIFont.Weight, textStyle: UIFont.TextStyle) -> UIFont {
        let base = UIFont.systemFont(ofSize: baseSize, weight: weight)
        return UIFontMetrics(forTextStyle: textStyle).scaledFont(for: base)
    }

    @objc(scaledFontWithBaseSize:weight:textStyle:)
    static func scaledFont(baseSize: CGFloat, weight: UIFont.Weight, textStyle: UIFont.TextStyle) -> UIFont {
        scaled(baseSize: baseSize, weight: weight, textStyle: textStyle)
    }

    @objc static func largeTitle() -> UIFont {
        scaled(baseSize: 30, weight: .bold, textStyle: .largeTitle)
    }

    @objc static func navTitle() -> UIFont {
        scaled(baseSize: 17, weight: .semibold, textStyle: .headline)
    }

    @objc static func sheetTitle() -> UIFont {
        scaled(baseSize: 19, weight: .bold, textStyle: .title3)
    }

    @objc static func sectionTitle() -> UIFont {
        scaled(baseSize: 17, weight: .semibold, textStyle: .headline)
    }

    @objc static func body() -> UIFont {
        scaled(baseSize: 16, weight: .regular, textStyle: .body)
    }

    @objc static func bodyEmphasis() -> UIFont {
        scaled(baseSize: 16, weight: .semibold, textStyle: .body)
    }

    @objc static func secondary() -> UIFont {
        scaled(baseSize: 14, weight: .regular, textStyle: .subheadline)
    }

    @objc static func secondaryEmphasis() -> UIFont {
        scaled(baseSize: 14, weight: .semibold, textStyle: .subheadline)
    }

    @objc static func meta() -> UIFont {
        scaled(baseSize: 13, weight: .medium, textStyle: .footnote)
    }

    @objc static func caption() -> UIFont {
        scaled(baseSize: 12, weight: .medium, textStyle: .caption1)
    }

    @objc static func badge() -> UIFont {
        scaled(baseSize: 11, weight: .semibold, textStyle: .caption2)
    }

    @objc static func button() -> UIFont {
        scaled(baseSize: 16, weight: .semibold, textStyle: .callout)
    }

    @objc static func smallButton() -> UIFont {
        scaled(baseSize: 13, weight: .semibold, textStyle: .footnote)
    }

    /// Segmented controls lay out fixed-width segments, so cap their Dynamic Type
    /// growth to keep labels readable without clipping inside compact widths.
    @objc static func segmentedControlFont() -> UIFont {
        let base = UIFont.systemFont(ofSize: 13, weight: .semibold)
        return UIFontMetrics(forTextStyle: .footnote).scaledFont(for: base, maximumPointSize: 20)
    }

    @objc static func mono() -> UIFont {
        scaledMono(baseSize: 13)
    }

    @objc static func monoSmall() -> UIFont {
        scaledMono(baseSize: 12)
    }

    private static func scaledMono(baseSize: CGFloat) -> UIFont {
        let base = UIFont.monospacedSystemFont(ofSize: baseSize, weight: .regular)
        return UIFontMetrics(forTextStyle: .footnote).scaledFont(for: base)
    }

    @objc(contentFontWithScale:)
    static func contentFont(scale: CGFloat) -> UIFont {
        scaled(baseSize: max(12, 16 * scale), weight: .regular, textStyle: .body)
    }

    @objc static func applyDynamicType(to label: UILabel) {
        label.adjustsFontForContentSizeCategory = true
        label.numberOfLines = label.numberOfLines == 1 ? 0 : label.numberOfLines
    }
}

@objcMembers
final class CIVIcon: NSObject {
    @objc(imageWithSystemName:)
    static func image(systemName: String) -> UIImage? {
        image(systemName: systemName, pointSize: 17, weight: .regular)
    }

    @objc(imageWithSystemName:pointSize:weight:)
    static func image(systemName: String, pointSize: CGFloat, weight: UIImage.SymbolWeight) -> UIImage? {
        let configuration = UIImage.SymbolConfiguration(pointSize: pointSize, weight: weight)
        return UIImage(systemName: systemName, withConfiguration: configuration)
    }

    @objc(imageWithSystemName:fallbackAsset:)
    static func image(systemName: String, fallbackAsset: String?) -> UIImage? {
        image(systemName: systemName) ?? fallbackAsset.flatMap { UIImage(named: $0) }
    }
}

/// Draws the X岛 mark in the current tint colour.
@objcMembers
final class CIVBrandMarkView: UIView {
    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isOpaque = false
        contentMode = .redraw
        isAccessibilityElement = false
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        backgroundColor = .clear
        isOpaque = false
        contentMode = .redraw
        isAccessibilityElement = false
    }

    override func tintColorDidChange() {
        super.tintColorDidChange()
        setNeedsDisplay()
    }

    override func draw(_ rect: CGRect) {
        guard let context = UIGraphicsGetCurrentContext() else { return }
        let width = rect.width
        let height = rect.height
        guard width > 0, height > 0 else { return }
        context.saveGState()
        context.setStrokeColor(tintColor.cgColor)
        context.setLineCap(.round)
        context.setLineJoin(.round)
        context.setLineWidth(max(2, width * 0.11))

        let first = UIBezierPath()
        first.move(to: CGPoint(x: width * 0.23, y: height * 0.18))
        first.addCurve(
            to: CGPoint(x: width * 0.80, y: height * 0.84),
            controlPoint1: CGPoint(x: width * 0.40, y: height * 0.40),
            controlPoint2: CGPoint(x: width * 0.62, y: height * 0.72)
        )
        first.stroke()

        let second = UIBezierPath()
        second.move(to: CGPoint(x: width * 0.80, y: height * 0.18))
        second.addCurve(
            to: CGPoint(x: width * 0.23, y: height * 0.84),
            controlPoint1: CGPoint(x: width * 0.63, y: height * 0.38),
            controlPoint2: CGPoint(x: width * 0.41, y: height * 0.70)
        )
        second.stroke()

        context.restoreGState()
    }
}

@objcMembers
final class CIVBadgeLabel: UILabel {
    private var insets = UIEdgeInsets(top: 3, left: 8, bottom: 3, right: 8)

    @objc(accentBadgeWithText:)
    class func accent(_ text: String) -> CIVBadgeLabel {
        CIVBadgeLabel(text: text, styleRaw: 0)
    }

    @objc(softBadgeWithText:)
    class func soft(_ text: String) -> CIVBadgeLabel {
        CIVBadgeLabel(text: text, styleRaw: 1)
    }

    @objc(successBadgeWithText:)
    class func success(_ text: String) -> CIVBadgeLabel {
        CIVBadgeLabel(text: text, styleRaw: 2)
    }

    @objc(dangerBadgeWithText:)
    class func danger(_ text: String) -> CIVBadgeLabel {
        CIVBadgeLabel(text: text, styleRaw: 3)
    }

    @objc(amberBadgeWithText:)
    class func amber(_ text: String) -> CIVBadgeLabel {
        CIVBadgeLabel(text: text, styleRaw: 4)
    }

    @objc(neutralBadgeWithText:)
    class func neutral(_ text: String) -> CIVBadgeLabel {
        CIVBadgeLabel(text: text, styleRaw: 5)
    }

    @objc init(text: String, styleRaw: Int) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        clipsToBounds = true
        layer.cornerCurve = .continuous
        font = CIVTypography.badge()
        adjustsFontForContentSizeCategory = true
        textAlignment = .center
        numberOfLines = 1
        isAccessibilityElement = true
        accessibilityTraits = .staticText
        configure(text: text, styleRaw: styleRaw)
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        clipsToBounds = true
        layer.cornerCurve = .continuous
        font = CIVTypography.badge()
        adjustsFontForContentSizeCategory = true
    }

    @objc func configure(text: String, styleRaw: Int) {
        self.text = text
        accessibilityLabel = text
        switch styleRaw {
        case 0:
            backgroundColor = CIVPalette.accent()
            textColor = CIVPalette.accentOn()
        case 2:
            backgroundColor = CIVPalette.successSoft()
            textColor = CIVPalette.success()
        case 3:
            backgroundColor = CIVPalette.dangerSoft()
            textColor = CIVPalette.danger()
        case 4:
            backgroundColor = CIVPalette.amberSoft()
            textColor = CIVPalette.amber()
        case 5:
            backgroundColor = CIVPalette.chip()
            textColor = CIVPalette.secondaryInk()
        default:
            backgroundColor = CIVPalette.accentSoft()
            textColor = CIVPalette.accentInk()
        }
        invalidateIntrinsicContentSize()
        setNeedsLayout()
    }

    override var intrinsicContentSize: CGSize {
        let size = super.intrinsicContentSize
        return CGSize(width: size.width + insets.left + insets.right,
                      height: max(22, size.height + insets.top + insets.bottom))
    }

    override func drawText(in rect: CGRect) {
        super.drawText(in: rect.inset(by: insets))
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        layer.cornerRadius = min(bounds.height / 2, 11)
    }
}

@objcMembers
final class CIVButton: UIButton {
    private enum Style {
        case primary, secondary, ghost, danger, softAccent
    }

    private var style: Style = .primary
    private var baseTitle: String = ""
    private var baseSymbolName: String?

    @objc(primaryButtonWithTitle:systemImageName:)
    class func primary(title: String, systemImageName: String?) -> CIVButton {
        CIVButton(title: title, systemImageName: systemImageName, style: .primary)
    }

    @objc(secondaryButtonWithTitle:systemImageName:)
    class func secondary(title: String, systemImageName: String?) -> CIVButton {
        CIVButton(title: title, systemImageName: systemImageName, style: .secondary)
    }

    @objc(ghostButtonWithTitle:systemImageName:)
    class func ghost(title: String, systemImageName: String?) -> CIVButton {
        CIVButton(title: title, systemImageName: systemImageName, style: .ghost)
    }

    @objc(dangerButtonWithTitle:systemImageName:)
    class func danger(title: String, systemImageName: String?) -> CIVButton {
        CIVButton(title: title, systemImageName: systemImageName, style: .danger)
    }

    private init(title: String, systemImageName: String?, style: Style) {
        self.style = style
        self.baseTitle = title
        self.baseSymbolName = systemImageName
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        layer.cornerCurve = .continuous
        layer.cornerRadius = 12
        clipsToBounds = true
        titleLabel?.adjustsFontForContentSizeCategory = true
        titleLabel?.font = CIVTypography.button()
        titleLabel?.numberOfLines = 0
        titleLabel?.textAlignment = .center
        heightAnchor.constraint(greaterThanOrEqualToConstant: 46).isActive = true
        setContentHuggingPriority(.required, for: .vertical)
        setContentCompressionResistancePriority(.required, for: .vertical)
        applyStyle()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        layer.cornerCurve = .continuous
        layer.cornerRadius = 12
        applyStyle()
    }

    private func resolvedColors() -> (background: UIColor, foreground: UIColor, border: UIColor?) {
        switch style {
        case .primary:
            return (CIVPalette.accent(), CIVPalette.accentOn(), nil)
        case .secondary:
            return (CIVPalette.surface2(), CIVPalette.ink(), CIVPalette.line())
        case .ghost:
            return (.clear, CIVPalette.accent(), nil)
        case .danger:
            return (.clear, CIVPalette.danger(), nil)
        case .softAccent:
            return (CIVPalette.accentSoft(), CIVPalette.accentInk(), nil)
        }
    }

    private func applyStyle() {
        let colors = resolvedColors()
        backgroundColor = colors.background
        setTitleColor(colors.foreground, for: .normal)
        setTitleColor(colors.foreground.withAlphaComponent(0.55), for: .disabled)
        tintColor = colors.foreground
        layer.borderWidth = colors.border == nil ? 0 : 0.75
        layer.borderColor = colors.border?.cgColor

        var symbolConfiguration = UIImage.SymbolConfiguration(pointSize: 15, weight: .semibold)
        symbolConfiguration = symbolConfiguration.applying(UIImage.SymbolConfiguration(textStyle: .callout))
        if let symbolName = baseSymbolName, let image = UIImage(systemName: symbolName, withConfiguration: symbolConfiguration) {
            setImage(image.withRenderingMode(.alwaysTemplate), for: .normal)
            imageEdgeInsets = UIEdgeInsets(top: 0, left: 0, bottom: 0, right: 7)
            titleEdgeInsets = UIEdgeInsets(top: 0, left: 7, bottom: 0, right: 0)
        } else {
            setImage(nil, for: .normal)
            imageEdgeInsets = .zero
            titleEdgeInsets = .zero
        }
        contentEdgeInsets = UIEdgeInsets(top: 11, left: 18, bottom: 11, right: 18)
        setTitle(baseTitle, for: .normal)
        accessibilityLabel = baseTitle
        accessibilityTraits = .button
        if !isEnabled {
            alpha = 0.45
        }
    }

    @objc func setTitleText(_ title: String) {
        baseTitle = title
        setTitle(title, for: .normal)
        accessibilityLabel = title
    }

    @objc func setPrimaryAppearance(_ primary: Bool) {
        style = primary ? .primary : .secondary
        applyStyle()
        if !isEnabled {
            alpha = 0.45
        }
    }

    @objc func setSoftAccentAppearance(_ selected: Bool) {
        style = selected ? .softAccent : .secondary
        applyStyle()
        if !isEnabled {
            alpha = 0.45
        }
    }

    @objc func setSymbolName(_ systemImageName: String?) {
        baseSymbolName = systemImageName
        applyStyle()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if #available(iOS 13.0, *), previousTraitCollection?.hasDifferentColorAppearance(comparedTo: traitCollection) == true {
            applyStyle()
        }
    }

    override var isEnabled: Bool {
        didSet {
            alpha = isEnabled ? 1 : 0.45
        }
    }
}

/// Compact icon-over-label button used in bottom toolbars and input accessories.
@objcMembers
final class CIVToolbarButton: UIButton {
    private var showsBackground = false
    private var iconOnly = false

    @objc(initWithTitle:systemImageName:target:action:)
    init(title: String, systemImageName: String?, target: Any?, action: Selector?) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        setTitle(title, for: .normal)
        setTitleColor(CIVPalette.secondaryInk(), for: .normal)
        setTitleColor(CIVPalette.tertiaryInk(), for: .disabled)
        titleLabel?.font = CIVTypography.caption()
        titleLabel?.adjustsFontForContentSizeCategory = true
        titleLabel?.textAlignment = .center
        titleLabel?.numberOfLines = 1
        tintColor = CIVPalette.secondaryInk()
        if let systemImageName {
            let configuration = UIImage.SymbolConfiguration(pointSize: 18, weight: .medium)
            setImage(UIImage(systemName: systemImageName, withConfiguration: configuration)?.withRenderingMode(.alwaysTemplate), for: .normal)
        }
        if let target, let action {
            addTarget(target, action: action, for: .touchUpInside)
        }
        accessibilityLabel = title
        accessibilityTraits = .button
        heightAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
        widthAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
    }

    @objc func setTitleText(_ title: String) {
        setTitle(title, for: .normal)
        accessibilityLabel = title
        invalidateIntrinsicContentSize()
        setNeedsLayout()
    }

    @objc func setIcon(_ image: UIImage?) {
        setImage(image?.withRenderingMode(.alwaysTemplate), for: .normal)
        setNeedsLayout()
    }

    @objc func setAccentStyle(_ accent: Bool) {
        if accent {
            backgroundColor = CIVPalette.accent()
            layer.cornerRadius = 22
            layer.cornerCurve = .continuous
            tintColor = CIVPalette.accentOn()
            setTitleColor(CIVPalette.accentOn(), for: .normal)
            titleLabel?.font = CIVTypography.smallButton()
        } else {
            backgroundColor = .clear
            layer.cornerRadius = 0
            tintColor = CIVPalette.secondaryInk()
            setTitleColor(CIVPalette.secondaryInk(), for: .normal)
            titleLabel?.font = CIVTypography.caption()
        }
        setNeedsLayout()
    }

    /// Compact toolbars (very narrow widths) keep every action reachable as a
    /// 44pt icon-only control instead of clipping or wrapping the action away.
    @objc func setCompactIconOnly(_ compact: Bool) {
        guard compact != iconOnly else { return }
        iconOnly = compact
        titleLabel?.isHidden = compact
        invalidateIntrinsicContentSize()
        setNeedsLayout()
    }

    override var isHighlighted: Bool {
        didSet {
            alpha = isHighlighted ? 0.65 : (isEnabled ? 1 : 0.4)
        }
    }

    override var isEnabled: Bool {
        didSet {
            alpha = isEnabled ? 1 : 0.4
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard let imageView, let titleLabel else { return }
        let bounds = self.bounds
        if imageView.image == nil {
            titleLabel.frame = bounds
            return
        }
        if iconOnly || titleLabel.isHidden || (titleLabel.text?.isEmpty ?? true) {
            let iconSize = CGSize(width: 22, height: 22)
            imageView.frame = CGRect(x: (bounds.width - iconSize.width) / 2,
                                     y: (bounds.height - iconSize.height) / 2,
                                     width: iconSize.width,
                                     height: iconSize.height)
            titleLabel.frame = .zero
            return
        }
        let iconSize = CGSize(width: 22, height: 22)
        let titleSize = titleLabel.sizeThatFits(CGSize(width: max(1, bounds.width), height: CGFloat.greatestFiniteMagnitude))
        let spacing: CGFloat = 2
        let totalHeight = min(bounds.height, iconSize.height + spacing + titleSize.height)
        let top = max(0, (bounds.height - totalHeight) / 2)
        imageView.frame = CGRect(x: (bounds.width - iconSize.width) / 2, y: top, width: iconSize.width, height: iconSize.height)
        titleLabel.frame = CGRect(x: 0, y: top + iconSize.height + spacing, width: bounds.width, height: min(titleSize.height, max(0, bounds.height - top - iconSize.height - spacing)))
    }

    override func sizeThatFits(_ size: CGSize) -> CGSize {
        if iconOnly {
            return CGSize(width: 44, height: max(44, size.height))
        }
        let titleSize = titleLabel?.sizeThatFits(CGSize(width: size.width, height: size.height)) ?? .zero
        let width = imageView?.image == nil ? max(44, titleSize.width + 12) : max(44, titleSize.width + 12)
        return CGSize(width: width, height: max(44, size.height))
    }

    override var intrinsicContentSize: CGSize {
        if iconOnly {
            return CGSize(width: 44, height: 44)
        }
        return super.intrinsicContentSize
    }
}

@objcMembers
final class CIVPageButton: UIButton {
    private var widthConstraint: NSLayoutConstraint?
    private var fullTitle: String = "1"
    private var showsChevron: Bool = true
    private var compactLayout: Bool = false

    @objc(initWithTitle:)
    init(title: String) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        var config = UIButton.Configuration.filled()
        config.baseBackgroundColor = CIVPalette.accentSoft()
        config.baseForegroundColor = CIVPalette.accentInk()
        config.cornerStyle = .capsule
        config.titleLineBreakMode = .byClipping
        config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
            var outgoing = incoming
            outgoing.font = CIVTypography.smallButton()
            return outgoing
        }
        configuration = config
        titleLabel?.numberOfLines = 1
        titleLabel?.lineBreakMode = .byClipping
        titleLabel?.adjustsFontForContentSizeCategory = true
        tintColor = CIVPalette.accentInk()
        heightAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
        fullTitle = title
        accessibilityLabel = title
        accessibilityTraits = .button
        // Toolbar items compress configuration buttons to the minimum width, so
        // pin an explicit pill width based on the current title.
        applyConfiguration()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
    }

    @objc func setTitleText(_ title: String) {
        fullTitle = title
        applyConfiguration()
        accessibilityLabel = title
    }

    /// A page counter that only reports the current page stays visually calm:
    /// no chevron and a static-text accessibility trait.
    @objc func setShowsChevron(_ showsChevron: Bool) {
        self.showsChevron = showsChevron
        accessibilityTraits = showsChevron ? .button : .staticText
        applyConfiguration()
    }

    @objc func setCompactLayout(_ compact: Bool) {
        guard compactLayout != compact else { return }
        compactLayout = compact
        applyConfiguration()
    }

    /// Width the pill needs in the normal (non-compact) toolbar, regardless of
    /// which layout is currently active. Used to decide whether compaction is needed.
    @objc func normalLayoutWidth() -> CGFloat {
        let titleWidth = (fullTitle as NSString).size(withAttributes: [.font: CIVTypography.smallButton()]).width
        let imageWidth: CGFloat = showsChevron ? 15 : 0
        return max(64, ceil(titleWidth + imageWidth + 24 + 8))
    }

    private func displayedTitle() -> String {
        guard compactLayout else { return fullTitle }
        let trimmed = fullTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        let head = trimmed.components(separatedBy: " / ").first ?? trimmed
        if let digits = head.range(of: "\\d+", options: .regularExpression) {
            return String(head[digits])
        }
        return head.components(separatedBy: " ").first ?? head
    }

    private func applyConfiguration() {
        var updated = configuration ?? UIButton.Configuration.filled()
        let title = displayedTitle()
        let imageShown = showsChevron && !compactLayout
        updated.title = title
        updated.image = imageShown
            ? CIVIcon.image(systemName: "chevron.down", pointSize: 11, weight: .semibold)
            : nil
        updated.imagePlacement = .trailing
        updated.imagePadding = imageShown ? 4 : 0
        updated.contentInsets = compactLayout
            ? NSDirectionalEdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8)
            : NSDirectionalEdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12)
        configuration = updated
        updateWidthConstraint(for: title, imageShown: imageShown)
        invalidateIntrinsicContentSize()
    }

    private func updateWidthConstraint(for title: String, imageShown: Bool) {
        let titleWidth = (title as NSString).size(withAttributes: [.font: CIVTypography.smallButton()]).width
        let imageWidth: CGFloat = imageShown ? 15 : 0
        let width: CGFloat
        if compactLayout {
            width = max(44, ceil(titleWidth + imageWidth + 16 + 4))
        } else {
            width = max(64, ceil(titleWidth + imageWidth + 24 + 8))
        }
        if let widthConstraint {
            widthConstraint.constant = width
        } else {
            let constraint = widthAnchor.constraint(equalToConstant: width)
            constraint.isActive = true
            widthConstraint = constraint
        }
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if previousTraitCollection?.preferredContentSizeCategory != traitCollection.preferredContentSizeCategory {
            refreshForContentSizeCategory()
        }
    }

    private func refreshForContentSizeCategory() {
        applyConfiguration()
    }

    @objc func setPage(current: Int, total: Int) {
        let title = total > 1 ? "\(current) / \(total)" : "\(current)"
        setTitleText(title)
        accessibilityLabel = total > 1 ? "第 \(current) 页，共 \(total) 页" : "第 \(current) 页"
    }
}

@objcMembers
final class CIVCalloutView: UIView {
    private enum Style {
        case info, success, warning, danger
    }

    @objc(infoCalloutWithText:)
    class func info(_ text: String) -> CIVCalloutView {
        CIVCalloutView(text: text, systemImageName: "info.circle.fill", style: .info)
    }

    @objc(successCalloutWithText:)
    class func success(_ text: String) -> CIVCalloutView {
        CIVCalloutView(text: text, systemImageName: "checkmark.circle.fill", style: .success)
    }

    @objc(warningCalloutWithText:)
    class func warning(_ text: String) -> CIVCalloutView {
        CIVCalloutView(text: text, systemImageName: "exclamationmark.triangle.fill", style: .warning)
    }

    @objc(dangerCalloutWithText:)
    class func danger(_ text: String) -> CIVCalloutView {
        CIVCalloutView(text: text, systemImageName: "exclamationmark.triangle.fill", style: .danger)
    }

    private init(text: String, systemImageName: String, style: Style) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        layer.cornerRadius = 12
        layer.cornerCurve = .continuous

        let (background, foreground) = colors(for: style)
        backgroundColor = background

        let iconView = UIImageView(image: CIVIcon.image(systemName: systemImageName, pointSize: 15, weight: .semibold))
        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconView.tintColor = foreground
        iconView.contentMode = .scaleAspectFit
        iconView.setContentHuggingPriority(.required, for: .horizontal)

        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.text = text
        label.font = CIVTypography.secondary()
        label.adjustsFontForContentSizeCategory = true
        label.textColor = foreground
        label.numberOfLines = 0
        label.setContentCompressionResistancePriority(.required, for: .vertical)

        addSubview(iconView)
        addSubview(label)
        NSLayoutConstraint.activate([
            iconView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            iconView.topAnchor.constraint(equalTo: topAnchor, constant: 12),
            iconView.widthAnchor.constraint(equalToConstant: 18),
            iconView.heightAnchor.constraint(equalToConstant: 18),
            label.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 8),
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            label.topAnchor.constraint(equalTo: topAnchor, constant: 10),
            label.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -10),
            label.bottomAnchor.constraint(greaterThanOrEqualTo: iconView.bottomAnchor, constant: 0)
        ])
        isAccessibilityElement = true
        accessibilityLabel = text
        accessibilityTraits = .staticText
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
    }

    private func colors(for style: Style) -> (UIColor, UIColor) {
        switch style {
        case .info:
            return (CIVPalette.surface2(), CIVPalette.secondaryInk())
        case .success:
            return (CIVPalette.successSoft(), CIVPalette.success())
        case .warning:
            return (CIVPalette.amberSoft(), CIVPalette.amber())
        case .danger:
            return (CIVPalette.dangerSoft(), CIVPalette.danger())
        }
    }
}

@objcMembers
final class CIVCardView: UIView {
    @objc init(cornerRadius: CGFloat) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        configure(radius: cornerRadius)
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        configure(radius: 16)
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        configure(radius: 16)
    }

    private func configure(radius: CGFloat) {
        backgroundColor = CIVPalette.surface()
        layer.cornerRadius = radius
        layer.cornerCurve = .continuous
        layer.borderWidth = 0.75
        layer.borderColor = CIVPalette.line().cgColor
        clipsToBounds = true
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if #available(iOS 13.0, *), previousTraitCollection?.hasDifferentColorAppearance(comparedTo: traitCollection) == true {
            layer.borderColor = CIVPalette.line().cgColor
        }
    }
}

@objcMembers
final class CIVEmptyStateView: UIView {
    @objc(emptyStateWithSymbol:title:message:actionTitle:actionSymbol:target:action:)
    class func emptyState(symbol: String,
                          title: String,
                          message: String,
                          actionTitle: String?,
                          actionSymbol: String?,
                          target: Any?,
                          action: Selector?) -> CIVEmptyStateView {
        CIVEmptyStateView(symbol: symbol, title: title, message: message, actionTitle: actionTitle, actionSymbol: actionSymbol, target: target, action: action)
    }

    private init(symbol: String,
                 title: String,
                 message: String,
                 actionTitle: String?,
                 actionSymbol: String?,
                 target: Any?,
                 action: Selector?) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false

        let stack = UIStackView()
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 10
        addSubview(stack)

        let tile = UIView()
        tile.translatesAutoresizingMaskIntoConstraints = false
        tile.backgroundColor = CIVPalette.surface2()
        tile.layer.cornerRadius = 16
        tile.layer.cornerCurve = .continuous
        tile.layer.borderWidth = 0.75
        tile.layer.borderColor = CIVPalette.line().cgColor
        let iconView = UIImageView(image: CIVIcon.image(systemName: symbol, pointSize: 24, weight: .medium))
        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconView.tintColor = CIVPalette.accent()
        iconView.contentMode = .scaleAspectFit
        tile.addSubview(iconView)
        NSLayoutConstraint.activate([
            tile.widthAnchor.constraint(equalToConstant: 56),
            tile.heightAnchor.constraint(equalToConstant: 56),
            iconView.centerXAnchor.constraint(equalTo: tile.centerXAnchor),
            iconView.centerYAnchor.constraint(equalTo: tile.centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 26),
            iconView.heightAnchor.constraint(equalToConstant: 26)
        ])
        stack.addArrangedSubview(tile)

        let titleLabel = UILabel()
        titleLabel.font = CIVTypography.sectionTitle()
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.textColor = CIVPalette.ink()
        titleLabel.textAlignment = .center
        titleLabel.numberOfLines = 0
        titleLabel.text = title
        stack.addArrangedSubview(titleLabel)

        let messageLabel = UILabel()
        messageLabel.font = CIVTypography.secondary()
        messageLabel.adjustsFontForContentSizeCategory = true
        messageLabel.textColor = CIVPalette.secondaryInk()
        messageLabel.textAlignment = .center
        messageLabel.numberOfLines = 0
        messageLabel.text = message
        stack.addArrangedSubview(messageLabel)

        if let actionTitle, !actionTitle.isEmpty {
            let button = CIVButton.primary(title: actionTitle, systemImageName: actionSymbol)
            if let action {
                button.addTarget(target, action: action, for: .touchUpInside)
            }
            stack.setCustomSpacing(18, after: messageLabel)
            stack.addArrangedSubview(button)
            button.widthAnchor.constraint(greaterThanOrEqualToConstant: 220).isActive = true
        }

        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor),
            stack.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -24),
            stack.topAnchor.constraint(greaterThanOrEqualTo: topAnchor, constant: 24),
            stack.bottomAnchor.constraint(lessThanOrEqualTo: bottomAnchor, constant: -24)
        ])
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
    }
}

@objcMembers
final class CIVSheetHeaderView: UIView {
    @objc(initWithTitle:subtitle:target:action:)
    init(title: String, subtitle: String?, target: Any?, action: Selector?) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false

        let textStack = UIStackView()
        textStack.translatesAutoresizingMaskIntoConstraints = false
        textStack.axis = .vertical
        textStack.spacing = 2

        let titleLabel = UILabel()
        titleLabel.font = CIVTypography.sheetTitle()
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.textColor = CIVPalette.ink()
        titleLabel.numberOfLines = 0
        titleLabel.text = title
        textStack.addArrangedSubview(titleLabel)

        if let subtitle, !subtitle.isEmpty {
            let subtitleLabel = UILabel()
            subtitleLabel.font = CIVTypography.secondary()
            subtitleLabel.adjustsFontForContentSizeCategory = true
            subtitleLabel.textColor = CIVPalette.secondaryInk()
            subtitleLabel.numberOfLines = 0
            subtitleLabel.text = subtitle
            textStack.addArrangedSubview(subtitleLabel)
        }

        let closeButton = UIButton(type: .system)
        closeButton.translatesAutoresizingMaskIntoConstraints = false
        closeButton.setImage(CIVIcon.image(systemName: "xmark", pointSize: 15, weight: .semibold), for: .normal)
        closeButton.tintColor = CIVPalette.secondaryInk()
        closeButton.backgroundColor = CIVPalette.chip()
        closeButton.layer.cornerRadius = 22
        closeButton.layer.cornerCurve = .continuous
        closeButton.accessibilityLabel = "关闭"
        closeButton.accessibilityTraits = .button
        if let target, let action {
            closeButton.addTarget(target, action: action, for: .touchUpInside)
        }

        addSubview(textStack)
        addSubview(closeButton)
        NSLayoutConstraint.activate([
            textStack.leadingAnchor.constraint(equalTo: leadingAnchor),
            textStack.topAnchor.constraint(equalTo: topAnchor, constant: 4),
            textStack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -4),
            textStack.trailingAnchor.constraint(lessThanOrEqualTo: closeButton.leadingAnchor, constant: -12),
            closeButton.trailingAnchor.constraint(equalTo: trailingAnchor),
            closeButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            closeButton.widthAnchor.constraint(equalToConstant: 44),
            closeButton.heightAnchor.constraint(equalToConstant: 44),
            heightAnchor.constraint(greaterThanOrEqualToConstant: 52)
        ])
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
    }
}

@objcMembers
final class CIVTextField: UITextField {
    // UIKit already returns a vertically tight text rect on recent iOS
    // releases; only add horizontal breathing room around the icon/clear button.
    private let textInsets = UIEdgeInsets(top: 0, left: 12, bottom: 0, right: 12)

    @objc(initWithPlaceholder:systemImageName:)
    init(placeholder: String, systemImageName: String?) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        font = CIVTypography.body()
        adjustsFontForContentSizeCategory = true
        textColor = CIVPalette.ink()
        tintColor = CIVPalette.accent()
        backgroundColor = CIVPalette.surface2()
        layer.cornerRadius = 8
        layer.cornerCurve = .continuous
        layer.borderWidth = 0.75
        layer.borderColor = CIVPalette.line().cgColor
        clearButtonMode = .whileEditing
        attributedPlaceholder = NSAttributedString(
            string: placeholder,
            attributes: [
                .foregroundColor: CIVPalette.tertiaryInk(),
                .font: CIVTypography.body()
            ]
        )
        if let systemImageName {
            let container = UIView(frame: CGRect(x: 0, y: 0, width: 36, height: 24))
            let imageView = UIImageView(image: CIVIcon.image(systemName: systemImageName, pointSize: 15, weight: .medium))
            imageView.frame = CGRect(x: 10, y: 3, width: 18, height: 18)
            imageView.tintColor = CIVPalette.tertiaryInk()
            imageView.contentMode = .scaleAspectFit
            container.addSubview(imageView)
            leftView = container
            leftViewMode = .always
        }
        heightAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
    }

    override func textRect(forBounds bounds: CGRect) -> CGRect {
        super.textRect(forBounds: bounds).inset(by: textInsets)
    }

    override func editingRect(forBounds bounds: CGRect) -> CGRect {
        super.editingRect(forBounds: bounds).inset(by: textInsets)
    }

    override func placeholderRect(forBounds bounds: CGRect) -> CGRect {
        super.placeholderRect(forBounds: bounds).inset(by: textInsets)
    }

    override func becomeFirstResponder() -> Bool {
        let became = super.becomeFirstResponder()
        if became {
            layer.borderColor = CIVPalette.accent().cgColor
            layer.borderWidth = 1.25
        }
        return became
    }

    override func resignFirstResponder() -> Bool {
        let resigned = super.resignFirstResponder()
        if resigned {
            layer.borderColor = CIVPalette.line().cgColor
            layer.borderWidth = 0.75
        }
        return resigned
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if #available(iOS 13.0, *), previousTraitCollection?.hasDifferentColorAppearance(comparedTo: traitCollection) == true {
            let focused = isFirstResponder
            layer.borderColor = (focused ? CIVPalette.accent() : CIVPalette.line()).cgColor
            layer.borderWidth = focused ? 1.25 : 0.75
        }
    }
}

@objcMembers
final class CIVSheet: NSObject {
    @objc static func configure(_ viewController: UIViewController) {
        viewController.modalPresentationStyle = .pageSheet
        guard let sheet = viewController.sheetPresentationController else { return }
        sheet.detents = [.medium(), .large()]
        sheet.selectedDetentIdentifier = .medium
        sheet.prefersGrabberVisible = true
        sheet.preferredCornerRadius = 24
        sheet.prefersScrollingExpandsWhenScrolledToEdge = false
        sheet.prefersEdgeAttachedInCompactHeight = true
    }

    @objc static func configureLarge(_ viewController: UIViewController) {
        viewController.modalPresentationStyle = .pageSheet
        guard let sheet = viewController.sheetPresentationController else { return }
        sheet.detents = [.large()]
        sheet.prefersGrabberVisible = true
        sheet.preferredCornerRadius = 24
    }
}

@objcMembers
@objc(CIVStyle)
final class CIVStyle: NSObject {
    @objc static func configure(largeTitleNavigationController nav: UINavigationController) {
        let appearance = UINavigationBarAppearance()
        appearance.configureWithOpaqueBackground()
        appearance.backgroundColor = CIVPalette.navBackground()
        appearance.shadowColor = CIVPalette.line()
        appearance.titleTextAttributes = [
            .foregroundColor: CIVPalette.ink(),
            .font: CIVTypography.navTitle()
        ]
        appearance.largeTitleTextAttributes = [
            .foregroundColor: CIVPalette.ink(),
            .font: CIVTypography.largeTitle()
        ]
        nav.navigationBar.standardAppearance = appearance
        nav.navigationBar.scrollEdgeAppearance = appearance
        nav.navigationBar.compactAppearance = appearance
        if #available(iOS 15.0, *) {
            nav.navigationBar.compactScrollEdgeAppearance = appearance
        }
        // Neutral bar items use ink; primary actions opt into the accent
        // explicitly on their own item/button.
        nav.navigationBar.tintColor = CIVPalette.ink()

        let toolbarAppearance = UIToolbarAppearance()
        toolbarAppearance.configureWithOpaqueBackground()
        toolbarAppearance.backgroundColor = CIVPalette.barBackground()
        toolbarAppearance.shadowColor = CIVPalette.line()
        nav.toolbar.standardAppearance = toolbarAppearance
        nav.toolbar.scrollEdgeAppearance = toolbarAppearance
        nav.toolbar.tintColor = CIVPalette.ink()
    }

    @objc static func styleSegmentedControl(_ control: UISegmentedControl) {
        control.selectedSegmentTintColor = CIVPalette.surface()
        control.backgroundColor = CIVPalette.chip()
        control.setTitleTextAttributes([
            .foregroundColor: CIVPalette.secondaryInk(),
            .font: CIVTypography.segmentedControlFont()
        ], for: .normal)
        control.setTitleTextAttributes([
            .foregroundColor: CIVPalette.ink(),
            .font: CIVTypography.segmentedControlFont()
        ], for: .selected)
    }

    @objc static func applyCardShadow(_ view: UIView) {
        view.layer.shadowColor = CIVPalette.shadow().cgColor
        view.layer.shadowOpacity = 1
        view.layer.shadowRadius = 18
        view.layer.shadowOffset = CGSize(width: 0, height: 8)
        view.layer.shadowPath = UIBezierPath(roundedRect: view.bounds, cornerRadius: view.layer.cornerRadius).cgPath
    }
}
