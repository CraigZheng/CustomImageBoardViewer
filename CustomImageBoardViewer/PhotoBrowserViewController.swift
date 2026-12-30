//
//  PhotoBrowserViewController.swift
//  CustomImageBoardViewer
//
//  Lightweight replacement for MWPhotoBrowser: swipe between local/remote
//  images with pinch-zoom and a share action.
//

import UIKit

@objc class PhotoBrowserViewController: UIViewController {
    @objc private(set) var currentIndex: Int = 0
    @objc var onActionButton: ((Int) -> Void)?
    @objc var captionTitle: String?
    @objc var captionSubtitle: String?
    @objc var captionDetail: String?

    private let sources: [Any]
    private var pageViewController: UIPageViewController!
    private var hideControlsWorkItem: DispatchWorkItem?
    private var captionCard: UIView!
    private var captionTitleLabel: UILabel!
    private var captionSubtitleLabel: UILabel!
    private var captionDetailLabel: UILabel!
    private var controlsHidden = false
    private var previousNavigationBarTintColor: UIColor?
    private var interactivePopGestureDelegate: PhotoBrowserInteractivePopGestureDelegate?
    private weak var originalInteractivePopGestureDelegate: UIGestureRecognizerDelegate?
    private var configuredPagingPanScrollViews = Set<ObjectIdentifier>()

