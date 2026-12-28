@_spi(BoardPortDeclaration) import Boardy
import UIKit

enum HomeIO: BoardIO {
    enum Input {
        case ready
        case finished
    }
}

extension BoardID {
    static let home: BoardID = "starter.home"
}

extension BoardPort where IO == HomeIO {
    static var home: BoardPort<HomeIO> { .init(.home) }
}

final class HomeBoard: Board, TypedBoard {
    typealias IO = HomeIO

    func activate(with input: IO.Input) {
        let screen = HomeViewController()
        screen.state = input
        screen.delegate = self
        navigationController.setViewControllers([screen], animated: false)
    }
}

private protocol HomeDelegate: AnyObject {
    func start()
}

extension HomeBoard: HomeDelegate {
    func start() {
        sendOutput(())
    }
}

private final class HomeViewController: UIViewController {
    weak var delegate: HomeDelegate?
    var state: HomeIO.Input = .ready

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        let button = UIButton(type: .system)
        button.setTitle(state == .ready ? "Start" : "Done", for: .normal)
        button.translatesAutoresizingMaskIntoConstraints = false
        button.addAction(UIAction { [weak self] _ in
            self?.delegate?.start()
        }, for: .touchUpInside)
        view.addSubview(button)
        NSLayoutConstraint.activate([
            button.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            button.centerYAnchor.constraint(equalTo: view.centerYAnchor)
        ])
    }
}
