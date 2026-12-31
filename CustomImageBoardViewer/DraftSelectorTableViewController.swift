//
//  DraftSelectorTableViewController.swift
//  CustomImageBoardViewer
//
//  Created by Craig Zheng on 13/5/17.
//  Copyright © 2017 Craig. All rights reserved.
//

import UIKit

@objc protocol DraftSelectorTableViewControllerDelegate {
    func draftSelector(_ viewController: DraftSelectorTableViewController, selectedContent: String?)
    @objc optional func draftSelectorDidDismiss(_ viewController: DraftSelectorTableViewController)
}

private final class DraftCardCell: UITableViewCell {
    private let cardView = UIView()
    private let iconTile = UIView()
    private let iconView = UIImageView()
    private let contentLabel = UILabel()
    private let timeLabel = UILabel()
    private let chevronView = UIImageView()
    private var isSelectedCard = false

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        selectionStyle = .none
        backgroundColor = .clear
        contentView.backgroundColor = .clear

        cardView.translatesAutoresizingMaskIntoConstraints = false
        cardView.layer.cornerRadius = 14
        cardView.layer.cornerCurve = .continuous
        cardView.layer.borderWidth = 0.75
        contentView.addSubview(cardView)

        iconTile.translatesAutoresizingMaskIntoConstraints = false
        iconTile.backgroundColor = CIVPalette.surface2()
        iconTile.layer.cornerRadius = 10
        iconTile.layer.cornerCurve = .continuous
        cardView.addSubview(iconTile)

        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconView.image = CIVIcon.image(systemName: "doc.text")
        iconView.tintColor = CIVPalette.accentInk()
        iconView.contentMode = .scaleAspectFit
        iconTile.addSubview(iconView)

        contentLabel.translatesAutoresizingMaskIntoConstraints = false
        contentLabel.font = CIVTypography.secondaryEmphasis()
        contentLabel.adjustsFontForContentSizeCategory = true
        contentLabel.textColor = CIVPalette.ink()
        contentLabel.numberOfLines = 1
        contentLabel.lineBreakMode = .byTruncatingTail
        cardView.addSubview(contentLabel)

        timeLabel.translatesAutoresizingMaskIntoConstraints = false
        timeLabel.font = CIVTypography.caption()
        timeLabel.adjustsFontForContentSizeCategory = true
        timeLabel.textColor = CIVPalette.secondaryInk()
        cardView.addSubview(timeLabel)

        chevronView.translatesAutoresizingMaskIntoConstraints = false
        chevronView.image = CIVIcon.image(systemName: "chevron.right", pointSize: 13, weight: .semibold)
        chevronView.tintColor = CIVPalette.tertiaryInk()
        chevronView.contentMode = .scaleAspectFit
        cardView.addSubview(chevronView)

        NSLayoutConstraint.activate([
            cardView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 4),
            cardView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -4),
            cardView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            cardView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),

            iconTile.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 12),
            iconTile.centerYAnchor.constraint(equalTo: cardView.centerYAnchor),
            iconTile.widthAnchor.constraint(equalToConstant: 32),
            iconTile.heightAnchor.constraint(equalToConstant: 32),

            iconView.centerXAnchor.constraint(equalTo: iconTile.centerXAnchor),
            iconView.centerYAnchor.constraint(equalTo: iconTile.centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 16),
            iconView.heightAnchor.constraint(equalToConstant: 16),

            contentLabel.leadingAnchor.constraint(equalTo: iconTile.trailingAnchor, constant: 10),
            contentLabel.topAnchor.constraint(equalTo: cardView.topAnchor, constant: 11),
            contentLabel.trailingAnchor.constraint(lessThanOrEqualTo: chevronView.leadingAnchor, constant: -8),

            timeLabel.leadingAnchor.constraint(equalTo: contentLabel.leadingAnchor),
            timeLabel.topAnchor.constraint(equalTo: contentLabel.bottomAnchor, constant: 2),
            timeLabel.bottomAnchor.constraint(equalTo: cardView.bottomAnchor, constant: -11),

            chevronView.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -12),
            chevronView.centerYAnchor.constraint(equalTo: cardView.centerYAnchor),
            chevronView.widthAnchor.constraint(equalToConstant: 12),
            chevronView.heightAnchor.constraint(equalToConstant: 16)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(text: String, time: String, selected: Bool) {
        isSelectedCard = selected
        contentLabel.text = text
        timeLabel.text = time
        cardView.backgroundColor = selected ? CIVPalette.accentSoft() : CIVPalette.surface()
        cardView.layer.borderColor = (selected ? CIVPalette.accent() : CIVPalette.line()).cgColor
        iconTile.backgroundColor = selected ? CIVPalette.surface() : CIVPalette.surface2()
        contentLabel.textColor = selected ? CIVPalette.accentInk() : CIVPalette.ink()
        accessibilityLabel = "\(text)，\(time)"
        accessibilityTraits = .button
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if #available(iOS 13.0, *), previousTraitCollection?.hasDifferentColorAppearance(comparedTo: traitCollection) == true {
            cardView.layer.borderColor = (isSelectedCard ? CIVPalette.accent() : CIVPalette.line()).cgColor
        }
    }
}

