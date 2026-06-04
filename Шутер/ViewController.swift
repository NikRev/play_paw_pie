//
//  ViewController.swift
//  Шутер
//

import UIKit
import SceneKit

final class ViewController: UIViewController, SCNSceneRendererDelegate {

    private var scnView: SCNView!
    private let world = GameWorld3D()

    private var overlayView: UIView!
    private var hudView: UIView!
    private var pauseOverlay: UIVisualEffectView!
    private var startOverlay: UIView!
    private var startGradientLayer: CAGradientLayer?

    private var lastRenderTime: TimeInterval = 0

    private let joystickPan = UIPanGestureRecognizer()
    private let lookPan = UIPanGestureRecognizer()

    private lazy var titleLabel: UILabel = makeLabel(fontSize: 28, weight: .black, color: .white)
    private lazy var statusLabel: UILabel = makeLabel(fontSize: 14, weight: .medium, color: UIColor(white: 1, alpha: 0.8))
    private lazy var killsValueLabel: UILabel = makeLabel(fontSize: 26, weight: .black, color: UIColor(red: 0.99, green: 0.9, blue: 0.67, alpha: 1))
    private lazy var enemiesValueLabel: UILabel = makeLabel(fontSize: 22, weight: .bold, color: .white)
    private lazy var ammoLabel: UILabel = makeLabel(fontSize: 18, weight: .bold, color: UIColor(red: 0.92, green: 0.9, blue: 0.82, alpha: 1))

    private let healthProgressView: UIProgressView = {
        let p = UIProgressView(progressViewStyle: .bar)
        p.progressTintColor = UIColor(red: 0.32, green: 0.82, blue: 0.48, alpha: 1)
        p.trackTintColor = UIColor(white: 0.14, alpha: 0.55)
        p.layer.cornerRadius = 3
        p.clipsToBounds = true
        p.transform = CGAffineTransform(scaleX: 1, y: 1.6)
        return p
    }()

    private lazy var pauseButton: UIButton = makeCapsuleButton(title: "Пауза", background: UIColor(white: 0.08, alpha: 0.48))
    private lazy var fireButton: UIButton = makeCapsuleButton(title: "Огонь", background: UIColor(red: 0.82, green: 0.27, blue: 0.20, alpha: 0.96))
    private lazy var reloadButton: UIButton = makeCapsuleButton(title: "Патроны", background: UIColor(white: 0.1, alpha: 0.42))
    private lazy var primaryPlayButton: UIButton = makePrimaryButton(title: "Играть")
    private lazy var startSecondaryButton: UIButton = makeSecondaryButton(title: "Тренировочный матч")
    private lazy var resumeButton: UIButton = makePrimaryButton(title: "Продолжить")
    private lazy var restartButton: UIButton = makeSecondaryButton(title: "Рестарт матча")
    private lazy var menuButton: UIButton = makeSecondaryButton(title: "В меню")

    private lazy var joystickPad: UIView = makePad(alpha: 0.11)
    private lazy var joystickKnob: UIView = {
        let view = UIView(frame: CGRect(x: 0, y: 0, width: 54, height: 54))
        view.backgroundColor = UIColor(red: 0.98, green: 0.93, blue: 0.78, alpha: 0.74)
        view.layer.cornerRadius = 27
        view.layer.borderWidth = 1
        view.layer.borderColor = UIColor(white: 1, alpha: 0.4).cgColor
        return view
    }()

    private lazy var lookPad: UIView = {
        let view = UIView(frame: .zero)
        view.backgroundColor = .clear
        view.isUserInteractionEnabled = true
        return view
    }()

    private lazy var crosshairView: UIView = {
        let view = UIView(frame: CGRect(x: 0, y: 0, width: 44, height: 44))
        view.isUserInteractionEnabled = false

        let vertical = UIView(frame: CGRect(x: 21, y: 10, width: 2, height: 24))
        vertical.backgroundColor = UIColor(red: 0.99, green: 0.93, blue: 0.74, alpha: 0.95)
        vertical.layer.cornerRadius = 1
        view.addSubview(vertical)

        let horizontal = UIView(frame: CGRect(x: 10, y: 21, width: 24, height: 2))
        horizontal.backgroundColor = UIColor(red: 0.99, green: 0.93, blue: 0.74, alpha: 0.95)
        horizontal.layer.cornerRadius = 1
        view.addSubview(horizontal)

        return view
    }()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black

