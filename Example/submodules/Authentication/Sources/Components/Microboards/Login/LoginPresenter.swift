//
//  LoginPresenter.swift
//  AuthenticationPlugins
//
//  Created by NGUYEN CHI CONG on 28/6/24.
//  Compatible with Boardy 1.54 or later
//

import Authentication

protocol LoginViewable: AnyObject {
    func displaySuccess(_ user: LoginOutput)
}

final class LoginPresenter: LoginPresentable {
    weak var view: LoginViewable!

    func presentSuccess(_ user: LoginOutput) {
        view?.displaySuccess(user)
    }
}

// MARK: - Private methods

private extension LoginPresenter {}

// MARK: - View Model
