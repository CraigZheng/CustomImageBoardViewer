//
//  ThemeSelectorViewController.swift
//  CustomImageBoardViewer
//
//  Created by Haozheng Zheng on 10/7/22.
//  Copyright © 2022 Craig. All rights reserved.
//

import UIKit

private final class ThemeOptionControl: UIControl {
    private let cardView = UIView()
    private let previewView = UIView()
    private let previewTitle = UIView()
    private let previewBody = UIView()
    private let titleLabel = UILabel()
    private let subtitleLabel = UILabel()
    private let checkView = UIImageView()

    init(title: String, subtitle: String, background: UIColor, surface: UIColor, ink: UIColor) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        isAccessibilityElement = true
        accessibilityLabel = title
        accessibilityValue = subtitle
        accessibilityTraits = .button

        cardView.translatesAutoresizingMaskIntoConstraints = false
        cardView.layer.cornerRadius = 12
        cardView.layer.cornerCurve = .continuous
        cardView.layer.borderWidth = 0.75
        cardView.isUserInteractionEnabled = false
        addSubview(cardView)

        previewView.translatesAutoresizingMaskIntoConstraints = false
        previewView.backgroundColor = background
        previewView.layer.cornerRadius = 9
        previewView.layer.cornerCurve = .continuous
        previewView.layer.borderWidth = 0.75
        previewView.layer.borderColor = CIVPalette.line().cgColor
        previewView.clipsToBounds = true
        cardView.addSubview(previewView)

        previewTitle.translatesAutoresizingMaskIntoConstraints = false
        previewTitle.backgroundColor = ink
        previewTitle.layer.cornerRadius = 2
        previewView.addSubview(previewTitle)

        previewBody.translatesAutoresizingMaskIntoConstraints = false
        previewBody.backgroundColor = surface
        previewBody.layer.cornerRadius = 5
        previewBody.layer.cornerCurve = .continuous
        previewView.addSubview(previewBody)

        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.font = CIVTypography.secondaryEmphasis()
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.textColor = CIVPalette.ink()
        titleLabel.text = title
        cardView.addSubview(titleLabel)

        subtitleLabel.translatesAutoresizingMaskIntoConstraints = false
        subtitleLabel.font = CIVTypography.caption()
        subtitleLabel.adjustsFontForContentSizeCategory = true
        subtitleLabel.textColor = CIVPalette.secondaryInk()
        subtitleLabel.numberOfLines = 0
        subtitleLabel.text = subtitle
        cardView.addSubview(subtitleLabel)

        checkView.translatesAutoresizingMaskIntoConstraints = false
        checkView.image = CIVIcon.image(systemName: "checkmark.circle.fill", pointSize: 18, weight: .semibold)
        checkView.tintColor = CIVPalette.accent()
        checkView.contentMode = .scaleAspectFit
        cardView.addSubview(checkView)

        NSLayoutConstraint.activate([
            cardView.topAnchor.constraint(equalTo: topAnchor, constant: 4),
            cardView.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -4),
            cardView.leadingAnchor.constraint(equalTo: leadingAnchor),
            cardView.trailingAnchor.constraint(equalTo: trailingAnchor),
            cardView.heightAnchor.constraint(greaterThanOrEqualToConstant: 62),

            previewView.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 10),
            previewView.centerYAnchor.constraint(equalTo: cardView.centerYAnchor),
            previewView.widthAnchor.constraint(equalToConstant: 52),
            previewView.heightAnchor.constraint(equalToConstant: 38),

            previewTitle.topAnchor.constraint(equalTo: previewView.topAnchor, constant: 5),
            previewTitle.leadingAnchor.constraint(equalTo: previewView.leadingAnchor, constant: 5),
            previewTitle.widthAnchor.constraint(equalToConstant: 22),
            previewTitle.heightAnchor.constraint(equalToConstant: 4),

            previewBody.topAnchor.constraint(equalTo: previewTitle.bottomAnchor, constant: 3),
            previewBody.leadingAnchor.constraint(equalTo: previewView.leadingAnchor, constant: 5),
            previewBody.trailingAnchor.constraint(equalTo: previewView.trailingAnchor, constant: -5),
            previewBody.bottomAnchor.constraint(equalTo: previewView.bottomAnchor, constant: -5),

