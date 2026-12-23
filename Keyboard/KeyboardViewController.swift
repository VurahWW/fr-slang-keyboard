import UIKit

final class KeyboardViewController: UIInputViewController {
    private var azerty = true
    private var shifted = false
    private var symbols = false
    private var busy = false
    private var deleteTimer: Timer?
    private let translateButton = UIButton(type: .system)
    private let rows = UIStackView()

    override func viewDidLoad() {
        super.viewDidLoad()
        overrideUserInterfaceStyle = .dark
        view.backgroundColor = UIColor(white: 0.11, alpha: 1)
        style(translateButton, "FR Slang", color: .systemIndigo)
        translateButton.addAction(UIAction { [weak self] _ in self?.translate() }, for: .touchUpInside)
        rows.axis = .vertical
        rows.spacing = 8
        rows.distribution = .fillEqually
        let root = UIStackView(arrangedSubviews: [translateButton, rows])
        root.axis = .vertical
        root.spacing = 8
        root.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(root)
        let height = view.heightAnchor.constraint(equalToConstant: 270)
        height.priority = UILayoutPriority(999)
        NSLayoutConstraint.activate([
            height,
            translateButton.heightAnchor.constraint(equalToConstant: 38),
            root.topAnchor.constraint(equalTo: view.topAnchor, constant: 6),
            root.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -4),
            root.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 3),
            root.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -3)
        ])
        buildKeys()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        stopDeleting()
    }

    private func style(_ b: UIButton, _ title: String, color: UIColor = UIColor(white: 0.32, alpha: 1)) {
        b.setTitle(title, for: .normal)
        b.setTitleColor(.white, for: .normal)
        b.titleLabel?.font = .systemFont(ofSize: title.count > 1 ? 16 : 22)
        b.backgroundColor = color
        b.layer.cornerRadius = 5
    }

    private func key(_ title: String, width: CGFloat? = nil, action: (() -> Void)? = nil) -> UIButton {
        let b = UIButton(type: .system)
        style(b, title)
        if let width { b.widthAnchor.constraint(equalToConstant: width).isActive = true }
        if let action { b.addAction(UIAction { _ in action() }, for: .touchUpInside) }
        return b
    }

    private func row(_ keys: [UIButton], equal: Bool = false) {
        let stack = UIStackView(arrangedSubviews: keys)
        stack.spacing = 5
        stack.distribution = equal ? .fillEqually : .fill
        rows.addArrangedSubview(stack)
    }

    private func letter(_ c: Character) -> UIButton {
        let s = shifted ? String(c).uppercased() : String(c)
        return key(s) { [weak self] in
            guard let self else { return }
            self.textDocumentProxy.insertText(s)
            if self.shifted { self.shifted = false; self.buildKeys() }
        }
    }

    private func buildKeys() {
        rows.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let layout = symbols ? ["1234567890", "-/:;()€&@\"", ".,?!'’"]
            : azerty ? ["azertyuiop", "qsdfghjklm", "wxcvbn'"]
            : ["qwertyuiop", "asdfghjkl", "zxcvbnm"]
        row(layout[0].map(letter), equal: true)
        row(layout[1].map(letter), equal: true)

        let shift = key(shifted ? "⬆︎" : "⇧", width: 42) { [weak self] in
            self?.shifted.toggle(); self?.buildKeys()
        }
        let delete = key("⌫", width: 42)
        delete.addTarget(self, action: #selector(startDeleting), for: .touchDown)
        delete.addTarget(self, action: #selector(stopDeleting), for: [.touchUpInside, .touchUpOutside, .touchCancel])
        let middle = UIStackView(arrangedSubviews: layout[2].map(letter))
        middle.spacing = 5
        middle.distribution = .fillEqually
        let third = UIStackView(arrangedSubviews: [shift, middle, delete])
        third.spacing = 8
        rows.addArrangedSubview(third)

        let globe = key("🌐", width: 42)
        globe.addTarget(self, action: #selector(nextKeyboard), for: .touchUpInside)
        row([
            key(symbols ? "ABC" : "123", width: 44) { [weak self] in self?.symbols.toggle(); self?.buildKeys() },
            globe,
            key(azerty ? "AZ" : "QW", width: 40) { [weak self] in self?.azerty.toggle(); self?.buildKeys() },
            key("space") { [weak self] in self?.textDocumentProxy.insertText(" ") },
            key("return", width: 72) { [weak self] in self?.textDocumentProxy.insertText("\n") }
        ])
    }

    @objc private func nextKeyboard() { advanceToNextInputMode() }

    @objc private func startDeleting() {
        stopDeleting()
        textDocumentProxy.deleteBackward()
        deleteTimer = Timer.scheduledTimer(withTimeInterval: 0.4, repeats: false) { [weak self] _ in
            self?.deleteTimer = Timer.scheduledTimer(withTimeInterval: 0.09, repeats: true) { [weak self] _ in
                self?.textDocumentProxy.deleteBackward()
            }
        }
    }

    @objc private func stopDeleting() {
        deleteTimer?.invalidate()
        deleteTimer = nil
    }

    private func flash(_ message: String) {
        translateButton.setTitle(message, for: .normal)
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self] in
            self?.translateButton.setTitle("FR Slang", for: .normal)
        }
    }

    private func translate() {
        guard !busy, let original = textDocumentProxy.documentContextBeforeInput,
              !original.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        busy = true
        translateButton.setTitle("Translating…", for: .normal)
        Task { @MainActor in
            defer { busy = false }
            var result: String?
            var problem = "Add a Gemini key"
            if !Translator.apiKey.isEmpty {
                if hasFullAccess {
                    do { result = try await Translator.gemini(original) }
                    catch { problem = "Gemini failed" }
                } else { problem = "Turn on Full Access" }
            }
            guard let french = result ?? Translator.offline(original) else { return flash(problem) }
            // Don't delete anything if the text or cursor moved while waiting.
            guard textDocumentProxy.documentContextBeforeInput == original else { return flash("Text changed, tap again") }
            for _ in 0..<original.count { textDocumentProxy.deleteBackward() }
            textDocumentProxy.insertText(french)
            flash(result == nil ? "Done (offline)" : "Done ✓")
        }
    }
}
