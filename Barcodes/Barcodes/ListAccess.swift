// Created by thomaah under the Apache License, Version 2.0.

import SwiftUI

/// The UIKit view behind a `List`, for the two things SwiftUI's own modifiers don't do there:
/// hiding every row from VoiceOver, and telling which row is at the top.
final class ListAccess {
    private weak var list: UICollectionView?
    private var scrolling: NSKeyValueObservation?

    /// The row at the top when the list last scrolled. Recorded then, as by the time a change of
    /// layout is announced the list already has its new rows.
    private(set) var topRow = 0

    var isHiddenFromVoiceOver = false {
        didSet { list?.accessibilityElementsHidden = isHiddenFromVoiceOver }
    }

    fileprivate func found(_ list: UICollectionView) {
        list.accessibilityElementsHidden = isHiddenFromVoiceOver
        guard list !== self.list else { return }
        self.list = list
        scrolling = list.observe(\.contentOffset) { [weak self] list, _ in
            MainActor.assumeIsolated { self?.recordTopRow(of: list) }
        }
    }

    private func recordTopRow(of list: UICollectionView) {
        let top = list.contentOffset.y + list.adjustedContentInset.top
        // The second try is for when the gap between two rows is at the top.
        let row = [1, 10].lazy.compactMap {
            list.indexPathForItem(at: CGPoint(x: list.bounds.midX, y: top + $0))?.item
        }.first
        if let row { topRow = row }
    }
}

/// Goes in the background of one row, to find the list it is in.
struct ListFinder: UIViewRepresentable {
    let access: ListAccess

    func makeUIView(context: Context) -> FinderView { FinderView(access: access) }
    func updateUIView(_ view: FinderView, context: Context) {}

    final class FinderView: UIView {
        private let access: ListAccess

        init(access: ListAccess) {
            self.access = access
            super.init(frame: .zero)
            isUserInteractionEnabled = false
        }

        required init?(coder: NSCoder) { fatalError("Not used from a storyboard") }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard window != nil else { return }
            var view = superview
            while let current = view, !(current is UICollectionView) { view = current.superview }
            if let list = view as? UICollectionView { access.found(list) }
        }
    }
}
