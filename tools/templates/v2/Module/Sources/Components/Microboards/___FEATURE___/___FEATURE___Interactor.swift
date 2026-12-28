import ___MODULE___

struct ___FEATURE___Interactor {
    let input: ___FEATURE___Input
    let presenter: ___FEATURE___Presenter

    func didBecomeActive() {
        presenter.present(name: "___FEATURE___")
    }
}
