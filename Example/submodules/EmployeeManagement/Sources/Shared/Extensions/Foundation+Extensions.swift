//
//  Extensions.swift
//  Modular
//
//  Created by BOARDY on 5/31/21.
//

import Foundation
import UIKit

private class BundleToken {}

extension Bundle {
    static var framework: Bundle {
        #if SWIFT_PACKAGE
            .module
        #else
            Bundle(for: BundleToken.self)
        #endif
    }
}

extension UIImage {
    convenience init?(xcnamed: String) {
        self.init(named: xcnamed, in: .framework, compatibleWith: nil)
    }

    static func from(xcnamed: String) -> UIImage? {
        UIImage(xcnamed: xcnamed)
    }
}

extension NSError {
    static func general(domain: String = "general.custom-error",
                        code: Int = NSURLErrorUnknown,
                        message: String) -> NSError {
        NSError(domain: domain, code: code, userInfo: [NSLocalizedDescriptionKey: message])
    }
}
