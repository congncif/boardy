import UIKit

private extension Bus {
    /// Chỉ chuyển giá trị khi nguồn phát chính là đối tượng đã đăng ký.
    /// Bus giữ yếu nguồn như khi dùng connect(target:handler:).
    func connect<Source: AnyObject, Value>(
        source: Source,
        handler: @escaping (Source, Value) -> Void
    ) where Input == (source: Source, value: Value) {
        connect(target: source) { target, event in
            guard target === event.source else { return }
            handler(target, event.value)
        }
    }

    /// Trở về context ngay trước nguồn với tối đa một animation. Gửi sự kiện trên main thread.
    /// Bỏ qua yêu cầu lặp trong lúc đóng. Hủy transition cho phép thử lại
    /// trên cùng kết nối và không chuyển giá trị của lần bị hủy.
    /// Nếu nguồn là root cố định của ứng dụng, giữ root và đóng các màn con.
    @preconcurrency @MainActor
    func connectDismissal<Screen: UIViewController, Value>(
        of screen: Screen,
        completion: @escaping (Value) -> Void
    ) where Input == (source: Screen, value: Value) {
        var inFlight = false
        connect(source: screen) { target, value in
            guard !inFlight else { return }
            inFlight = true
            target.boardyDismissContext(animated: true) { completed in
                inFlight = false
                if completed { completion(value) }
            }
        }
    }
}

private extension UIViewController {
    /// Miễn nhiệm màn này cùng các màn phía sau, quay về context ngay trước nó.
    /// Hủy tương tác giữ nguyên màn và không gọi completion.
    /// Nếu màn này là root cố định, chỉ các màn con được miễn nhiệm.
    func dismissContext(animated: Bool = true, completion: (() -> Void)? = nil) {
        boardyDismissContext(animated: animated) { completed in
            if completed { completion?() }
        }
    }

    /// Giữ màn này, đóng toàn bộ context phía sau với tối đa một animation.
    /// Completion chỉ chạy khi về đích, hoặc ngay nếu không có màn con.
    func dismissChildContexts(animated: Bool = true, completion: (() -> Void)? = nil) {
        boardyDismissChildContexts(animated: animated) { completed in
            if completed { completion?() }
        }
    }
}

// Bus cần biết cả kết quả hủy để nhận lại yêu cầu. API public chỉ báo thành công.
private extension UIViewController {
    func boardyDismissContext(animated: Bool, finished: @escaping (Bool) -> Void) {
        if let (navigation, index) = boardyStackPosition {
            if index > 0 {
                let previous = navigation.viewControllers[index - 1]
                previous.boardyDismissChildContexts(animated: animated, finished: finished)
            } else if let presenter = navigation.presentingViewController {
                presenter.boardyCloseModals(animated: animated, finished: finished)
            } else {
                boardyDismissChildContexts(animated: animated, finished: finished)
            }
        } else {
            (presentingViewController ?? self).boardyCloseModals(animated: animated, finished: finished)
        }
    }

    private func boardyDismissChildContexts(animated: Bool, finished: @escaping (Bool) -> Void) {
        guard let (navigation, index) = boardyStackPosition else {
            if presentedViewController != nil {
                boardyCloseModals(animated: animated, finished: finished)
            } else {
                finished(true)
            }
            return
        }

        let destination = navigation.viewControllers[index]
        let presenter = navigation.topViewController?.presentedViewController?.presentingViewController
        guard navigation.topViewController !== destination else {
            if let presenter {
                presenter.boardyCloseModals(animated: animated, finished: finished)
            } else {
                finished(true)
            }
            return
        }

        if let presenter {
            presenter.boardyCloseModals(animated: animated, beforeReveal: {
                navigation.popToViewController(destination, animated: false)
                return navigation.topViewController === destination
            }, finished: finished)
            return
        }

        let animatePop = animated && navigation.viewIfLoaded?.window != nil
        navigation.popToViewController(destination, animated: animatePop)
        if animatePop, let transition = navigation.transitionCoordinator {
            transition.animate(alongsideTransition: nil) { context in
                finished(!context.isCancelled && navigation.topViewController === destination)
            }
        } else {
            finished(navigation.topViewController === destination)
        }
    }

    private func boardyCloseModals(animated: Bool, beforeReveal: (() -> Bool)? = nil,
                                  finished: @escaping (Bool) -> Void) {
        guard beforeReveal != nil || presentedViewController?.presentedViewController != nil else {
            // UIKit cũng gọi closure của dismiss khi người dùng hủy tương tác.
            let outgoing = presentedViewController
            dismiss(animated: animated) {
                finished(outgoing?.presentingViewController == nil)
            }
            return
        }

        // Với nhiều modal fullScreen, dismiss cả chuỗi làm UIKit bắt đầu
        // biến mất trước khi kết thúc xuất hiện trên từng màn trung gian.
        var presenters: [UIViewController] = []
        var top = self
        while let child = top.presentedViewController {
            presenters.append(top)
            top = child
        }

        // Giữ hình cuối trên đúng cửa sổ cho tới khi đích đã sẵn sàng.
        let window = top.viewIfLoaded?.window
        let cover = window?.snapshotView(afterScreenUpdates: false)
        if let window, let cover {
            cover.frame = window.bounds
            cover.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            window.addSubview(cover)
        }

        func closeNext() {
            if let presenter = presenters.popLast() {
                presenter.dismiss(animated: false) {
                    guard presenter.presentedViewController == nil else {
                        cover?.removeFromSuperview()
                        finished(false)
                        return
                    }
                    closeNext()
                }
                return
            }
            let reachedDestination = beforeReveal?() ?? true
            window?.layoutIfNeeded()
            guard animated, let cover else {
                cover?.removeFromSuperview()
                finished(reachedDestination)
                return
            }
            UIView.animate(withDuration: 0.25, animations: {
                cover.alpha = 0
            }, completion: { _ in
                cover.removeFromSuperview()
                finished(reachedDestination)
            })
        }
        closeNext()
    }

    /// Controller nhúng dùng vị trí của controller cha nằm trực tiếp trên stack.
    private var boardyStackPosition: (UINavigationController, Int)? {
        guard let navigation = navigationController else { return nil }
        var candidate: UIViewController? = self
        while let current = candidate, current !== navigation {
            if let index = navigation.viewControllers.firstIndex(where: { $0 === current }) {
                return (navigation, index)
            }
            candidate = current.parent
        }
        return nil
    }
}
