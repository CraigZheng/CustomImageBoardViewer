//
//  QRCodeScannerViewController.swift
//  CustomImageBoardViewer
//
//  Created by Craig Zheng on 2/1/18.
//  Copyright © 2018 Craig. All rights reserved.
//

import AVFoundation
import CoreImage
import UIKit

private final class CIVQRViewfinderView: UIView {
    private let scanLine = UIView()
    private let cornersLayer = CAShapeLayer()
    private var isAnimating = false
    private let brightAccent = UIColor(red: 1.0, green: 0.42, blue: 0.27, alpha: 1)

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        layer.addSublayer(cornersLayer)
        cornersLayer.fillColor = UIColor.clear.cgColor
        cornersLayer.strokeColor = brightAccent.cgColor
        cornersLayer.lineWidth = 4
        cornersLayer.lineCap = .round
        cornersLayer.lineJoin = .round

        scanLine.backgroundColor = brightAccent.withAlphaComponent(0.9)
        scanLine.layer.cornerRadius = 1
        addSubview(scanLine)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let bounds = self.bounds
        let path = UIBezierPath()
        let length: CGFloat = 28
        let inset: CGFloat = 2
        let minX = bounds.minX + inset
        let maxX = bounds.maxX - inset
        let minY = bounds.minY + inset
        let maxY = bounds.maxY - inset

        path.move(to: CGPoint(x: minX, y: minY + length))
        path.addLine(to: CGPoint(x: minX, y: minY))
        path.addLine(to: CGPoint(x: minX + length, y: minY))

        path.move(to: CGPoint(x: maxX - length, y: minY))
        path.addLine(to: CGPoint(x: maxX, y: minY))
        path.addLine(to: CGPoint(x: maxX, y: minY + length))

        path.move(to: CGPoint(x: minX, y: maxY - length))
        path.addLine(to: CGPoint(x: minX, y: maxY))
        path.addLine(to: CGPoint(x: minX + length, y: maxY))

        path.move(to: CGPoint(x: maxX - length, y: maxY))
        path.addLine(to: CGPoint(x: maxX, y: maxY))
        path.addLine(to: CGPoint(x: maxX, y: maxY - length))

        cornersLayer.frame = bounds
        cornersLayer.path = path.cgPath
        scanLine.frame = CGRect(x: 12, y: 12, width: max(0, bounds.width - 24), height: 2)
        if window != nil && !UIAccessibility.isReduceMotionEnabled {
            startAnimating()
        } else {
            stopAnimating()
            scanLine.isHidden = UIAccessibility.isReduceMotionEnabled
        }
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil {
            stopAnimating()
        } else if !UIAccessibility.isReduceMotionEnabled {
            startAnimating()
        }
    }

    private func startAnimating() {
        guard !isAnimating, bounds.height > 0 else { return }
        scanLine.layer.removeAnimation(forKey: "scan")
        isAnimating = true
        scanLine.isHidden = false
        let animation = CABasicAnimation(keyPath: "position.y")
        animation.fromValue = 14
        animation.toValue = bounds.height - 14
        animation.duration = 2.0
        animation.autoreverses = true
        animation.repeatCount = .infinity
        animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        scanLine.layer.add(animation, forKey: "scan")
    }

    private func stopAnimating() {
        isAnimating = false
        scanLine.layer.removeAnimation(forKey: "scan")
    }
}

final class QRCodeScannerViewController: UIViewController {
    private let cameraPreviewView = UIView()
    private let viewfinder = CIVQRViewfinderView()
    private let permissionLabel = UILabel()
    private let settingsButton = UIButton(type: .system)
    private var captureSession: AVCaptureSession?
    private var previewLayer: AVCaptureVideoPreviewLayer?
    private var warningAlertController: UIAlertController?
    private var capturedCookie: String?
    private var isHandlingCode = false
    private var previousNavigationBarTintColor: UIColor?

