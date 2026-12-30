//
//  AddMarkerViewController.swift
//  CustomImageBoardViewer
//
//  Created by Craig on 19/10/16.
//  Copyright © 2016 Craig. All rights reserved.
//

import UIKit

private enum MarkerSection: Int, CaseIterable {
    case pending = 0
    case highlighted
    case blocked

    var title: String {
        switch self {
        case .pending: return "待定"
        case .highlighted: return "已标记"
        case .blocked: return "已屏蔽"
        }
    }
}

private final class MarkerRowCell: UITableViewCell {
    private let tileView = UIView()
    private let iconView = UIImageView()
    private let titleLabel = UILabel()
    private let subtitleLabel = UILabel()
    private let chevronView = UIImageView()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = CIVPalette.surface()
        contentView.backgroundColor = CIVPalette.surface()
        selectionStyle = .default

        tileView.translatesAutoresizingMaskIntoConstraints = false
        tileView.layer.cornerRadius = 10
        tileView.layer.cornerCurve = .continuous
        contentView.addSubview(tileView)

        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconView.contentMode = .scaleAspectFit
        tileView.addSubview(iconView)

        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.font = CIVTypography.bodyEmphasis()
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.textColor = CIVPalette.ink()
        titleLabel.numberOfLines = 1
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
        chevronView.contentMode = .scaleAspectFit
        contentView.addSubview(chevronView)

        NSLayoutConstraint.activate([
            tileView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 12),
            tileView.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            tileView.widthAnchor.constraint(equalToConstant: 32),
            tileView.heightAnchor.constraint(equalToConstant: 32),
            iconView.centerXAnchor.constraint(equalTo: tileView.centerXAnchor),
            iconView.centerYAnchor.constraint(equalTo: tileView.centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 16),
            iconView.heightAnchor.constraint(equalToConstant: 16),
            titleLabel.leadingAnchor.constraint(equalTo: tileView.trailingAnchor, constant: 10),
            titleLabel.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 10),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: chevronView.leadingAnchor, constant: -8),
            subtitleLabel.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),
            subtitleLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 1),
            subtitleLabel.trailingAnchor.constraint(equalTo: titleLabel.trailingAnchor),
            subtitleLabel.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -10),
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

    func configure(uid: String, subtitle: String, color: UIColor?, iconName: String, isBlocked: Bool) {
        titleLabel.text = uid
        subtitleLabel.text = subtitle
        iconView.image = CIVIcon.image(systemName: iconName, pointSize: 15, weight: .medium)
        if isBlocked {
            tileView.backgroundColor = CIVPalette.chip()
            iconView.tintColor = CIVPalette.secondaryInk()
        } else if let color {
            tileView.backgroundColor = color
            iconView.tintColor = .black
        } else {
            tileView.backgroundColor = CIVPalette.accentSoft()
            iconView.tintColor = CIVPalette.accentInk()
        }
        accessibilityLabel = "\(uid)，\(subtitle)"
        accessibilityTraits = .button
    }

    /// Human-readable flag colour name for the marker list subtitle, matching
    /// the mock copy (`橙旗 · 未设置昵称`, `蓝旗 · 昵称：…`).
    static func flagName(for color: UIColor?) -> String {
        guard let color else { return "已标记" }
        var hue: CGFloat = 0
        var saturation: CGFloat = 0
        var brightness: CGFloat = 0
        var alpha: CGFloat = 0
        guard color.getHue(&hue, saturation: &saturation, brightness: &brightness, alpha: &alpha) else {
            return "已标记"
        }
        if brightness < 0.22 { return "黑旗" }
        if saturation < 0.18 { return "灰旗" }
        switch hue {
        case ..<0.025: return "红旗"
        case 0.025..<0.09: return "橙旗"
        case 0.09..<0.20: return "黄旗"
        case 0.20..<0.48: return "绿旗"
        case 0.48..<0.70: return "蓝旗"
        case 0.70..<0.88: return "紫旗"
        default: return "红旗"
        }
    }
}

