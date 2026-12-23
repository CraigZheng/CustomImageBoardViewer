//
//  CustomAppearanceNavigationController.swift
//  CustomImageBoardViewer
//
//  Created by Haozheng Zheng on 21/5/20.
//  Copyright © 2020 Craig. All rights reserved.
//

import Foundation

@objc class CustomAppearanceNavigationController: UINavigationController {
    override func viewDidLoad() {
        super.viewDidLoad()
        applyAppearance()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if previousTraitCollection?.userInterfaceStyle != traitCollection.userInterfaceStyle {
            applyAppearance()
        }
    }
}