    override func loadView() {
        let rootView = UIView()
        rootView.backgroundColor = .black
        view = rootView

        cameraPreviewView.translatesAutoresizingMaskIntoConstraints = false
        cameraPreviewView.backgroundColor = .black
        rootView.addSubview(cameraPreviewView)

        viewfinder.translatesAutoresizingMaskIntoConstraints = false
        rootView.addSubview(viewfinder)

        let heading = UILabel()
        heading.translatesAutoresizingMaskIntoConstraints = false
        heading.font = CIVTypography.sectionTitle()
        heading.adjustsFontForContentSizeCategory = true
        heading.textColor = .white
        heading.textAlignment = .center
        heading.numberOfLines = 0
        heading.text = "将饼干二维码放入框内"
        rootView.addSubview(heading)

        let detail = UILabel()
        detail.translatesAutoresizingMaskIntoConstraints = false
        detail.font = CIVTypography.secondary()
        detail.adjustsFontForContentSizeCategory = true
        detail.textColor = UIColor.white.withAlphaComponent(0.72)
        detail.textAlignment = .center
        detail.numberOfLines = 0
        detail.text = "扫码后自动填入饼干数值，确认后即可启用。"
        rootView.addSubview(detail)

        permissionLabel.translatesAutoresizingMaskIntoConstraints = false
        permissionLabel.font = CIVTypography.secondary()
        permissionLabel.adjustsFontForContentSizeCategory = true
        permissionLabel.textColor = UIColor(red: 0.91, green: 0.72, blue: 0.40, alpha: 1)
        permissionLabel.textAlignment = .center
        permissionLabel.numberOfLines = 0
        permissionLabel.text = "相机权限未开启。你仍可从系统图片库选择二维码图片。"
        permissionLabel.isHidden = true
        rootView.addSubview(permissionLabel)

        settingsButton.translatesAutoresizingMaskIntoConstraints = false
        settingsButton.setTitle("前往系统设置", for: .normal)
        settingsButton.setTitleColor(UIColor(red: 1.0, green: 0.42, blue: 0.27, alpha: 1), for: .normal)
        settingsButton.titleLabel?.font = CIVTypography.smallButton()
        settingsButton.titleLabel?.adjustsFontForContentSizeCategory = true
        settingsButton.accessibilityLabel = "前往系统设置开启相机权限"
        settingsButton.isHidden = true
        settingsButton.addTarget(self, action: #selector(openSettingsAction), for: .touchUpInside)
        rootView.addSubview(settingsButton)

        let libraryButton = UIButton(type: .system)
        libraryButton.translatesAutoresizingMaskIntoConstraints = false
        libraryButton.setTitle("从系统图片库中选择", for: .normal)
        libraryButton.setImage(CIVIcon.image(systemName: "photo"), for: .normal)
        libraryButton.tintColor = .white
        libraryButton.setTitleColor(.white, for: .normal)
        libraryButton.titleLabel?.font = CIVTypography.button()
        libraryButton.titleLabel?.adjustsFontForContentSizeCategory = true
        libraryButton.backgroundColor = UIColor.white.withAlphaComponent(0.14)
        libraryButton.layer.cornerRadius = 12
        libraryButton.layer.cornerCurve = .continuous
        libraryButton.layer.borderWidth = 0.75
        libraryButton.layer.borderColor = UIColor.white.withAlphaComponent(0.24).cgColor
        libraryButton.contentEdgeInsets = UIEdgeInsets(top: 12, left: 16, bottom: 12, right: 16)
        libraryButton.imageEdgeInsets = UIEdgeInsets(top: 0, left: 0, bottom: 0, right: 8)
        libraryButton.accessibilityLabel = "从系统图片库中选择二维码"
        libraryButton.addTarget(self, action: #selector(loadFromLibraryAction(_:)), for: .touchUpInside)
        rootView.addSubview(libraryButton)

        let hint = UILabel()
        hint.translatesAutoresizingMaskIntoConstraints = false
        hint.font = CIVTypography.caption()
        hint.adjustsFontForContentSizeCategory = true
        hint.textColor = UIColor.white.withAlphaComponent(0.52)
        hint.textAlignment = .center
        hint.numberOfLines = 0
        hint.text = "也可以使用相机扫描本地图片中的二维码"
        rootView.addSubview(hint)

        NSLayoutConstraint.activate([
            cameraPreviewView.topAnchor.constraint(equalTo: rootView.topAnchor),
            cameraPreviewView.bottomAnchor.constraint(equalTo: rootView.bottomAnchor),
            cameraPreviewView.leadingAnchor.constraint(equalTo: rootView.leadingAnchor),
            cameraPreviewView.trailingAnchor.constraint(equalTo: rootView.trailingAnchor),

            viewfinder.centerXAnchor.constraint(equalTo: rootView.centerXAnchor),
            viewfinder.centerYAnchor.constraint(equalTo: rootView.centerYAnchor, constant: -76),
            viewfinder.widthAnchor.constraint(equalToConstant: 252),
            viewfinder.heightAnchor.constraint(equalToConstant: 252),

            heading.topAnchor.constraint(equalTo: viewfinder.bottomAnchor, constant: 22),
            heading.leadingAnchor.constraint(equalTo: rootView.leadingAnchor, constant: 24),
            heading.trailingAnchor.constraint(equalTo: rootView.trailingAnchor, constant: -24),
            detail.topAnchor.constraint(equalTo: heading.bottomAnchor, constant: 6),
            detail.leadingAnchor.constraint(equalTo: heading.leadingAnchor),
            detail.trailingAnchor.constraint(equalTo: heading.trailingAnchor),

            permissionLabel.topAnchor.constraint(equalTo: detail.bottomAnchor, constant: 12),
            permissionLabel.leadingAnchor.constraint(equalTo: heading.leadingAnchor),
            permissionLabel.trailingAnchor.constraint(equalTo: heading.trailingAnchor),
            settingsButton.topAnchor.constraint(equalTo: permissionLabel.bottomAnchor, constant: 4),
            settingsButton.centerXAnchor.constraint(equalTo: rootView.centerXAnchor),
            settingsButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 44),

            hint.leadingAnchor.constraint(equalTo: rootView.leadingAnchor, constant: 20),
            hint.trailingAnchor.constraint(equalTo: rootView.trailingAnchor, constant: -20),
            hint.bottomAnchor.constraint(equalTo: rootView.safeAreaLayoutGuide.bottomAnchor, constant: -12),
            libraryButton.leadingAnchor.constraint(equalTo: rootView.leadingAnchor, constant: 20),
            libraryButton.trailingAnchor.constraint(equalTo: rootView.trailingAnchor, constant: -20),
            libraryButton.bottomAnchor.constraint(equalTo: hint.topAnchor, constant: -12),
            libraryButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 48)
        ])
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        previousNavigationBarTintColor = navigationController?.navigationBar.tintColor
        title = "扫描饼干二维码"
        navigationItem.largeTitleDisplayMode = .never
        configureNavigationAppearance()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        previewLayer?.frame = cameraPreviewView.bounds
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        requestCameraAccessIfNeeded()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        stopSession()
        capturedCookie = nil
        isHandlingCode = false
        navigationController?.navigationBar.tintColor = previousNavigationBarTintColor ?? CIVPalette.ink()
        navigationController?.setNavigationBarHidden(false, animated: false)
    }