class AddMarkerViewController: UITableViewController {
    private var headerView: UIView?
    private let emptyView: CIVEmptyStateView = {
        let view = CIVEmptyStateView.emptyState(
            symbol: "flag",
            title: "还没有标记用户",
            message: "在帖子里长按用户 ID，可以标记、设置昵称或屏蔽。",
            actionTitle: nil,
            actionSymbol: nil,
            target: nil,
            action: nil
        )
        view.translatesAutoresizingMaskIntoConstraints = true
        return view
    }()

    override init(style: UITableView.Style) {
        super.init(style: .insetGrouped)
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "标记管理"
        navigationItem.largeTitleDisplayMode = .never

        let close = UIBarButtonItem(
            image: CIVIcon.image(systemName: "xmark"),
            style: .plain,
            target: self,
            action: #selector(cancelButtonAction)
        )
        close.accessibilityLabel = "关闭标记管理"
        navigationItem.leftBarButtonItem = close
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            title: "编辑",
            style: .plain,
            target: self,
            action: #selector(editButtonAction)
        )

        tableView.backgroundColor = CIVPalette.canvas()
        tableView.separatorColor = CIVPalette.line()
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 60
        tableView.register(MarkerRowCell.self, forCellReuseIdentifier: "MarkerRowCell")

        let header = UIView()
        let callout = CIVCalloutView.info("标记后会在这位用户的帖子上显示颜色与昵称；屏蔽后默认折叠其内容。")
        header.addSubview(callout)
        NSLayoutConstraint.activate([
            callout.topAnchor.constraint(equalTo: header.topAnchor, constant: 8),
            callout.leadingAnchor.constraint(equalTo: header.leadingAnchor, constant: 16),
            callout.trailingAnchor.constraint(equalTo: header.trailingAnchor, constant: -16),
            callout.bottomAnchor.constraint(equalTo: header.bottomAnchor, constant: -4)
        ])
        headerView = header
        tableView.tableHeaderView = header
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        view.backgroundColor = CIVPalette.canvas()
        tableView.backgroundColor = CIVPalette.canvas()
        reloadContent()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        guard let header = headerView, tableView.bounds.width > 0 else { return }
        let width = tableView.bounds.width
        let size = header.systemLayoutSizeFitting(
            CGSize(width: width, height: 0),
            withHorizontalFittingPriority: .required,
            verticalFittingPriority: .fittingSizeLevel
        )
        if abs(header.frame.width - width) > 0.5 || abs(header.frame.height - size.height) > 0.5 {
            header.frame = CGRect(x: 0, y: 0, width: width, height: size.height)
            tableView.tableHeaderView = header
        }
        emptyView.frame = tableView.bounds
        emptyView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    }

    deinit {
        czzMarkerManager.sharedInstance().pendingHighlightUIDs.removeAllObjects()
    }

    @objc func reloadContent() {
        let manager = czzMarkerManager.sharedInstance()
        let isEmpty = manager.pendingHighlightUIDs.count == 0 &&
            manager.highlightedUIDs.count == 0 &&
            manager.blockedUIDs.count == 0
        tableView.backgroundView = isEmpty ? emptyView : nil
        tableView.tableHeaderView?.isHidden = isEmpty
        tableView.reloadData()
    }

    @objc func cancelButtonAction() {
        navigationController?.popViewController(animated: true)
        dismiss(animated: true)
    }

    @objc func editButtonAction() {
        tableView.setEditing(!tableView.isEditing, animated: true)
    }
}

extension AddMarkerViewController: MarkerColourPickerViewControllerProtocol {
    func didFinishSelecting(colour: UIColor?, for UID: String?) {
        reloadContent()
    }
}