    @objc init(sources: [Any], startIndex: Int) {
        self.sources = sources
        self.currentIndex = max(0, min(startIndex, max(sources.count - 1, 0)))
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        previousNavigationBarTintColor = navigationController?.navigationBar.tintColor
        view.backgroundColor = .black
        configureNavigationAppearance()

        let actionButton = UIButton(type: .system)
        actionButton.setImage(UIImage(systemName: "square.and.arrow.up"), for: .normal)
        actionButton.tintColor = .white
        actionButton.accessibilityLabel = "分享图片"
        actionButton.accessibilityTraits = .button
        actionButton.addTarget(self, action: #selector(actionTapped), for: .touchUpInside)
        actionButton.frame = CGRect(x: 0, y: 0, width: 44, height: 44)
        navigationItem.rightBarButtonItem = UIBarButtonItem(customView: actionButton)

        pageViewController = UIPageViewController(
            transitionStyle: .scroll,
            navigationOrientation: .horizontal,
            options: [.interPageSpacing: 16]
        )
        pageViewController.dataSource = self
        pageViewController.delegate = self
        addChild(pageViewController)
        pageViewController.view.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(pageViewController.view)
        NSLayoutConstraint.activate([
            pageViewController.view.topAnchor.constraint(equalTo: view.topAnchor),
            pageViewController.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            pageViewController.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            pageViewController.view.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
        pageViewController.didMove(toParent: self)

        buildCaptionCard()

        if let page = page(for: currentIndex) {
            pageViewController.setViewControllers([page], direction: .forward, animated: false)
        }
        configurePagingPanGestureConflicts()
        updateTitle()
        scheduleHideControls()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        configureNavigationAppearance()
        setControlsHidden(controlsHidden, animated: false)
        installInteractivePopGestureDelegate()
        configurePagingPanGestureConflicts()
        if !controlsHidden {
            scheduleHideControls()
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        configurePagingPanGestureConflicts()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        restoreInteractivePopGestureDelegate()
        hideControlsWorkItem?.cancel()
        navigationController?.setNavigationBarHidden(false, animated: false)
        navigationController?.navigationBar.tintColor = previousNavigationBarTintColor ?? CIVPalette.ink()
    }

    @objc func setCurrentPhotoIndex(_ index: Int) {
        guard sources.indices.contains(index) else { return }
        let direction: UIPageViewController.NavigationDirection = index >= currentIndex ? .forward : .reverse
        currentIndex = index
        if let page = page(for: index) {
            pageViewController?.setViewControllers([page], direction: direction, animated: false)
        }
        updateTitle()
    }

    private func page(for index: Int) -> ZoomableImageViewController? {
        guard sources.indices.contains(index) else { return nil }
        let page = ZoomableImageViewController(source: sources[index], index: index)
        page.edgePopGestureRecognizer = navigationController?.interactivePopGestureRecognizer
        page.onSingleTap = { [weak self] in
            self?.toggleControls()
        }
        return page
    }

    private func installInteractivePopGestureDelegate() {
        guard let navigationController = navigationController,
              let gestureRecognizer = navigationController.interactivePopGestureRecognizer else { return }
        if interactivePopGestureDelegate == nil {
            let delegate = PhotoBrowserInteractivePopGestureDelegate()
            delegate.browser = self
            interactivePopGestureDelegate = delegate
        }
        guard let delegate = interactivePopGestureDelegate,
              gestureRecognizer.delegate !== delegate else { return }
        originalInteractivePopGestureDelegate = gestureRecognizer.delegate
        gestureRecognizer.delegate = delegate
    }

    private func restoreInteractivePopGestureDelegate() {
        guard let gestureRecognizer = navigationController?.interactivePopGestureRecognizer,
              let delegate = interactivePopGestureDelegate,
              gestureRecognizer.delegate === delegate else { return }
        gestureRecognizer.delegate = originalInteractivePopGestureDelegate
        originalInteractivePopGestureDelegate = nil
    }

    private func configurePagingPanGestureConflicts() {
        guard let edgeGestureRecognizer = navigationController?.interactivePopGestureRecognizer,
              let pageViewController = pageViewController else { return }
        configurePagingPanGestureConflicts(in: pageViewController.view, edgeGestureRecognizer: edgeGestureRecognizer)
    }

    private func configurePagingPanGestureConflicts(in view: UIView, edgeGestureRecognizer: UIGestureRecognizer) {
        for subview in view.subviews {
            if let scrollView = subview as? UIScrollView,
               !(scrollView.delegate is ZoomableImageViewController) {
                let identifier = ObjectIdentifier(scrollView)
                if configuredPagingPanScrollViews.insert(identifier).inserted {
                    scrollView.panGestureRecognizer.require(toFail: edgeGestureRecognizer)
                }
            }
            configurePagingPanGestureConflicts(in: subview, edgeGestureRecognizer: edgeGestureRecognizer)
        }
    }

    private func updateTitle() {
        guard !sources.isEmpty else {
            title = nil
            return
        }
        title = "\(currentIndex + 1) / \(sources.count)"
        navigationItem.title = title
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
        navigationItem.largeTitleDisplayMode = .never
        navigationController?.navigationBar.prefersLargeTitles = false
        navigationController?.navigationBar.tintColor = .white
    }

    private func buildCaptionCard() {
        captionCard?.removeFromSuperview()
        let card = UIView()
        card.translatesAutoresizingMaskIntoConstraints = false
        card.backgroundColor = UIColor.black.withAlphaComponent(0.58)
        card.layer.cornerRadius = 16
        card.layer.cornerCurve = .continuous
        card.layer.borderWidth = 0.75
        card.layer.borderColor = UIColor.white.withAlphaComponent(0.14).cgColor
        card.isUserInteractionEnabled = false
        view.addSubview(card)
        captionCard = card

        let titleLabel = UILabel()
        titleLabel.font = CIVTypography.secondaryEmphasis()
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.textColor = .white
        titleLabel.numberOfLines = 1
        captionTitleLabel = titleLabel

        let subtitleLabel = UILabel()
        subtitleLabel.font = CIVTypography.caption()
        subtitleLabel.adjustsFontForContentSizeCategory = true
        subtitleLabel.textColor = UIColor.white.withAlphaComponent(0.72)
        subtitleLabel.numberOfLines = 1
        captionSubtitleLabel = subtitleLabel

        let detailLabel = UILabel()
        detailLabel.font = CIVTypography.secondary()
        detailLabel.adjustsFontForContentSizeCategory = true
        detailLabel.textColor = UIColor.white.withAlphaComponent(0.92)
        detailLabel.numberOfLines = 3
        captionDetailLabel = detailLabel

        let stack = UIStackView(arrangedSubviews: [titleLabel, subtitleLabel, detailLabel])
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .vertical
        stack.spacing = 3
        card.addSubview(stack)

        NSLayoutConstraint.activate([
            card.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 16),
            card.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -16),
            card.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -16),
            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 12),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -12)
        ])