    private func configureNavigationAppearance() {
        let appearance = UINavigationBarAppearance()
        appearance.configureWithTransparentBackground()
        appearance.backgroundColor = .clear
        appearance.shadowColor = .clear
        appearance.titleTextAttributes = [.foregroundColor: UIColor.white]
        appearance.backButtonAppearance.normal.titleTextAttributes = [.foregroundColor: UIColor.white]
        navigationItem.standardAppearance = appearance
        navigationItem.scrollEdgeAppearance = appearance
        navigationItem.compactAppearance = appearance
        navigationController?.navigationBar.tintColor = .white
        navigationController?.navigationBar.prefersLargeTitles = false
    }

    private func requestCameraAccessIfNeeded() {
        let status = AVCaptureDevice.authorizationStatus(for: .video)
        switch status {
        case .authorized:
            permissionLabel.isHidden = true
            settingsButton.isHidden = true
            setUpScanner()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                DispatchQueue.main.async {
                    if granted {
                        self?.permissionLabel.isHidden = true
                        self?.settingsButton.isHidden = true
                        self?.setUpScanner()
                    } else {
                        self?.showCameraUnavailable(message: "相机权限未开启。你仍可从系统图片库选择二维码图片。")
                    }
                }
            }
        case .denied, .restricted:
            showCameraUnavailable(message: "相机权限未开启。你仍可从系统图片库选择二维码图片，或前往系统设置授权。")
        @unknown default:
            showCameraUnavailable(message: "当前无法使用相机。你仍可从系统图片库选择二维码图片。")
        }
    }

    private func showCameraUnavailable(message: String) {
        permissionLabel.text = message
        permissionLabel.isHidden = false
        settingsButton.isHidden = AVCaptureDevice.authorizationStatus(for: .video) != .denied
    }

    private func setUpScanner() {
        stopSession()
        captureSession = AVCaptureSession()
        guard let session = captureSession,
              let device = AVCaptureDevice.default(for: .video),
              let input = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(input) else {
            showCameraUnavailable(message: "当前设备没有可用相机，请从系统图片库选择二维码图片。")
            return
        }
        session.beginConfiguration()
        session.addInput(input)
        let output = AVCaptureMetadataOutput()
        if session.canAddOutput(output) {
            session.addOutput(output)
            output.setMetadataObjectsDelegate(self, queue: .main)
            if output.availableMetadataObjectTypes.contains(.qr) {
                output.metadataObjectTypes = [.qr]
            }
        }
        session.commitConfiguration()

        let layer = AVCaptureVideoPreviewLayer(session: session)
        layer.videoGravity = .resizeAspectFill
        layer.frame = cameraPreviewView.bounds
        cameraPreviewView.layer.addSublayer(layer)
        previewLayer = layer

        permissionLabel.isHidden = true
        settingsButton.isHidden = true
        DispatchQueue.global(qos: .userInitiated).async {
            if !session.isRunning {
                session.startRunning()
            }
        }
    }

    private func stopSession() {
        previewLayer?.removeFromSuperlayer()
        previewLayer = nil
        let session = captureSession
        captureSession = nil
        DispatchQueue.global(qos: .utility).async {
            if session?.isRunning == true {
                session?.stopRunning()
            }
        }
    }

    private func showCookieDetail() {
        guard let cookieValue = capturedCookie, !cookieValue.isEmpty else { return }
        let detail = CookieDetailTableViewController(style: .plain)
        detail.cookieValue = cookieValue
        detail.isEditable = true
        detail.activeHost = .AC
        navigationController?.pushViewController(detail, animated: true)
    }

    @objc private func openSettingsAction() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }

    @objc func loadFromLibraryAction(_ sender: AnyObject) {
        let picker = UIImagePickerController()
        picker.allowsEditing = false
        picker.sourceType = .photoLibrary
        picker.delegate = self
        present(picker, animated: true)
    }

    private func showInvalidCodeAlert(message: String) {
        guard warningAlertController == nil else { return }
        let alert = UIAlertController(title: "无法识别这个二维码", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "重新扫描", style: .default) { [weak self] _ in
            self?.warningAlertController = nil
            self?.isHandlingCode = false
            self?.setUpScanner()
        })
        warningAlertController = alert
        present(alert, animated: true)
    }
}