extension AddMarkerViewController {
    override func numberOfSections(in tableView: UITableView) -> Int {
        MarkerSection.allCases.count
    }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        let manager = czzMarkerManager.sharedInstance()
        switch MarkerSection(rawValue: section)! {
        case .pending:
            return manager.pendingHighlightUIDs.count == 0 ? nil : "待定 · \(manager.pendingHighlightUIDs.count)"
        case .highlighted:
            return manager.highlightedUIDs.count == 0 ? nil : "已标记 · \(manager.highlightedUIDs.count)"
        case .blocked:
            return manager.blockedUIDs.count == 0 ? nil : "已屏蔽 · \(manager.blockedUIDs.count)"
        }
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        let manager = czzMarkerManager.sharedInstance()
        switch MarkerSection(rawValue: section)! {
        case .pending: return manager.pendingHighlightUIDs.count
        case .highlighted: return manager.highlightedUIDs.count
        case .blocked: return manager.blockedUIDs.count
        }
    }

    override func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        return nil
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "MarkerRowCell", for: indexPath) as? MarkerRowCell
            ?? MarkerRowCell(style: .default, reuseIdentifier: "MarkerRowCell")
        let manager = czzMarkerManager.sharedInstance()
        switch MarkerSection(rawValue: indexPath.section)! {
        case .pending:
            let uid = manager.pendingHighlightUIDs[indexPath.row] as? String ?? ""
            cell.configure(uid: uid, subtitle: "选择颜色后生效", color: nil, iconName: "flag", isBlocked: false)
        case .highlighted:
            let uid = manager.highlightedUIDs[indexPath.row] as? String ?? ""
            let colour = manager.highlightColour(forUID: uid)
            let nickname = manager.nickname(forUID: uid) ?? ""
            let flag = MarkerRowCell.flagName(for: colour)
            let subtitle = nickname.isEmpty ? "\(flag) · 未设置昵称" : "\(flag) · 昵称：\(nickname)"
            cell.configure(uid: uid, subtitle: subtitle, color: colour, iconName: "flag.fill", isBlocked: false)
        case .blocked:
            let uid = manager.blockedUIDs[indexPath.row] as? String ?? ""
            cell.configure(uid: uid, subtitle: "屏蔽其全部内容", color: nil, iconName: "hand.raised.fill", isBlocked: true)
        }
        return cell
    }

    override func tableView(_ tableView: UITableView, commit editingStyle: UITableViewCell.EditingStyle, forRowAt indexPath: IndexPath) {
        guard editingStyle == .delete else { return }
        let manager = czzMarkerManager.sharedInstance()
        let uid: String?
        switch MarkerSection(rawValue: indexPath.section)! {
        case .pending:
            uid = manager.pendingHighlightUIDs[indexPath.row] as? String
        case .highlighted:
            uid = manager.highlightedUIDs[indexPath.row] as? String
        case .blocked:
            uid = manager.blockedUIDs[indexPath.row] as? String
        }
        if let uid {
            manager.pendingHighlightUIDs.remove(uid)
            manager.highlightedUIDs.remove(uid)
            manager.blockedUIDs.remove(uid)
            manager.save()
        }
        reloadContent()
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let destination = MarkerColourPickerViewController()
        let manager = czzMarkerManager.sharedInstance()
        var uid: String?
        var colour: UIColor?
        var nickname: String?
        switch MarkerSection(rawValue: indexPath.section)! {
        case .pending:
            uid = manager.pendingHighlightUIDs[indexPath.row] as? String
            colour = manager.highlightColour(forUID: uid ?? "")
        case .highlighted:
            uid = manager.highlightedUIDs[indexPath.row] as? String
            colour = manager.highlightColour(forUID: uid ?? "")
            nickname = manager.nickname(forUID: uid ?? "")
        case .blocked:
            uid = manager.blockedUIDs[indexPath.row] as? String
            colour = MarkerColourPickerViewController.blockColour
        }
        destination.UID = uid
        destination.nickname = nickname
        destination.selectedColour = colour
        destination.delegate = self
        CIVSheet.configure(destination)
        present(destination, animated: true)
    }
}