        let scnView = SCNView(frame: view.bounds)
        scnView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        scnView.scene = world.scene
        scnView.delegate = self
        scnView.antialiasingMode = .multisampling4X
        scnView.preferredFramesPerSecond = 60
        scnView.isPlaying = true
        scnView.backgroundColor = UIColor(red: 0.18, green: 0.25, blue: 0.29, alpha: 1)
        #if DEBUG
        scnView.showsStatistics = true
        #endif
        view.addSubview(scnView)
        self.scnView = scnView

        setupOverlay()
        setupStartOverlay()
        setupPauseOverlay()
        setGameRunning(false, reset: false)
        updateHUD()
        resetGameInput()
    }

    private func setupOverlay() {
        overlayView = UIView(frame: view.bounds)
        overlayView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        overlayView.backgroundColor = .clear
        overlayView.isUserInteractionEnabled = true
        view.addSubview(overlayView)

        hudView = UIView(frame: overlayView.bounds)
        hudView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        hudView.backgroundColor = .clear
        overlayView.addSubview(hudView)

        let titleStack = UIStackView(arrangedSubviews: [titleLabel, statusLabel])
        titleStack.axis = .vertical
        titleStack.spacing = 4
        hudView.addSubview(titleStack)

        let statsCard = makeGlassCard()
        hudView.addSubview(statsCard)

        let killsTitle = makeLabel(fontSize: 11, weight: .semibold, color: UIColor(white: 1, alpha: 0.62))
        killsTitle.text = "Устранения"
        let enemiesTitle = makeLabel(fontSize: 11, weight: .semibold, color: UIColor(white: 1, alpha: 0.62))
        enemiesTitle.text = "Осталось"
        let ammoTitle = makeLabel(fontSize: 11, weight: .semibold, color: UIColor(white: 1, alpha: 0.62))
        ammoTitle.text = "Патроны"

        let healthTitle = makeLabel(fontSize: 11, weight: .semibold, color: UIColor(white: 1, alpha: 0.62))
        healthTitle.text = "Здоровье"
        let healthStack = UIStackView(arrangedSubviews: [healthTitle, healthProgressView])
        healthStack.axis = .vertical
        healthStack.spacing = 6

        let killsStack = UIStackView(arrangedSubviews: [killsTitle, killsValueLabel])
        killsStack.axis = .vertical
        killsStack.spacing = 4
        let enemiesStack = UIStackView(arrangedSubviews: [enemiesTitle, enemiesValueLabel])
        enemiesStack.axis = .vertical
        enemiesStack.spacing = 4
        let ammoStack = UIStackView(arrangedSubviews: [ammoTitle, ammoLabel])
        ammoStack.axis = .vertical
        ammoStack.spacing = 4

        let statsStack = UIStackView(arrangedSubviews: [killsStack, enemiesStack, ammoStack])
        statsStack.axis = .horizontal
        statsStack.alignment = .top
        statsStack.distribution = .fillEqually
        statsStack.frame = CGRect(x: 18, y: 36, width: 174, height: 72)
        statsCard.addSubview(statsStack)
        statsCard.addSubview(healthStack)
        healthStack.frame = CGRect(x: 18, y: 10, width: 174, height: 36)

        hudView.addSubview(crosshairView)
        hudView.addSubview(joystickPad)
        joystickPad.addSubview(joystickKnob)
        hudView.addSubview(fireButton)
        hudView.addSubview(reloadButton)
        hudView.addSubview(pauseButton)
        hudView.addSubview(lookPad)

        titleStack.frame = CGRect(x: 20, y: 16 + view.safeAreaInsets.top, width: 210, height: 72)
        statsCard.frame = CGRect(x: 20, y: 92 + view.safeAreaInsets.top, width: 210, height: 132)

        reloadButton.addTarget(self, action: #selector(reloadTapped), for: .touchUpInside)

        pauseButton.addTarget(self, action: #selector(pauseTapped), for: .touchUpInside)
        fireButton.addTarget(self, action: #selector(fireTapped), for: .touchDown)

        joystickPan.addTarget(self, action: #selector(onJoystickPan(_:)))
        joystickPad.addGestureRecognizer(joystickPan)

        lookPan.addTarget(self, action: #selector(onLookPan(_:)))
        lookPad.addGestureRecognizer(lookPan)
    }

    private func setupStartOverlay() {
        startOverlay = UIView(frame: view.bounds)
        startOverlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        startOverlay.backgroundColor = UIColor(red: 0.08, green: 0.11, blue: 0.13, alpha: 0.42)
        view.addSubview(startOverlay)

        let gradient = CAGradientLayer()
        gradient.colors = [
            UIColor(red: 0.12, green: 0.10, blue: 0.08, alpha: 0.85).cgColor,
            UIColor(red: 0.13, green: 0.18, blue: 0.20, alpha: 0.78).cgColor,
            UIColor(red: 0.33, green: 0.25, blue: 0.17, alpha: 0.75).cgColor
        ]
        gradient.frame = startOverlay.bounds
        startOverlay.layer.addSublayer(gradient)
        startGradientLayer = gradient

        let panel = makeGlassCard()
        panel.frame = CGRect(x: 24, y: 120, width: view.bounds.width - 48, height: 320)
        panel.autoresizingMask = [.flexibleWidth, .flexibleTopMargin, .flexibleBottomMargin]
        startOverlay.addSubview(panel)

        let eyebrow = makeLabel(fontSize: 12, weight: .bold, color: UIColor(red: 0.99, green: 0.88, blue: 0.63, alpha: 1))
        eyebrow.text = "BATTLE ROYALE PROTOTYPE"
        let title = makeLabel(fontSize: 34, weight: .black, color: .white)
        title.numberOfLines = 2
        title.text = "Шутер в духе PUBG"
        let subtitle = makeLabel(fontSize: 15, weight: .regular, color: UIColor(white: 1, alpha: 0.76))
        subtitle.numberOfLines = 0
        subtitle.text = "Третье лицо, мобильное управление, похожие на людей бойцы, укрытия и быстрый матч на маленькой карте."

        let feature1 = makeFeatureLabel("• Человеческие силуэты и экипировка")
        let feature2 = makeFeatureLabel("• Карта с домами, дорогой и укрытиями")
        let feature3 = makeFeatureLabel("• Пауза, HUD и быстрый рестарт")

        panel.addSubview(eyebrow)
        panel.addSubview(title)
        panel.addSubview(subtitle)
        panel.addSubview(feature1)
        panel.addSubview(feature2)
        panel.addSubview(feature3)
        panel.addSubview(primaryPlayButton)
        panel.addSubview(startSecondaryButton)

        eyebrow.frame = CGRect(x: 20, y: 20, width: panel.bounds.width - 40, height: 18)
        title.frame = CGRect(x: 20, y: 48, width: panel.bounds.width - 40, height: 90)
        subtitle.frame = CGRect(x: 20, y: 136, width: panel.bounds.width - 40, height: 64)
        feature1.frame = CGRect(x: 20, y: 208, width: panel.bounds.width - 40, height: 20)
        feature2.frame = CGRect(x: 20, y: 232, width: panel.bounds.width - 40, height: 20)
        feature3.frame = CGRect(x: 20, y: 256, width: panel.bounds.width - 40, height: 20)
        primaryPlayButton.frame = CGRect(x: 20, y: panel.bounds.height - 68, width: panel.bounds.width - 40, height: 48)
        startSecondaryButton.frame = CGRect(x: 20, y: panel.bounds.height - 124, width: panel.bounds.width - 40, height: 44)

        primaryPlayButton.addTarget(self, action: #selector(startGameTapped), for: .touchUpInside)
        startSecondaryButton.addTarget(self, action: #selector(startGameTapped), for: .touchUpInside)
    }

    private func setupPauseOverlay() {
        pauseOverlay = UIVisualEffectView(effect: UIBlurEffect(style: .systemUltraThinMaterialDark))
        pauseOverlay.frame = view.bounds
        pauseOverlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        pauseOverlay.isHidden = true
        view.addSubview(pauseOverlay)

        let dim = UIView(frame: pauseOverlay.bounds)
        dim.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        dim.backgroundColor = UIColor(red: 0.06, green: 0.08, blue: 0.10, alpha: 0.32)
        pauseOverlay.contentView.addSubview(dim)

        let panel = makeGlassCard()
        panel.frame = CGRect(x: 28, y: 150, width: view.bounds.width - 56, height: 250)
        panel.autoresizingMask = [.flexibleWidth, .flexibleTopMargin, .flexibleBottomMargin]
        pauseOverlay.contentView.addSubview(panel)

        let title = makeLabel(fontSize: 30, weight: .black, color: .white)
        title.text = "Пауза"
        let subtitle = makeLabel(fontSize: 14, weight: .medium, color: UIColor(white: 1, alpha: 0.74))
        subtitle.numberOfLines = 0
        subtitle.text = "Можно продолжить матч, перезапустить его или вернуться в главное меню."

        panel.addSubview(title)
        panel.addSubview(subtitle)
        panel.addSubview(resumeButton)
        panel.addSubview(restartButton)
        panel.addSubview(menuButton)

        title.frame = CGRect(x: 20, y: 20, width: panel.bounds.width - 40, height: 34)
        subtitle.frame = CGRect(x: 20, y: 58, width: panel.bounds.width - 40, height: 46)
        resumeButton.frame = CGRect(x: 20, y: 124, width: panel.bounds.width - 40, height: 48)
        restartButton.frame = CGRect(x: 20, y: 180, width: panel.bounds.width - 40, height: 44)
        menuButton.frame = CGRect(x: 20, y: panel.bounds.height - 44, width: panel.bounds.width - 40, height: 32)

        resumeButton.addTarget(self, action: #selector(resumeTapped), for: .touchUpInside)
        restartButton.addTarget(self, action: #selector(restartTapped), for: .touchUpInside)
        menuButton.addTarget(self, action: #selector(menuTapped), for: .touchUpInside)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        startGradientLayer?.frame = startOverlay.bounds
        layoutOverlay()
    }

    private func layoutOverlay() {
        let width = view.bounds.width
        let height = view.bounds.height
        let safeTop = view.safeAreaInsets.top
        let safeBottom = view.safeAreaInsets.bottom

        if let titleStack = hudView.subviews.first(where: { $0 is UIStackView }) {
            titleStack.frame = CGRect(x: 20, y: 16 + safeTop, width: min(230, width - 140), height: 72)
        }
        if let statsCard = hudView.subviews.first(where: { $0 !== lookPad && $0 !== joystickPad && $0 !== fireButton && $0 !== reloadButton && $0 !== pauseButton && $0 !== crosshairView && !($0 is UIStackView) }) {
            statsCard.frame = CGRect(x: 20, y: 92 + safeTop, width: 210, height: 132)
        }

        crosshairView.center = CGPoint(x: width * 0.5, y: height * 0.46)
        let joySize: CGFloat = 152
        joystickPad.frame = CGRect(x: 20, y: height - joySize - safeBottom - 20, width: joySize, height: joySize)
        joystickKnob.center = CGPoint(x: joySize / 2, y: joySize / 2)

        fireButton.frame = CGRect(x: width - 144, y: height - 86 - safeBottom, width: 124, height: 58)
        reloadButton.frame = CGRect(x: width - 144, y: height - 152 - safeBottom, width: 124, height: 48)
        pauseButton.frame = CGRect(x: width - 118, y: 20 + safeTop, width: 98, height: 42)
        lookPad.frame = CGRect(x: width * 0.34, y: 0, width: width * 0.66, height: height)
    }

    @objc private func startGameTapped() {
        startOverlay.isHidden = true
        setGameRunning(true, reset: true)
        resetGameInput()
    }

    @objc private func pauseTapped() {
        setGameRunning(false, reset: false)
        pauseOverlay.isHidden = false
        resetGameInput()
    }

    @objc private func resumeTapped() {
        pauseOverlay.isHidden = true
        setGameRunning(true, reset: false)
    }

    @objc private func restartTapped() {
        pauseOverlay.isHidden = true
        setGameRunning(true, reset: true)
    }

    @objc private func menuTapped() {
        pauseOverlay.isHidden = true
        startOverlay.isHidden = false
        setGameRunning(false, reset: false)
        resetGameInput()
    }

    private func setGameRunning(_ running: Bool, reset: Bool) {
        if reset {
            world.startMatch()
        }
        world.setPaused(!running)
        scnView.isPlaying = true
        scnView.rendersContinuously = running
        hudView.alpha = running ? 1 : 0.92
        if !running {
            resetGameInput()
        }
        updateHUD()
    }

    private func resetGameInput() {
        world.moveInput = .zero
        world.lookDeltaYaw = 0
        let center = CGPoint(x: joystickPad.bounds.midX, y: joystickPad.bounds.midY)
        joystickKnob.center = center
        joystickPan.setTranslation(.zero, in: joystickPad)
        lookPan.setTranslation(.zero, in: lookPad)
    }

    @objc private func onJoystickPan(_ gesture: UIPanGestureRecognizer) {
        let maxRadius: CGFloat = 54
        let translation = gesture.translation(in: joystickPad)
        let dx = max(-maxRadius, min(maxRadius, translation.x))
        let dy = max(-maxRadius, min(maxRadius, -translation.y))
        world.moveInput = SIMD2(Float(dx / maxRadius), Float(dy / maxRadius))
        let center = CGPoint(x: joystickPad.bounds.midX, y: joystickPad.bounds.midY)
        joystickKnob.center = CGPoint(x: center.x + dx * 0.82, y: center.y + dy * 0.82)

        if gesture.state == .ended || gesture.state == .cancelled {
            world.moveInput = .zero
            joystickKnob.center = center
            gesture.setTranslation(.zero, in: joystickPad)
        }
    }

    @objc private func onLookPan(_ gesture: UIPanGestureRecognizer) {
        let translation = gesture.translation(in: lookPad)
        gesture.setTranslation(.zero, in: lookPad)
        world.lookDeltaYaw += Float(translation.x) * 0.006
    }

    @objc private func fireTapped() {
        _ = world.tryFire(atTime: CACurrentMediaTime())
        updateHUD()
        if world.matchEndState == .victory {
            pauseOverlay.isHidden = false
            resetGameInput()
        }
    }

    @objc private func reloadTapped() {
        world.tryReload(atTime: CACurrentMediaTime())
        updateHUD()
    }

    func renderer(_ renderer: SCNSceneRenderer, updateAtTime time: TimeInterval) {
        let dt: Float
        if lastRenderTime == 0 {
            dt = 1.0 / 60.0
        } else {
            dt = Float(time - lastRenderTime)
        }
        lastRenderTime = time
        world.update(atTime: time, deltaTime: dt)
        DispatchQueue.main.async { [weak self] in
            self?.updateHUD()
        }
    }

    private func updateHUD() {
        titleLabel.text = "Площадка Мираж"
        statusLabel.text = world.matchStatusText
        killsValueLabel.text = "\(world.score)"
        enemiesValueLabel.text = "\(world.remainingTargets)"
        ammoLabel.text = world.ammoDisplayString
        healthProgressView.progress = Float(world.playerHealthFraction)
        if var cfg = reloadButton.configuration {
            cfg.title = world.isReloadingWeapon ? "Зарядка…" : "Патроны"
            reloadButton.configuration = cfg
        }
        if world.matchEndState == .defeat {
            pauseOverlay.isHidden = false
            resetGameInput()
        }
    }

    private func makeLabel(fontSize: CGFloat, weight: UIFont.Weight, color: UIColor) -> UILabel {
        let label = UILabel()
        label.font = .systemFont(ofSize: fontSize, weight: weight)
        label.textColor = color
        return label
    }

    private func makeFeatureLabel(_ text: String) -> UILabel {
        let label = makeLabel(fontSize: 13, weight: .medium, color: UIColor(white: 1, alpha: 0.86))
        label.text = text
        return label
    }

    private func makePad(alpha: CGFloat) -> UIView {
        let view = UIView(frame: .zero)
        view.backgroundColor = UIColor(white: 0.09, alpha: alpha)
        view.layer.cornerRadius = 76
        view.layer.borderWidth = 1
        view.layer.borderColor = UIColor(white: 1, alpha: 0.18).cgColor
        return view
    }

    private func makeGlassCard() -> UIView {
        let view = UIView(frame: .zero)
        view.backgroundColor = UIColor(white: 0.08, alpha: 0.34)
        view.layer.cornerRadius = 22
        view.layer.borderWidth = 1
        view.layer.borderColor = UIColor(white: 1, alpha: 0.12).cgColor
        return view
    }

    private func makeCapsuleButton(title: String, background: UIColor) -> UIButton {
        let button = UIButton(type: .system)
        var config = UIButton.Configuration.filled()
        config.title = title
        config.baseForegroundColor = .white
        config.baseBackgroundColor = background
        config.cornerStyle = .capsule
        config.contentInsets = NSDirectionalEdgeInsets(top: 14, leading: 20, bottom: 14, trailing: 20)
        button.configuration = config
        return button
    }

    private func makePrimaryButton(title: String) -> UIButton {
        let button = UIButton(type: .system)
        var config = UIButton.Configuration.filled()
        config.title = title
        config.baseBackgroundColor = UIColor(red: 0.95, green: 0.58, blue: 0.24, alpha: 1)
        config.baseForegroundColor = UIColor(red: 0.16, green: 0.10, blue: 0.05, alpha: 1)
        config.cornerStyle = .large
        config.contentInsets = NSDirectionalEdgeInsets(top: 14, leading: 24, bottom: 14, trailing: 24)
        button.configuration = config
        return button
    }

    private func makeSecondaryButton(title: String) -> UIButton {
        let button = UIButton(type: .system)
        var config = UIButton.Configuration.tinted()
        config.title = title
        config.baseBackgroundColor = UIColor(white: 1, alpha: 0.08)
        config.baseForegroundColor = .white
        config.cornerStyle = .large
        config.contentInsets = NSDirectionalEdgeInsets(top: 12, leading: 20, bottom: 12, trailing: 20)
        button.configuration = config
        return button
    }

    override var prefersStatusBarHidden: Bool { true }
}
