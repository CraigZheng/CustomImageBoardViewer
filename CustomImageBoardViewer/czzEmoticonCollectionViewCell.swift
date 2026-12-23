//
//  czzEmoticonCollectionViewCell.swift
//  CustomImageBoardViewer
//
//  Created by Craig Zheng on 17/3/17.
//  Copyright © 2017 Craig. All rights reserved.
//

import UIKit

class czzEmoticonCollectionViewCell: UICollectionViewCell {

    /// Insets between the icon and the cell edges, matching the original nib.
    private static let iconInset: CGFloat = 0
    private static let iconContentMode: UIView.ContentMode = .scaleAspectFit

    @objc let iconView: UIImageView = {
        let imageView = UIImageView()
        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.contentMode = iconContentMode
        imageView.isUserInteractionEnabled = false
        return imageView
    }()

    override init(frame: CGRect) {
        super.init(frame: frame)
        commonInit()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        commonInit()
    }

    private func commonInit() {
        backgroundColor = CIVPalette.surface2()
        contentView.backgroundColor = CIVPalette.surface2()
        contentView.layer.cornerRadius = 10
        contentView.layer.cornerCurve = .continuous
        contentView.layer.borderWidth = 0.75
        contentView.layer.borderColor = CIVPalette.line().cgColor
        contentView.clipsToBounds = true
        contentView.addSubview(iconView)
        NSLayoutConstraint.activate([
            iconView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 8),
            iconView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 8),
            iconView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -8),
            iconView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -8)
        ])
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if #available(iOS 13.0, *), previousTraitCollection?.hasDifferentColorAppearance(comparedTo: traitCollection) == true {
            contentView.layer.borderColor = CIVPalette.line().cgColor
        }
    }
}
