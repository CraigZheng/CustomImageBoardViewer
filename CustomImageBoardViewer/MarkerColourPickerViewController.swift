//
//  MarkerColourPickerViewController.swift
//  CustomImageBoardViewer
//
//  Created by Craig on 19/10/16.
//  Copyright © 2016 Craig. All rights reserved.
//

import UIKit

protocol MarkerColourPickerViewControllerProtocol {
    func didFinishSelecting(colour: UIColor?, for UID: String?)
}

final class MarkerColourPickerViewController: UIViewController {
    var delegate: MarkerColourPickerViewControllerProtocol?
    var UID: String? {
        didSet {
            updateHeader()
        }
    }
    var nickname: String? {
        didSet {
            nicknameField?.text = nickname
        }
    }
    var selectedColour: UIColor? {
        didSet {
            updateSelection()
        }
    }

    static let blockColour = UIColor.white
    private let palette: [UIColor] = [
        UIColor(red: 0.09, green: 0.094, blue: 0.102, alpha: 1),
        UIColor(red: 0.725, green: 0.188, blue: 0.141, alpha: 1),
        UIColor(red: 0.914, green: 0.306, blue: 0.141, alpha: 1),
        UIColor(red: 0.851, green: 0.604, blue: 0.110, alpha: 1),
        UIColor(red: 0.184, green: 0.490, blue: 0.310, alpha: 1),
        UIColor(red: 0.255, green: 0.412, blue: 0.788, alpha: 1),
        UIColor(red: 0.435, green: 0.294, blue: 0.722, alpha: 1),
        UIColor(red: 0.561, green: 0.580, blue: 0.612, alpha: 1)
    ]

    private var subtitleLabel: UILabel?
    private var flagTile: UIView?
    private var flagView: UIImageView?
    private var nicknameField: CIVTextField?
    private var swatchButtons: [UIButton] = []
    private var blockButton: CIVButton?
    private var saveButton: CIVButton?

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
        stack.spacing = 12
        scrollView.addSubview(stack)