        titleLabel.text = captionTitle
        subtitleLabel.text = captionSubtitle
        detailLabel.text = captionDetail
        titleLabel.isHidden = (captionTitle ?? "").isEmpty
        subtitleLabel.isHidden = (captionSubtitle ?? "").isEmpty
        detailLabel.isHidden = (captionDetail ?? "").isEmpty
        card.isHidden = (captionTitle ?? "").isEmpty && (captionSubtitle ?? "").isEmpty && (captionDetail ?? "").isEmpty
    }

    @objc private func actionTapped() {
        onActionButton?(currentIndex)
    }

    private func toggleControls() {
        let shouldHide = !controlsHidden
        setControlsHidden(shouldHide, animated: true)
        if !shouldHide {
            scheduleHideControls()
        } else {
            hideControlsWorkItem?.cancel()
        }
    }

    private func setControlsHidden(_ hidden: Bool, animated: Bool) {
        controlsHidden = hidden
        let reduceMotion = UIAccessibility.isReduceMotionEnabled
        navigationController?.setNavigationBarHidden(hidden, animated: animated && !reduceMotion)
        if captionCard != nil, !captionCard.isHidden || !hidden {
            UIView.animate(withDuration: animated && !reduceMotion ? 0.2 : 0, animations: {
                self.captionCard.alpha = hidden ? 0 : 1
            })
        }
    }

    private func scheduleHideControls() {
        hideControlsWorkItem?.cancel()
        if UIAccessibility.isVoiceOverRunning {
            return
        }
        let work = DispatchWorkItem { [weak self] in
            self?.setControlsHidden(true, animated: true)
        }
        hideControlsWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 4, execute: work)
    }

    @objc func setCaption(title: String?, subtitle: String?, detail: String?) {
        captionTitle = title
        captionSubtitle = subtitle
        captionDetail = detail
        if viewIfLoaded != nil {
            buildCaptionCard()
        }
    }
}

private final class PhotoBrowserInteractivePopGestureDelegate: NSObject, UIGestureRecognizerDelegate {
    weak var browser: PhotoBrowserViewController?

    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        guard let browser = browser,
              let navigationController = browser.navigationController,
              navigationController.viewControllers.count > 1,
              navigationController.topViewController === browser else { return false }
        if navigationController.transitionCoordinator != nil || browser.transitionCoordinator != nil {
            return false
        }
        // SlideNavigationController disables the pop gesture while its side menu
        // is open and re-enables it when the menu closes.
        if !gestureRecognizer.isEnabled { return false }
        if let slide = navigationController as? SlideNavigationController, slide.isMenuOpen() {
            return false
        }
        if navigationController.isBeingPresented || navigationController.isBeingDismissed ||
            browser.isBeingPresented || browser.isBeingDismissed {
            return false
        }
        return true
    }
}

extension PhotoBrowserViewController: UIPageViewControllerDataSource, UIPageViewControllerDelegate {
    func pageViewController(_ pageViewController: UIPageViewController, viewControllerBefore viewController: UIViewController) -> UIViewController? {
        guard let current = viewController as? ZoomableImageViewController else { return nil }
        return page(for: current.index - 1)
    }

    func pageViewController(_ pageViewController: UIPageViewController, viewControllerAfter viewController: UIViewController) -> UIViewController? {
        guard let current = viewController as? ZoomableImageViewController else { return nil }
        return page(for: current.index + 1)
    }

    func pageViewController(_ pageViewController: UIPageViewController, didFinishAnimating finished: Bool, previousViewControllers: [UIViewController], transitionCompleted completed: Bool) {
        guard completed,
              let visible = pageViewController.viewControllers?.first as? ZoomableImageViewController else { return }
        currentIndex = visible.index
        updateTitle()
        scheduleHideControls()
    }
}

private final class ZoomableImageViewController: UIViewController, UIScrollViewDelegate {
    let index: Int
    private let source: Any
    private let scrollView = UIScrollView()
    private let imageView = UIImageView()
    weak var edgePopGestureRecognizer: UIGestureRecognizer?
    private weak var configuredEdgePopGestureRecognizer: UIGestureRecognizer?
    var onSingleTap: (() -> Void)?

