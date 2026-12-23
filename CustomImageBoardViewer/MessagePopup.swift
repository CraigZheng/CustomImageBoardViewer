//
//  MessagePopup.swift
//  CustomImageBoardViewer
//
//  Native banner popup replacing SwiftMessages.
//

import UIKit

@objc enum MessagePopupLayout: Int {
    case MessageView
    case CardView
    case TabView
    case StatusLine
    case MessageViewIOS8
}

@objc enum MessagePopupTheme: Int {
    case info
    case success
    case warning
    case error
}

@objc enum MessagePopupPresentationStyle: Int {
    case top
    case bottom
}

@MainActor
class MessagePopup: NSObject {
    private static var currentBanner: UIView?
    private static var hideWorkItem: DispatchWorkItem?
    private static var currentButtonHandler: ((UIButton) -> Void)?

    @objc class func hide() {
        hideWorkItem?.cancel()
        hideWorkItem = nil
        guard let banner = currentBanner else { return }
        currentBanner = nil
        currentButtonHandler = nil
        guard !UIAccessibility.isReduceMotionEnabled else {
            banner.removeFromSuperview()
            return
        }
        UIView.animate(withDuration: 0.2, animations: {
            banner.alpha = 0
            banner.transform = CGAffineTransform(translationX: 0, y: banner.frame.minY < UIScreen.main.bounds.midY ? -20 : 20)
        }, completion: { _ in
            banner.removeFromSuperview()
        })
    }

    class func showMessage(title: String?, message: String?) {
        showMessagePopup(title: title, message: message, layout: .CardView, theme: .info, position: .top, buttonTitle: nil, buttonActionHandler: nil)
    }

    @objc class func showStatusBarMessage(message: String?) {
        showMessagePopup(title: nil, message: message, layout: .StatusLine, theme: .info, position: .top, buttonTitle: nil, buttonActionHandler: nil)
    }

    @objc class func showMessagePopup(title: String?, message: String?, layout: MessagePopupLayout, theme: MessagePopupTheme, position: MessagePopupPresentationStyle, buttonTitle: String?, buttonActionHandler: ((UIButton) -> Void)?) {
        hide()

        guard let window = keyWindow() else { return }

        let palette = colors(for: theme)
        let isStatusLine = layout == .StatusLine

        let banner = UIView()
        banner.translatesAutoresizingMaskIntoConstraints = false
        banner.backgroundColor = palette.background
        banner.layer.cornerRadius = isStatusLine ? 0 : 14
        banner.layer.cornerCurve = .continuous
        banner.layer.borderWidth = isStatusLine ? 0 : 0.75
        banner.layer.borderColor = CIVPalette.line().cgColor
        banner.clipsToBounds = true

        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 2
        stack.translatesAutoresizingMaskIntoConstraints = false
        banner.addSubview(stack)

        if let title, !title.isEmpty {
            let titleLabel = UILabel()
            titleLabel.text = title
            titleLabel.font = isStatusLine ? CIVTypography.caption() : CIVTypography.bodyEmphasis()
            titleLabel.adjustsFontForContentSizeCategory = true
            titleLabel.textColor = palette.foreground
            titleLabel.numberOfLines = isStatusLine ? 1 : 2
            stack.addArrangedSubview(titleLabel)
        }

        if let message, !message.isEmpty {
            let bodyLabel = UILabel()
            bodyLabel.text = message
            bodyLabel.font = isStatusLine ? CIVTypography.caption() : CIVTypography.secondary()
            bodyLabel.adjustsFontForContentSizeCategory = true
            bodyLabel.textColor = palette.foreground
            bodyLabel.numberOfLines = isStatusLine ? 1 : 0
            stack.addArrangedSubview(bodyLabel)
        }

        var button: UIButton?
        if let buttonTitle, !buttonTitle.isEmpty {
            let actionButton = UIButton(type: .system)
            actionButton.setTitle(buttonTitle, for: .normal)
            actionButton.setTitleColor(palette.foreground, for: .normal)
            actionButton.titleLabel?.font = CIVTypography.smallButton()
            actionButton.titleLabel?.adjustsFontForContentSizeCategory = true
            actionButton.contentHorizontalAlignment = .trailing
            actionButton.accessibilityLabel = buttonTitle
            actionButton.accessibilityTraits = .button
            actionButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
            actionButton.addTarget(self, action: #selector(bannerButtonTapped(_:)), for: .touchUpInside)
            stack.addArrangedSubview(actionButton)
            button = actionButton
            currentButtonHandler = buttonActionHandler
        }

        window.addSubview(banner)
        currentBanner = banner

        let guide = window.safeAreaLayoutGuide
        let horizontalInset: CGFloat = isStatusLine ? 0 : 12
        var constraints: [NSLayoutConstraint] = [
            banner.leadingAnchor.constraint(equalTo: window.leadingAnchor, constant: horizontalInset),
            banner.trailingAnchor.constraint(equalTo: window.trailingAnchor, constant: -horizontalInset),
            stack.leadingAnchor.constraint(equalTo: banner.leadingAnchor, constant: 14),
            stack.trailingAnchor.constraint(equalTo: banner.trailingAnchor, constant: -14),
            stack.topAnchor.constraint(equalTo: banner.topAnchor, constant: isStatusLine ? 4 : 10),
            stack.bottomAnchor.constraint(equalTo: banner.bottomAnchor, constant: isStatusLine ? -4 : -10)
        ]

        if position == .bottom {
            constraints.append(banner.bottomAnchor.constraint(equalTo: guide.bottomAnchor, constant: -12))
        } else {
            constraints.append(banner.topAnchor.constraint(equalTo: guide.topAnchor, constant: isStatusLine ? 0 : 8))
        }
        NSLayoutConstraint.activate(constraints)

        if UIAccessibility.isReduceMotionEnabled {
            banner.alpha = 1
        } else {
            banner.alpha = 0
            banner.transform = CGAffineTransform(translationX: 0, y: position == .top ? -24 : 24)
            UIView.animate(withDuration: 0.25) {
                banner.alpha = 1
                banner.transform = .identity
            }
        }

        let duration: TimeInterval = button == nil ? 10 : 15
        let work = DispatchWorkItem {
            hide()
        }
        hideWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + duration, execute: work)
    }

    @objc private class func bannerButtonTapped(_ sender: UIButton) {
        let handler = currentButtonHandler
        hide()
        handler?(sender)
    }

    private class func keyWindow() -> UIWindow? {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
            .first { $0.isKeyWindow }
    }

    private class func colors(for theme: MessagePopupTheme) -> (background: UIColor, foreground: UIColor) {
        switch theme {
        case .info:
            return (CIVPalette.surface2(), CIVPalette.ink())
        case .success:
            return (CIVPalette.successSoft(), CIVPalette.success())
        case .warning:
            return (CIVPalette.amberSoft(), CIVPalette.amber())
        case .error:
            return (CIVPalette.dangerSoft(), CIVPalette.danger())
        }
    }
}