final class DraftSelectorTableViewController: UITableViewController {
    @objc var delegate: DraftSelectorTableViewControllerDelegate?

    private var drafts: [(String, Date)] = DraftManager.drafts.reversed()
    private var selectedIndex: Int?
    private var notifyDelegateOnDismiss = false
    private let headerView = UIView()
    private let titleLabel = UILabel()
    private let subtitleLabel = UILabel()
    private let doneButton = UIButton(type: .system)
    private let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm · dd/MM"
        return formatter
    }()

    private struct CellIdentifier {
        static let draft = "draftCell"
        static let clear = "clearCell"
    }

    private enum Section: Int, CaseIterable {
        case drafts = 0
        case clear
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = CIVPalette.surface()
        tableView.backgroundColor = CIVPalette.surface()
        tableView.separatorStyle = .none
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 68
        tableView.keyboardDismissMode = .interactive
        buildHeader()
        reloadDraftState()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        CIVSheet.configure(self)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        guard let header = tableView.tableHeaderView, tableView.bounds.width > 0 else { return }
        let width = tableView.bounds.width
        let fitting = header.systemLayoutSizeFitting(
            CGSize(width: width, height: 0),
            withHorizontalFittingPriority: .required,
            verticalFittingPriority: .fittingSizeLevel
        )
        if abs(header.frame.width - width) > 0.5 || abs(header.frame.height - fitting.height) > 0.5 {
            header.frame = CGRect(x: 0, y: 0, width: width, height: fitting.height)
            tableView.tableHeaderView = header
        }
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        if notifyDelegateOnDismiss {
            notifyDelegateOnDismiss = false
            delegate?.draftSelectorDidDismiss?(self)
        }
    }

    private func buildHeader() {
        headerView.backgroundColor = CIVPalette.surface()

        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.font = CIVTypography.sheetTitle()
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.textColor = CIVPalette.ink()
        titleLabel.text = "草稿"

        subtitleLabel.translatesAutoresizingMaskIntoConstraints = false
        subtitleLabel.font = CIVTypography.secondary()
        subtitleLabel.adjustsFontForContentSizeCategory = true
        subtitleLabel.textColor = CIVPalette.secondaryInk()

        doneButton.translatesAutoresizingMaskIntoConstraints = false
        doneButton.setTitle("完成", for: .normal)
        doneButton.titleLabel?.font = CIVTypography.button()
        doneButton.titleLabel?.adjustsFontForContentSizeCategory = true
        doneButton.setTitleColor(CIVPalette.accent(), for: .normal)
        doneButton.accessibilityLabel = "完成"
        doneButton.addTarget(self, action: #selector(doneAction), for: .touchUpInside)
        doneButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
        doneButton.widthAnchor.constraint(greaterThanOrEqualToConstant: 48).isActive = true

        let textStack = UIStackView(arrangedSubviews: [titleLabel, subtitleLabel])
        textStack.translatesAutoresizingMaskIntoConstraints = false
        textStack.axis = .vertical
        textStack.spacing = 2
        headerView.addSubview(textStack)
        headerView.addSubview(doneButton)
        NSLayoutConstraint.activate([
            textStack.leadingAnchor.constraint(equalTo: headerView.leadingAnchor, constant: 20),
            textStack.topAnchor.constraint(equalTo: headerView.topAnchor, constant: 14),
            textStack.bottomAnchor.constraint(equalTo: headerView.bottomAnchor, constant: -10),
            textStack.trailingAnchor.constraint(lessThanOrEqualTo: doneButton.leadingAnchor, constant: -12),
            doneButton.trailingAnchor.constraint(equalTo: headerView.trailingAnchor, constant: -16),
            doneButton.centerYAnchor.constraint(equalTo: textStack.centerYAnchor)
        ])
        tableView.tableHeaderView = headerView
    }

    private func reloadDraftState() {
        drafts = DraftManager.drafts.reversed()
        if let selectedIndex, selectedIndex >= drafts.count {
            self.selectedIndex = nil
        }
        subtitleLabel.text = drafts.isEmpty ? "没有已保存的草稿" : "\(drafts.count) 条已保存的草稿"
        tableView.reloadData()
    }

    @objc private func doneAction() {
        notifyDelegateOnDismiss = true
        dismiss(animated: true)
    }

    @objc private func clearAllAction() {
        DraftManager.clear()
        selectedIndex = nil
        reloadDraftState()
    }

    private func timeString(for date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) {
            let formatter = DateFormatter()
            formatter.dateFormat = "HH:mm"
            return "\(formatter.string(from: date)) · 今天"
        }
        return dateFormatter.string(from: date)
    }

    // MARK: - Table view data source

    override func numberOfSections(in tableView: UITableView) -> Int {
        Section.allCases.count
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch Section(rawValue: section)! {
        case .drafts: return drafts.count
        case .clear: return drafts.isEmpty ? 0 : 1
        }
    }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        return nil
    }

    override func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        return nil
    }

    override func tableView(_ tableView: UITableView, heightForHeaderInSection section: Int) -> CGFloat {
        return section == Section.drafts.rawValue ? 8 : 0
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        switch Section(rawValue: indexPath.section)! {
        case .drafts:
            let cell = tableView.dequeueReusableCell(withIdentifier: CellIdentifier.draft) as? DraftCardCell
                ?? DraftCardCell(style: .default, reuseIdentifier: CellIdentifier.draft)
            let draft = drafts[indexPath.row]
            cell.configure(text: draft.0, time: timeString(for: draft.1), selected: selectedIndex == indexPath.row)
            return cell
        case .clear:
            let cell = tableView.dequeueReusableCell(withIdentifier: CellIdentifier.clear)
                ?? UITableViewCell(style: .default, reuseIdentifier: CellIdentifier.clear)
            cell.selectionStyle = .none
            cell.backgroundColor = .clear
            cell.contentView.backgroundColor = .clear
            cell.contentView.subviews.forEach { $0.removeFromSuperview() }
            let button = CIVButton.danger(title: "清空全部草稿", systemImageName: "trash")
            button.addTarget(self, action: #selector(clearAllAction), for: .touchUpInside)
            cell.contentView.addSubview(button)
            NSLayoutConstraint.activate([
                button.topAnchor.constraint(equalTo: cell.contentView.topAnchor, constant: 8),
                button.leadingAnchor.constraint(equalTo: cell.contentView.leadingAnchor, constant: 16),
                button.trailingAnchor.constraint(equalTo: cell.contentView.trailingAnchor, constant: -16),
                button.bottomAnchor.constraint(equalTo: cell.contentView.bottomAnchor, constant: -16)
            ])
            return cell
        }
    }

    // MARK: - Table view delegate

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        guard Section(rawValue: indexPath.section)! == .drafts, indexPath.row < drafts.count else { return }
        selectedIndex = indexPath.row
        tableView.reloadData()
        delegate?.draftSelector(self, selectedContent: drafts[indexPath.row].0)
    }

    override func tableView(_ tableView: UITableView,
                            trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        guard Section(rawValue: indexPath.section)! == .drafts, indexPath.row < drafts.count else { return nil }
        let draft = drafts[indexPath.row].0
        let action = UIContextualAction(style: .destructive, title: "删除") { [weak self] _, _, completion in
            DraftManager.delete(draft)
            self?.reloadDraftState()
            completion(true)
        }
        action.image = CIVIcon.image(systemName: "trash")
        return UISwipeActionsConfiguration(actions: [action])
    }
}