            titleLabel.leadingAnchor.constraint(equalTo: previewView.trailingAnchor, constant: 12),
            titleLabel.topAnchor.constraint(equalTo: cardView.topAnchor, constant: 10),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: checkView.leadingAnchor, constant: -8),

            subtitleLabel.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),
            subtitleLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 2),
            subtitleLabel.trailingAnchor.constraint(equalTo: titleLabel.trailingAnchor),
            subtitleLabel.bottomAnchor.constraint(lessThanOrEqualTo: cardView.bottomAnchor, constant: -10),

            checkView.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -12),
            checkView.centerYAnchor.constraint(equalTo: cardView.centerYAnchor),
            checkView.widthAnchor.constraint(equalToConstant: 20),
            checkView.heightAnchor.constraint(equalToConstant: 20)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func setSelectedAppearance(_ selected: Bool) {
        cardView.backgroundColor = selected ? CIVPalette.accentSoft() : CIVPalette.surface2()
        cardView.layer.borderColor = (selected ? CIVPalette.accent() : CIVPalette.line()).cgColor
        titleLabel.textColor = selected ? CIVPalette.accentInk() : CIVPalette.ink()
        checkView.isHidden = !selected
        isSelected = selected
        accessibilityValue = selected ? "\(subtitleLabel.text ?? "")，已选中" : subtitleLabel.text
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if #available(iOS 13.0, *), previousTraitCollection?.hasDifferentColorAppearance(comparedTo: traitCollection) == true {
            previewView.layer.borderColor = CIVPalette.line().cgColor
            setSelectedAppearance(isSelected)
        }
    }
}

final class ThemeSelectorViewController: UIViewController {
    private let options: [(title: String, subtitle: String, bg: UInt32, surface: UInt32, ink: UInt32)] = [
        ("跟随 iOS 系统设置", "随系统自动切换浅色 / 深色", 0xF4F2EE, 0xFFFFFF, 0x17181A),
        ("普通模式", "始终使用浅色界面", 0xFFFFFF, 0xF4F2EE, 0x5E636A),
        ("黑夜模式", "始终使用深色界面", 0x0F1012, 0x202226, 0xF3F2EF)
    ]
    private var optionControls: [ThemeOptionControl] = []
    private var selectedIndex = 0

    override func loadView() {
        let rootView = UIView()
        rootView.backgroundColor = CIVPalette.surface()
        view = rootView

        let scrollView = UIScrollView()
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.alwaysBounceVertical = true
        rootView.addSubview(scrollView)

        let stack = UIStackView()
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .vertical
        stack.spacing = 8
        scrollView.addSubview(stack)

        let header = CIVSheetHeaderView(title: "外观", subtitle: "选择你偏好的界面主题", target: self, action: #selector(cancelAction))
        stack.addArrangedSubview(header)
        stack.setCustomSpacing(14, after: header)

        for (index, option) in options.enumerated() {
            let control = ThemeOptionControl(
                title: option.title,
                subtitle: option.subtitle,
                background: UIColor(hex: option.bg),
                surface: UIColor(hex: option.surface),
                ink: UIColor(hex: option.ink)
            )
            control.tag = index
            control.addTarget(self, action: #selector(optionSelected(_:)), for: .touchUpInside)
            optionControls.append(control)
            stack.addArrangedSubview(control)
        }

        let doneButton = CIVButton.primary(title: "完成", systemImageName: nil)
        doneButton.addTarget(self, action: #selector(doneAction), for: .touchUpInside)
        stack.setCustomSpacing(14, after: optionControls.last!)
        stack.addArrangedSubview(doneButton)

        let safeArea = rootView.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: safeArea.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: rootView.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: rootView.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: rootView.bottomAnchor),
            stack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 12),
            stack.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor, constant: -16),
            stack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -24),
            stack.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor, constant: -32)
        ])
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        let settings = czzSettingsCentre.sharedInstance()!
        if settings.userDefUseSystemNightMode {
            selectedIndex = 0
        } else if settings.userDefNightyMode {
            selectedIndex = 2
        } else {
            selectedIndex = 1
        }
        updateSelection()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        CIVSheet.configure(self)
    }

    private func updateSelection() {
        for control in optionControls {
            control.setSelectedAppearance(control.tag == selectedIndex)
        }
    }

    @objc private func optionSelected(_ sender: UIControl) {
        selectedIndex = sender.tag
        updateSelection()
    }

    @objc private func doneAction() {
        let settings = czzSettingsCentre.sharedInstance()!
        switch selectedIndex {
        case 1:
            settings.userDefUseSystemNightMode = false
            settings.userDefNightyMode = false
        case 2:
            settings.userDefUseSystemNightMode = false
            settings.userDefNightyMode = true
        default:
            settings.userDefUseSystemNightMode = true
        }
        settings.saveSettings()
        dismiss(animated: true)
    }

    @objc private func cancelAction() {
        dismiss(animated: true)
    }
}

private extension UIColor {
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex & 0xFF0000) >> 16) / 255.0,
            green: CGFloat((hex & 0x00FF00) >> 8) / 255.0,
            blue: CGFloat(hex & 0x0000FF) / 255.0,
            alpha: 1
        )
    }
}
