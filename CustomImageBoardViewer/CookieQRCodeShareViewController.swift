//
//  CookieQRCodeShareViewController.swift
//  CustomImageBoardViewer
//
//  Created by Craig Zheng on 5/2/18.
//  Copyright © 2018 Craig. All rights reserved.
//

import CoreImage
import UIKit

final class CookieQRCodeShareViewController: UIViewController {
    var cookieJson = ""

    private let qrCodeImageView = UIImageView()
    private let valueLabel = UILabel()
    private var qrImage: UIImage?
    private var cookieValue: String?

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "分享饼干"
        navigationItem.largeTitleDisplayMode = .never
        view.backgroundColor = CIVPalette.canvas()
        buildLayout()
        render()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        view.backgroundColor = CIVPalette.canvas()
        render()
    }

    private func buildLayout() {
        let scrollView = UIScrollView()
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.alwaysBounceVertical = true
        view.addSubview(scrollView)

        let stack = UIStackView()
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .vertical
        stack.alignment = .fill
        stack.spacing = 14
        scrollView.addSubview(stack)

        let qrCard = CIVCardView(cornerRadius: 22)
        qrCard.backgroundColor = CIVPalette.surface()
        qrCard.translatesAutoresizingMaskIntoConstraints = false
        stack.addArrangedSubview(qrCard)

        qrCodeImageView.translatesAutoresizingMaskIntoConstraints = false
        qrCodeImageView.contentMode = .scaleAspectFit
        qrCodeImageView.backgroundColor = .white
        qrCodeImageView.layer.cornerRadius = 12
        qrCodeImageView.layer.cornerCurve = .continuous
        qrCodeImageView.clipsToBounds = true
        qrCodeImageView.isAccessibilityElement = true
        qrCodeImageView.accessibilityLabel = "饼干二维码"
        qrCard.addSubview(qrCodeImageView)

        valueLabel.translatesAutoresizingMaskIntoConstraints = false
        valueLabel.font = CIVTypography.mono()
        valueLabel.adjustsFontForContentSizeCategory = true
        valueLabel.textColor = CIVPalette.ink()
        valueLabel.textAlignment = .center
        valueLabel.numberOfLines = 0
        valueLabel.lineBreakMode = .byCharWrapping
        qrCard.addSubview(valueLabel)

        NSLayoutConstraint.activate([
            qrCodeImageView.topAnchor.constraint(equalTo: qrCard.topAnchor, constant: 22),
            qrCodeImageView.centerXAnchor.constraint(equalTo: qrCard.centerXAnchor),
            qrCodeImageView.widthAnchor.constraint(equalToConstant: 224),
            qrCodeImageView.heightAnchor.constraint(equalToConstant: 224),
            valueLabel.topAnchor.constraint(equalTo: qrCodeImageView.bottomAnchor, constant: 14),
            valueLabel.leadingAnchor.constraint(equalTo: qrCard.leadingAnchor, constant: 18),
            valueLabel.trailingAnchor.constraint(equalTo: qrCard.trailingAnchor, constant: -18),
            valueLabel.bottomAnchor.constraint(equalTo: qrCard.bottomAnchor, constant: -18)
        ])

        let hint = UILabel()
        hint.font = CIVTypography.secondary()
        hint.adjustsFontForContentSizeCategory = true
        hint.textColor = CIVPalette.secondaryInk()
        hint.textAlignment = .center
        hint.numberOfLines = 0
        hint.text = "让朋友在客户端「饼干管理器」中扫码，即可导入同一个身份。"
        stack.addArrangedSubview(hint)

        let save = CIVButton.primary(title: "保存到相册", systemImageName: "arrow.down.to.line")
        save.addTarget(self, action: #selector(saveAction), for: .touchUpInside)
        stack.addArrangedSubview(save)

        let share = CIVButton.secondary(title: "系统分享", systemImageName: "square.and.arrow.up")
        share.addTarget(self, action: #selector(shareAction), for: .touchUpInside)
        stack.addArrangedSubview(share)

        let callout = CIVCalloutView.warning("二维码包含你的发帖身份。只分享给信任的人，任何拿到二维码的人都可以用你的身份发帖。")
        stack.addArrangedSubview(callout)

        let safeArea = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: safeArea.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: safeArea.bottomAnchor),
            stack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 18),
            stack.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor, constant: -20),
            stack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -24),
            stack.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor, constant: -40)
        ])
    }

    private func render() {
        cookieValue = czzCookieManager.sharedInstance().cookie(from: cookieJson)
        valueLabel.text = cookieValue ?? "无法读取饼干数值"
        if !cookieJson.isEmpty, let data = cookieJson.data(using: .utf8), let image = qrForData(data) {
            qrImage = image
            qrCodeImageView.image = image
        } else {
            qrImage = nil
        }
    }

    private func qrForData(_ data: Data) -> UIImage? {
        guard let filter = CIFilter(name: "CIQRCodeGenerator") else { return nil }
        filter.setValue(data, forKey: "inputMessage")
        filter.setValue("M", forKey: "inputCorrectionLevel")
        guard let output = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 10, y: 10)) else { return nil }
        let context = CIContext()
        guard let cgImage = context.createCGImage(output, from: output.extent) else { return nil }
        return UIImage(cgImage: cgImage)
    }

    @objc private func saveAction() {
        guard let qrImage else { return }
        UIImageWriteToSavedPhotosAlbum(qrImage, self, #selector(image(_:didFinishSavingWithError:contextInfo:)), nil)
    }

    @objc private func image(_ image: UIImage, didFinishSavingWithError error: Error?, contextInfo: UnsafeRawPointer) {
        if error != nil {
            czzBannerNotificationUtil.displayMessage("保存失败，请检查相册权限", position: .top)
        } else {
            czzBannerNotificationUtil.displayMessage("二维码已保存到相册", position: .top)
        }
    }

    @objc private func shareAction() {
        var items: [Any] = []
        if let qrImage { items.append(qrImage) }
        if let cookieValue, !cookieValue.isEmpty { items.append(cookieValue) }
        guard !items.isEmpty else { return }
        let activity = UIActivityViewController(activityItems: items, applicationActivities: nil)
        activity.popoverPresentationController?.sourceView = view
        activity.popoverPresentationController?.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 1, height: 1)
        present(activity, animated: true)
    }
}