        let header = CIVSheetHeaderView(title: "标记用户", subtitle: nil, target: self, action: #selector(cancelAction))
        stack.addArrangedSubview(header)

        let subtitle = UILabel()
        subtitle.font = CIVTypography.secondary()
        subtitle.adjustsFontForContentSizeCategory = true
        subtitle.textColor = CIVPalette.secondaryInk()
        subtitle.numberOfLines = 1
        subtitleLabel = subtitle
        stack.insertArrangedSubview(subtitle, at: 1)

        let previewCard = CIVCardView(cornerRadius: 14)
        previewCard.backgroundColor = CIVPalette.surface2()
        let tile = UIView()
        tile.translatesAutoresizingMaskIntoConstraints = false
        tile.backgroundColor = CIVPalette.accentSoft()
        tile.layer.cornerRadius = 12
        tile.layer.cornerCurve = .continuous
        previewCard.addSubview(tile)
        flagTile = tile

        let flag = UIImageView()
        flag.translatesAutoresizingMaskIntoConstraints = false
        flag.contentMode = .scaleAspectFit
        flag.image = CIVIcon.image(systemName: "flag.fill")
        tile.addSubview(flag)
        flagView = flag

        let nicknameLabel = UILabel()
        nicknameLabel.font = CIVTypography.caption()
        nicknameLabel.adjustsFontForContentSizeCategory = true
        nicknameLabel.textColor = CIVPalette.secondaryInk()
        nicknameLabel.text = "昵称"

        let field = CIVTextField(placeholder: "昵称（选填）", systemImageName: nil)
        field.delegate = self
        field.returnKeyType = .done
        field.autocorrectionType = .no
        field.text = nickname
        nicknameField = field

        let previewText = UIStackView(arrangedSubviews: [nicknameLabel, field])
        previewText.translatesAutoresizingMaskIntoConstraints = false
        previewText.axis = .vertical
        previewText.spacing = 4
        previewCard.addSubview(previewText)
        NSLayoutConstraint.activate([
            tile.leadingAnchor.constraint(equalTo: previewCard.leadingAnchor, constant: 12),
            tile.topAnchor.constraint(equalTo: previewCard.topAnchor, constant: 12),
            tile.bottomAnchor.constraint(equalTo: previewCard.bottomAnchor, constant: -12),
            tile.widthAnchor.constraint(equalToConstant: 42),
            tile.heightAnchor.constraint(equalToConstant: 42),
            flag.centerXAnchor.constraint(equalTo: tile.centerXAnchor),
            flag.centerYAnchor.constraint(equalTo: tile.centerYAnchor),
            flag.widthAnchor.constraint(equalToConstant: 22),
            flag.heightAnchor.constraint(equalToConstant: 22),
            previewText.leadingAnchor.constraint(equalTo: tile.trailingAnchor, constant: 12),
            previewText.trailingAnchor.constraint(equalTo: previewCard.trailingAnchor, constant: -12),
            previewText.topAnchor.constraint(equalTo: previewCard.topAnchor, constant: 10),
            previewText.bottomAnchor.constraint(equalTo: previewCard.bottomAnchor, constant: -10)
        ])
        stack.addArrangedSubview(previewCard)
        stack.setCustomSpacing(16, after: previewCard)

        let colourLabel = UILabel()
        colourLabel.font = CIVTypography.caption()
        colourLabel.adjustsFontForContentSizeCategory = true
        colourLabel.textColor = CIVPalette.secondaryInk()
        colourLabel.text = "标记颜色"
        stack.addArrangedSubview(colourLabel)

        var buttons: [UIButton] = []
        let grid = UIStackView()
        grid.axis = .vertical
        grid.spacing = 10
        grid.alignment = .leading
        for rowIndex in 0..<2 {
            let row = UIStackView()
            row.axis = .horizontal
            row.spacing = 10
            for columnIndex in 0..<4 {
                let index = rowIndex * 4 + columnIndex
                let button = UIButton(type: .custom)
                button.translatesAutoresizingMaskIntoConstraints = false
                button.backgroundColor = palette[index]
                button.layer.cornerRadius = 22
                button.layer.cornerCurve = .continuous
                button.layer.borderWidth = 3
                button.layer.borderColor = UIColor.clear.cgColor
                button.tag = index
                button.accessibilityLabel = "颜色 \(index + 1)"
                button.addTarget(self, action: #selector(colourTapped(_:)), for: .touchUpInside)
                NSLayoutConstraint.activate([
                    button.widthAnchor.constraint(equalToConstant: 44),
                    button.heightAnchor.constraint(equalToConstant: 44)
                ])
                buttons.append(button)
                row.addArrangedSubview(button)
            }
            grid.addArrangedSubview(row)
        }
        swatchButtons = buttons
        stack.addArrangedSubview(grid)

        let block = CIVButton.secondary(title: "屏蔽该用户", systemImageName: "hand.raised.fill")
        block.addTarget(self, action: #selector(blockTapped), for: .touchUpInside)
        blockButton = block
        stack.addArrangedSubview(block)
        stack.setCustomSpacing(16, after: block)

        let cancel = CIVButton.secondary(title: "取消", systemImageName: nil)
        cancel.addTarget(self, action: #selector(cancelAction), for: .touchUpInside)
        let save = CIVButton.primary(title: "保存标记", systemImageName: "checkmark")
        save.addTarget(self, action: #selector(saveAction), for: .touchUpInside)
        saveButton = save
        let actions = UIStackView(arrangedSubviews: [cancel, save])
        actions.axis = .horizontal
        actions.spacing = 10
        actions.distribution = .fillEqually
        stack.addArrangedSubview(actions)

        let remove = CIVButton.danger(title: "移除标记", systemImageName: "trash")
        remove.addTarget(self, action: #selector(removeAction), for: .touchUpInside)
        stack.addArrangedSubview(remove)

        let safeArea = rootView.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: safeArea.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: rootView.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: rootView.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: rootView.bottomAnchor),
            stack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 12),
            stack.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor, constant: -20),
            stack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -24),
            stack.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor, constant: -40)
        ])

        if selectedColour == nil {
            selectedColour = palette[2]
        }
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        nicknameField?.text = nickname
        updateHeader()
        updateSelection()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        if sheetPresentationController == nil {
            CIVSheet.configure(self)
        }
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        delegate?.didFinishSelecting(colour: selectedColour, for: UID)
    }

    private func updateHeader() {
        subtitleLabel?.text = UID.map { "UID · \($0)" } ?? "UID"
    }

    private func updateSelection() {
        guard isViewLoaded else { return }
        let isBlocked = selectedColour == Self.blockColour
        if isBlocked {
            flagTile?.backgroundColor = CIVPalette.chip()
            flagView?.image = CIVIcon.image(systemName: "hand.raised.fill")
            flagView?.tintColor = CIVPalette.secondaryInk()
            blockButton?.setPrimaryAppearance(true)
            blockButton?.setSymbolName("checkmark")
        } else {
            if let color = selectedColour {
                flagTile?.backgroundColor = color
                flagView?.tintColor = .black
            } else {
                flagTile?.backgroundColor = CIVPalette.accentSoft()
                flagView?.tintColor = CIVPalette.accentInk()
            }
            flagView?.image = CIVIcon.image(systemName: "flag.fill")
            blockButton?.setPrimaryAppearance(false)
            blockButton?.setSymbolName("hand.raised.fill")
        }
        for button in swatchButtons {
            let color = palette[button.tag]
            let isSelected = !isBlocked && selectedColour == color
            button.layer.borderColor = (isSelected ? CIVPalette.ink() : UIColor.clear).cgColor
            button.accessibilityTraits = isSelected ? [.button, .selected] : .button
        }
        saveButton?.accessibilityLabel = isBlocked ? "保存屏蔽" : "保存标记"
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if #available(iOS 13.0, *), previousTraitCollection?.hasDifferentColorAppearance(comparedTo: traitCollection) == true {
            updateSelection()
        }
    }

    @objc private func colourTapped(_ sender: UIButton) {
        guard sender.tag < palette.count else { return }
        selectedColour = palette[sender.tag]
    }

    @objc private func blockTapped() {
        selectedColour = Self.blockColour
    }

    @objc private func cancelAction() {
        dismiss(animated: true)
    }

    @objc private func saveAction() {
        guard let uid = UID, !uid.isEmpty else {
            dismiss(animated: true)
            return
        }
        let manager = czzMarkerManager.sharedInstance()
        if let nickname {
            manager.highlightUID(uid, withNickname: nickname)
        }
        if selectedColour == Self.blockColour {
            manager.unHighlightUID(uid)
            manager.blockUID(uid)
        } else if let color = selectedColour {
            manager.unBlockUID(uid)
            manager.highlightUID(uid, withColour: color)
        }
        dismiss(animated: true)
    }

    @objc private func removeAction() {
        guard let uid = UID, !uid.isEmpty else {
            dismiss(animated: true)
            return
        }
        let manager = czzMarkerManager.sharedInstance()
        manager.pendingHighlightUIDs.remove(uid)
        manager.unHighlightUID(uid)
        manager.unBlockUID(uid)
        dismiss(animated: true)
    }
}

extension MarkerColourPickerViewController: UITextFieldDelegate {
    func textField(_ textField: UITextField, shouldChangeCharactersIn range: NSRange, replacementString string: String) -> Bool {
        let current = (textField.text ?? "") as NSString
        let replacement = current.replacingCharacters(in: range, with: string)
        return replacement.count <= 50
    }

    func textFieldDidChangeSelection(_ textField: UITextField) {
        nickname = textField.text
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        textField.resignFirstResponder()
        return true
    }
}
