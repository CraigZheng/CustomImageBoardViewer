//
//  CookieDetailTableViewController.swift
//  CustomImageBoardViewer
//
//  Created by Haozheng Zheng on 3/1/18.
//  Copyright © 2018 Craig. All rights reserved.
//

import UIKit

private final class CIVCookieValueCell: UITableViewCell {
    let titleLabel = UILabel()
    let valueLabel = UILabel()
    let eyeButton = UIButton(type: .system)
    let copyButton = UIButton(type: .system)

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = CIVPalette.surface()
        contentView.backgroundColor = CIVPalette.surface()
        selectionStyle = .none

        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.font = CIVTypography.caption()
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.textColor = CIVPalette.secondaryInk()
        titleLabel.text = "饼干数值"
        contentView.addSubview(titleLabel)

        valueLabel.translatesAutoresizingMaskIntoConstraints = false
        valueLabel.font = CIVTypography.mono()
        valueLabel.adjustsFontForContentSizeCategory = true
        valueLabel.textColor = CIVPalette.ink()
        valueLabel.numberOfLines = 0
        valueLabel.lineBreakMode = .byCharWrapping
        contentView.addSubview(valueLabel)

        copyButton.translatesAutoresizingMaskIntoConstraints = false
        copyButton.setImage(CIVIcon.image(systemName: "doc.on.doc", pointSize: 15, weight: .medium), for: .normal)
        copyButton.tintColor = CIVPalette.secondaryInk()
        copyButton.accessibilityLabel = "复制饼干数值"
        contentView.addSubview(copyButton)

        eyeButton.translatesAutoresizingMaskIntoConstraints = false
        eyeButton.setImage(CIVIcon.image(systemName: "eye", pointSize: 15, weight: .medium), for: .normal)
        eyeButton.tintColor = CIVPalette.secondaryInk()
        eyeButton.accessibilityLabel = "显示或隐藏饼干数值"
        contentView.addSubview(eyeButton)

        NSLayoutConstraint.activate([
            titleLabel.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 10),
            titleLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 14),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: eyeButton.leadingAnchor, constant: -8),
            valueLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 6),
            valueLabel.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),
            valueLabel.trailingAnchor.constraint(equalTo: eyeButton.leadingAnchor, constant: -8),
            valueLabel.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -12),
            eyeButton.trailingAnchor.constraint(equalTo: copyButton.leadingAnchor, constant: -2),
            eyeButton.centerYAnchor.constraint(equalTo: titleLabel.centerYAnchor),
            eyeButton.widthAnchor.constraint(equalToConstant: 44),
            eyeButton.heightAnchor.constraint(equalToConstant: 44),
            copyButton.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -8),
            copyButton.centerYAnchor.constraint(equalTo: titleLabel.centerYAnchor),
            copyButton.widthAnchor.constraint(equalToConstant: 44),
            copyButton.heightAnchor.constraint(equalToConstant: 44)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

private final class CIVCookieHostCell: UITableViewCell {
    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = CIVPalette.surface()
        contentView.backgroundColor = CIVPalette.surface()
        selectionStyle = .none

        let globe = UIImageView(image: CIVIcon.image(systemName: "globe"))
        globe.translatesAutoresizingMaskIntoConstraints = false
        globe.tintColor = CIVPalette.secondaryInk()
        globe.contentMode = .scaleAspectFit
        contentView.addSubview(globe)

        let title = UILabel()
        title.translatesAutoresizingMaskIntoConstraints = false
        title.font = CIVTypography.body()
        title.adjustsFontForContentSizeCategory = true
        title.textColor = CIVPalette.ink()
        title.text = "所属岛屿"
        contentView.addSubview(title)

        let host = UILabel()
        host.translatesAutoresizingMaskIntoConstraints = false
        host.font = CIVTypography.bodyEmphasis()
        host.adjustsFontForContentSizeCategory = true
        host.textColor = CIVPalette.ink()
        host.text = "主岛"
        contentView.addSubview(host)

        let badge = CIVBadgeLabel.soft("仅支持")
        contentView.addSubview(badge)

