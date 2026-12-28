import UIKit

final class ___FEATURE___ViewController: UIViewController, ___FEATURE___UserInterface {
    var interactor: ___FEATURE___Interactor!
    weak var actionDelegate: ___FEATURE___ActionDelegate?
    private let button = UIButton(type: .system)

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        button.translatesAutoresizingMaskIntoConstraints = false
        button.addTarget(self, action: #selector(finish), for: .touchUpInside)
        view.addSubview(button)
        NSLayoutConstraint.activate([
            button.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            button.centerYAnchor.constraint(equalTo: view.centerYAnchor)
        ])
        interactor.didBecomeActive()
    }

    func display(title: String) {
        button.setTitle(title, for: .normal)
    }

    @objc private func finish() {
        button.isEnabled = false
        actionDelegate?.close(from: self)
    }
}