extension QRCodeScannerViewController: UIImagePickerControllerDelegate, UINavigationControllerDelegate {
    func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
        var parsedCookie: String?
        if let pickedImage = info[.originalImage] as? UIImage,
           let ciImage = CIImage(image: pickedImage) {
            let parsedResult = performQRCodeDetection(ciImage)
            for result in parsedResult.reversed() {
                if let cookieValue = czzCookieManager.sharedInstance().cookie(from: result), !cookieValue.isEmpty {
                    parsedCookie = cookieValue
                    break
                }
            }
        }
        capturedCookie = parsedCookie
        dismiss(animated: true) { [weak self] in
            if parsedCookie != nil {
                self?.showCookieDetail()
            } else {
                self?.showInvalidCodeAlert(message: "这张图片中没有找到有效的饼干二维码，请换一张试试。")
            }
        }
    }

    func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
        dismiss(animated: true)
    }
}

extension QRCodeScannerViewController: AVCaptureMetadataOutputObjectsDelegate {
    func metadataOutput(_ captureOutput: AVCaptureMetadataOutput,
                        didOutput metadataObjects: [AVMetadataObject],
                        from connection: AVCaptureConnection) {
        guard !isHandlingCode else { return }
        guard let object = metadataObjects.compactMap({ $0 as? AVMetadataMachineReadableCodeObject }).first(where: { $0.type == .qr }),
              let rawString = object.stringValue else { return }
        guard let cookieValue = czzCookieManager.sharedInstance().cookie(from: rawString), !cookieValue.isEmpty else {
            isHandlingCode = true
            stopCurrentSessionRunning()
            showInvalidCodeAlert(message: "内容不是有效的 X岛饼干，请确认二维码来源。")
            return
        }
        isHandlingCode = true
        capturedCookie = cookieValue
        stopCurrentSessionRunning()
        showCookieDetail()
    }

    private func stopCurrentSessionRunning() {
        let session = captureSession
        DispatchQueue.global(qos: .utility).async {
            if session?.isRunning == true {
                session?.stopRunning()
            }
        }
    }
}

extension QRCodeScannerViewController {
    func performQRCodeDetection(_ image: CIImage) -> [String] {
        let detector = CIDetector(ofType: CIDetectorTypeQRCode,
                                 context: nil,
                                 options: [CIDetectorAccuracy: CIDetectorAccuracyHigh])
        let features = detector?.features(in: image) ?? []
        return features.compactMap { ($0 as? CIQRCodeFeature)?.messageString }
    }
}