    init(source: Any, index: Int) {
        self.source = source
        self.index = index
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black

        scrollView.delegate = self
        scrollView.minimumZoomScale = 1
        scrollView.maximumZoomScale = 4
        scrollView.showsHorizontalScrollIndicator = false
        scrollView.showsVerticalScrollIndicator = false
        configureEdgePopGestureRequirement()
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])

        imageView.contentMode = .scaleAspectFit
        imageView.isUserInteractionEnabled = true
        imageView.isAccessibilityElement = true
        imageView.accessibilityLabel = "图片"
        scrollView.addSubview(imageView)

        let doubleTap = UITapGestureRecognizer(target: self, action: #selector(handleDoubleTap(_:)))
        doubleTap.numberOfTapsRequired = 2
        scrollView.addGestureRecognizer(doubleTap)

        let singleTap = UITapGestureRecognizer(target: self, action: #selector(handleSingleTap))
        singleTap.require(toFail: doubleTap)
        scrollView.addGestureRecognizer(singleTap)

        loadImage()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        configureEdgePopGestureRequirement()
    }

    private func configureEdgePopGestureRequirement() {
        guard let edgePopGestureRecognizer = edgePopGestureRecognizer ?? navigationController?.interactivePopGestureRecognizer,
              configuredEdgePopGestureRecognizer !== edgePopGestureRecognizer else { return }
        scrollView.panGestureRecognizer.require(toFail: edgePopGestureRecognizer)
        configuredEdgePopGestureRecognizer = edgePopGestureRecognizer
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        layoutImage()
    }

    private func loadImage() {
        if let image = source as? UIImage {
            imageView.image = image
            layoutImage()
            return
        }

        let url: URL?
        if let value = source as? URL {
            url = value
        } else if let path = source as? String {
            url = URL(fileURLWithPath: path)
        } else if let path = source as? NSString {
            url = URL(fileURLWithPath: path as String)
        } else {
            url = nil
        }

        guard let url else { return }
        if url.isFileURL {
            imageView.image = UIImage(contentsOfFile: url.path)
            layoutImage()
        } else {
            URLSession.shared.dataTask(with: url) { [weak self] data, _, _ in
                guard let data, let image = UIImage(data: data) else { return }
                DispatchQueue.main.async {
                    self?.imageView.image = image
                    self?.layoutImage()
                }
            }.resume()
        }
    }

    private func layoutImage() {
        guard let image = imageView.image else { return }
        let boundsSize = scrollView.bounds.size
        guard boundsSize.width > 0, boundsSize.height > 0 else { return }

        let widthScale = boundsSize.width / image.size.width
        let heightScale = boundsSize.height / image.size.height
        let minScale = min(widthScale, heightScale)
        let fittedSize = CGSize(width: image.size.width * minScale, height: image.size.height * minScale)
        imageView.frame = CGRect(origin: .zero, size: fittedSize)
        scrollView.contentSize = fittedSize
        scrollView.zoomScale = 1
        centerImage()
    }

    private func centerImage() {
        let boundsSize = scrollView.bounds.size
        var frame = imageView.frame
        frame.origin.x = frame.size.width < boundsSize.width ? (boundsSize.width - frame.size.width) / 2 : 0
        frame.origin.y = frame.size.height < boundsSize.height ? (boundsSize.height - frame.size.height) / 2 : 0
        imageView.frame = frame
    }

    func viewForZooming(in scrollView: UIScrollView) -> UIView? {
        imageView
    }

    func scrollViewDidZoom(_ scrollView: UIScrollView) {
        centerImage()
    }

    @objc private func handleDoubleTap(_ gesture: UITapGestureRecognizer) {
        if scrollView.zoomScale > scrollView.minimumZoomScale {
            scrollView.setZoomScale(scrollView.minimumZoomScale, animated: true)
        } else {
            let point = gesture.location(in: imageView)
            let zoomRect = CGRect(
                x: point.x - 50,
                y: point.y - 50,
                width: 100,
                height: 100
            )
            scrollView.zoom(to: zoomRect, animated: true)
        }
    }

    @objc private func handleSingleTap() {
        onSingleTap?()
    }
}
