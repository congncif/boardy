import ___MODULE___
import UIKit

protocol ___FEATURE___ActionDelegate: AnyObject {
    func close(from source: ___FEATURE___UserInterface)
}

protocol ___FEATURE___UserInterface: UIViewController {}

protocol ___FEATURE___Buildable {
    func build(withDelegate delegate: ___FEATURE___ActionDelegate, input: ___FEATURE___Input) -> ___FEATURE___UserInterface
}