        NSLayoutConstraint.activate([
            globe.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 14),
            globe.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            globe.widthAnchor.constraint(equalToConstant: 18),
            globe.heightAnchor.constraint(equalToConstant: 18),
            title.leadingAnchor.constraint(equalTo: globe.trailingAnchor, constant: 8),
            title.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 12),
            title.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -12),
            host.leadingAnchor.constraint(equalTo: title.trailingAnchor, constant: 12),
            host.centerYAnchor.constraint(equalTo: title.centerYAnchor),
            badge.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -14),
            badge.centerYAnchor.constraint(equalTo: title.centerYAnchor),
            host.trailingAnchor.constraint(lessThanOrEqualTo: badge.leadingAnchor, constant: -8)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

private final class CIVCookieCalloutCell: UITableViewCell {
    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = CIVPalette.surface()
        contentView.backgroundColor = CIVPalette.surface()
        selectionStyle = .none
        let callout = CIVCalloutView.info("饼干会保存在主岛域名下；不再使用时可在下方删除。")
        contentView.addSubview(callout)
        NSLayoutConstraint.activate([
            callout.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 6),
            callout.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 12),
            callout.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -12),
            callout.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -8)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

private final class CIVCookieActionButtonsCell: UITableViewCell {
    let resetButton = CIVButton.secondary(title: "重置", systemImageName: "arrow.counterclockwise")
    let saveButton = CIVButton.primary(title: "启用并保存", systemImageName: "checkmark")

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = CIVPalette.surface()
        contentView.backgroundColor = CIVPalette.surface()
        selectionStyle = .none

        let stack = UIStackView(arrangedSubviews: [resetButton, saveButton])
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .horizontal
        stack.spacing = 10
        stack.distribution = .fill
        contentView.addSubview(stack)
        resetButton.widthAnchor.constraint(equalTo: saveButton.widthAnchor, multiplier: 0.62).isActive = true
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 8),
            stack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 14),
            stack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -14),
            stack.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -8)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

private final class CIVCookieActionCell: UITableViewCell {
    private let iconTile = UIView()
    private let iconView = UIImageView()
    private let titleLabel = UILabel()
    private let subtitleLabel = UILabel()
    private let chevronView = UIImageView()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = CIVPalette.surface()
        contentView.backgroundColor = CIVPalette.surface()

        iconTile.translatesAutoresizingMaskIntoConstraints = false
        iconTile.backgroundColor = CIVPalette.surface2()
        iconTile.layer.cornerRadius = 9
        iconTile.layer.cornerCurve = .continuous
        contentView.addSubview(iconTile)

        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconView.contentMode = .scaleAspectFit
        iconTile.addSubview(iconView)

        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.font = CIVTypography.body()
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.textColor = CIVPalette.ink()
        contentView.addSubview(titleLabel)

        subtitleLabel.translatesAutoresizingMaskIntoConstraints = false
        subtitleLabel.font = CIVTypography.caption()
        subtitleLabel.adjustsFontForContentSizeCategory = true
        subtitleLabel.textColor = CIVPalette.secondaryInk()
        subtitleLabel.numberOfLines = 0
        contentView.addSubview(subtitleLabel)

        chevronView.translatesAutoresizingMaskIntoConstraints = false
        chevronView.image = CIVIcon.image(systemName: "chevron.right", pointSize: 12, weight: .semibold)
        chevronView.tintColor = CIVPalette.tertiaryInk()
        contentView.addSubview(chevronView)

