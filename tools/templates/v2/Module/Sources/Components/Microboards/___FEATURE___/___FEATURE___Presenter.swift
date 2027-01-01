struct ___FEATURE___Presenter {
    weak var view: ___FEATURE___ViewController?

    func present(name: String) {
        view?.display(title: name + " · Continue")
    }
}
