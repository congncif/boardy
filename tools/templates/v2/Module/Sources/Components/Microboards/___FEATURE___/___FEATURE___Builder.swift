import ___MODULE___

struct ___FEATURE___Builder: ___FEATURE___Buildable {
    func build(withDelegate delegate: ___FEATURE___ActionDelegate, input: ___FEATURE___Input) -> ___FEATURE___UserInterface {
        let screen = ___FEATURE___ViewController()
        screen.actionDelegate = delegate
        screen.isModalInPresentation = true
        let presenter = ___FEATURE___Presenter(view: screen)
        screen.interactor = ___FEATURE___Interactor(input: input, presenter: presenter)
        return screen
    }
}