        NSLayoutConstraint.activate([
            iconTile.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 12),
            iconTile.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            iconTile.widthAnchor.constraint(equalToConstant: 32),
            iconTile.heightAnchor.constraint(equalToConstant: 32),
            iconView.centerXAnchor.constraint(equalTo: iconTile.centerXAnchor),
            iconView.centerYAnchor.constraint(equalTo: iconTile.centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 16),
            iconView.heightAnchor.constraint(equalToConstant: 16),
            titleLabel.leadingAnchor.constraint(equalTo: iconTile.trailingAnchor, constant: 10),
            titleLabel.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 9),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: chevronView.leadingAnchor, constant: -8),
            subtitleLabel.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),
            subtitleLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 1),
            subtitleLabel.trailingAnchor.constraint(equalTo: titleLabel.trailingAnchor),
            subtitleLabel.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -9),
            chevronView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -12),
            chevronView.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            chevronView.widthAnchor.constraint(equalToConstant: 10),
            chevronView.heightAnchor.constraint(equalToConstant: 16)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(title: String, subtitle: String, symbol: String, danger: Bool) {
        titleLabel.text = title
        subtitleLabel.text = subtitle
        iconView.image = CIVIcon.image(systemName: symbol)
        iconView.tintColor = danger ? CIVPalette.danger() : CIVPalette.secondaryInk()
        titleLabel.textColor = danger ? CIVPalette.danger() : CIVPalette.ink()
        iconTile.backgroundColor = danger ? CIVPalette.dangerSoft() : CIVPalette.surface2()
        chevronView.isHidden = danger
        accessibilityLabel = subtitle.isEmpty ? title : "\(title)，\(subtitle)"
        accessibilityTraits = .button
    }
}

@objcMembers class CookieDetailTableViewController: UITableViewController {
    var originalCookie: HTTPCookie?
    var isOriginalCookieFromArchive = false
    var activeHost = SettingsHost.AC
    var cookieValue: String? {
        didSet {
            if isViewLoaded {
                refreshValueDisplay()
            }
        }
    }
    var isEditable = false

    private var originalCookieValue: String?
    private var originalHost = SettingsHost.AC
    private var isValueRevealed = true
    private var valueCell: CIVCookieValueCell?

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "饼干"
        navigationItem.largeTitleDisplayMode = .never
        view.backgroundColor = CIVPalette.canvas()
        tableView.backgroundColor = CIVPalette.canvas()
        tableView.separatorColor = CIVPalette.line()
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 64
        originalCookieValue = cookieValue
        originalHost = activeHost
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        tableView.reloadData()
    }

    private func refreshValueDisplay() {
        guard let cell = valueCell else { return }
        cell.valueLabel.text = isValueRevealed ? cookieValue : String(repeating: "•", count: min(cookieValue?.count ?? 0, 24))
        cell.eyeButton.setImage(CIVIcon.image(systemName: isValueRevealed ? "eye.slash" : "eye"), for: .normal)
        cell.eyeButton.accessibilityLabel = isValueRevealed ? "隐藏饼干数值" : "显示饼干数值"
    }

    @objc func resetAction(_ sender: Any) {
        cookieValue = originalCookieValue
        activeHost = originalHost
        tableView.reloadData()
    }

    @objc func addAction(_ sender: Any) {
        let settings = czzSettingsCentre.sharedInstance()!
        guard let cookieValue, !cookieValue.isEmpty, let hostURL = URL(string: settings.ac_isle_host) else {
            czzBannerNotificationUtil.displayMessage("请输入有效的饼干数值", position: .top)
            return
        }
        let cookie = czzACTokenUtil.createCookie(withValue: cookieValue, for: hostURL)
        czzCookieManager.sharedInstance().setACCookie(cookie, for: hostURL)
        if !isOriginalCookieFromArchive {
            czzCookieManager.sharedInstance().archiveCookie(cookie)
        }
        DispatchQueue.main.async {
            czzBannerNotificationUtil.displayMessage("饼干已启用", position: .top)
        }
        returnToCookieManager()
    }

    @objc func deleteAction(_ sender: Any) {
        guard let cookie = originalCookie else { return }
        let alert = UIAlertController(title: "删除饼干？", message: "\(cookie.domain): \(maskedValue(cookie.value))", preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "取消", style: .cancel))
        alert.addAction(UIAlertAction(title: "删除", style: .destructive) { [weak self] _ in
            guard let self else { return }
            if self.isOriginalCookieFromArchive {
                czzCookieManager.sharedInstance().deleteArchiveCookie(cookie)
            } else {
                czzCookieManager.sharedInstance().delete(cookie)
            }
            self.returnToCookieManager()
            DispatchQueue.main.async {
                czzBannerNotificationUtil.displayMessage("这个饼干已经被删除了", position: .top)
            }
        })
        present(alert, animated: true)
    }

    private func maskedValue(_ value: String) -> String {
        guard value.count > 8 else { return value }
        return "\(value.prefix(4))…\(value.suffix(4))"
    }

    @objc func shareAction() {
        let share = CookieQRCodeShareViewController()
        if let cookieValue, let cookieJson = czzCookieManager.sharedInstance().cookieJSON(from: cookieValue) {
            share.cookieJson = cookieJson
        }
        navigationController?.pushViewController(share, animated: true)
    }

    @objc func revealAction(_ sender: Any) {
        isValueRevealed.toggle()
        refreshValueDisplay()
    }

    @objc func copyAction(_ sender: Any) {
        UIPasteboard.general.string = cookieValue ?? ""
        czzBannerNotificationUtil.displayMessage("饼干数值已复制", position: .top)
    }

    private func editCookieValue() {
        guard isEditable else { return }
        let alert = UIAlertController(title: "编辑饼干数值", message: nil, preferredStyle: .alert)
        alert.addTextField { [weak self] field in
            field.text = self?.cookieValue
            field.autocapitalizationType = .none
            field.autocorrectionType = .no
            field.font = CIVTypography.mono()
        }
        alert.addAction(UIAlertAction(title: "取消", style: .cancel))
        alert.addAction(UIAlertAction(title: "确定", style: .default) { [weak self, weak alert] _ in
            let text = alert?.textFields?.first?.text?.trimmingCharacters(in: .whitespacesAndNewlines)
            if let text, !text.isEmpty {
                self?.cookieValue = text
            }
        })
        present(alert, animated: true)
    }

    private func returnToCookieManager() {
        guard let navigationController else {
            dismiss(animated: true)
            return
        }
        if let manager = navigationController.viewControllers.last(where: { $0 is czzCookieManagerViewController }) {
            navigationController.popToViewController(manager, animated: true)
        } else {
            navigationController.popViewController(animated: true)
        }
    }

    private func cell<T: UITableViewCell>(_ type: T.Type) -> T {
        let identifier = String(describing: type)
        tableView.register(type, forCellReuseIdentifier: identifier)
        if let cell = tableView.dequeueReusableCell(withIdentifier: identifier) as? T {
            return cell
        }
        return type.init(style: .default, reuseIdentifier: identifier)
    }

    override func numberOfSections(in tableView: UITableView) -> Int {
        return 2
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return section == 0 ? 4 : 2
    }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        return section == 1 ? "分享与安全" : nil
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        if indexPath.section == 0 {
            switch indexPath.row {
            case 0:
                let cell = self.cell(CIVCookieValueCell.self)
                valueCell = cell
                cell.eyeButton.removeTarget(nil, action: nil, for: .allEvents)
                cell.copyButton.removeTarget(nil, action: nil, for: .allEvents)
                cell.eyeButton.addTarget(self, action: #selector(revealAction(_:)), for: .touchUpInside)
                cell.copyButton.addTarget(self, action: #selector(copyAction(_:)), for: .touchUpInside)
                refreshValueDisplay()
                return cell
            case 1:
                return self.cell(CIVCookieHostCell.self)
            case 2:
                return self.cell(CIVCookieCalloutCell.self)
            default:
                let cell = self.cell(CIVCookieActionButtonsCell.self)
                cell.resetButton.removeTarget(nil, action: nil, for: .allEvents)
                cell.saveButton.removeTarget(nil, action: nil, for: .allEvents)
                cell.resetButton.addTarget(self, action: #selector(resetAction(_:)), for: .touchUpInside)
                cell.saveButton.addTarget(self, action: #selector(addAction(_:)), for: .touchUpInside)
                return cell
            }
        }
        let cell = self.cell(CIVCookieActionCell.self)
        if indexPath.row == 0 {
            cell.configure(title: "分享饼干二维码", subtitle: "生成只包含这个饼干的二维码", symbol: "qrcode", danger: false)
        } else {
            cell.configure(title: "删除饼干", subtitle: "删除后需要重新导入", symbol: "trash", danger: true)
        }
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        if indexPath.section == 0 && indexPath.row == 0 {
            editCookieValue()
        } else if indexPath.section == 1 && indexPath.row == 0 {
            shareAction()
        } else if indexPath.section == 1 && indexPath.row == 1 {
            deleteAction(self)
        }
    }
}
