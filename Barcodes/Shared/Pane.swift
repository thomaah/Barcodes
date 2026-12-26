// Created by thomaah under the Apache License, Version 2.0.

import SwiftUI

/// Which of the designs to use. Chosen from the size class and the window's shape, never the device.
enum ScreenStyle {
    /// Every iPhone but the Duo.
    case phone
    /// Compact width with the camera, time and battery down one side: the Duo's outer display.
    case outer
    /// Regular width, taller than wide: the inner display held upright, folding across the middle.
    case upright
    /// Regular width, wider than tall: the inner display on its side, folding down the middle.
    case landscape

    /// - Parameters:
    ///   - size: The whole window, including its safe areas.
    ///   - hasSideInset: Whether the system keeps something at the left or right edge.
    init(isRegularWidth: Bool, size: CGSize, hasSideInset: Bool) {
        if isRegularWidth {
            self = size.width > size.height ? .landscape : .upright
        } else {
            self = hasSideInset ? .outer : .phone
        }
    }

    /// The gap from the edge of the display.
    var margin: CGFloat {
        switch self {
        case .phone: 16
        case .outer: 20
        case .upright: 32
        case .landscape: 24
        }
    }

    var nameHeight: CGFloat { self == .upright ? 72 : 64 }

    var keyHeight: CGFloat {
        switch self {
        case .phone, .outer: 60
        case .upright: 72
        case .landscape: 52
        }
    }

    var barHeight: CGFloat {
        switch self {
        case .phone: 100
        case .outer: 86
        case .upright: 150
        case .landscape: 84
        }
    }

    /// The width of the narrowest bar to aim for, in points. It is reduced if the space is too narrow.
    var barWidth: CGFloat {
        switch self {
        case .phone, .outer: 3
        case .upright: 4.6
        case .landscape: 3.5
        }
    }
}

/// The space one screen's content is laid out in: the whole window, or one side of the fold.
struct Pane: Equatable {
    var style = ScreenStyle.phone
    /// Margins to add inside the safe area.
    var insets = EdgeInsets(top: 0, leading: 16, bottom: 16, trailing: 16)
    /// A band running across the pane to keep clear, as global Y positions.
    var fold: ClosedRange<CGFloat>?
}

extension EnvironmentValues {
    @Entry var pane = Pane()
}

/// The window's size, safe areas and fold.
struct ScreenGeometry: Equatable {
    /// The gap kept clear around the fold, even when the system reserves less.
    static let foldGap: CGFloat = 40

    let style: ScreenStyle
    /// The size inside the safe area.
    let size: CGSize
    let safeArea: EdgeInsets
    /// The fold, or the middle of the window if none is reported, relative to the safe area.
    /// Runs along x in landscape and along y upright.
    let fold: ClosedRange<CGFloat>

    /// - Parameter division: The fold reported by the system, relative to the safe area.
    init(isRegularWidth: Bool, size: CGSize, safeArea: EdgeInsets, division: CGRect? = nil) {
        let window = CGSize(
            width: size.width + safeArea.leading + safeArea.trailing,
            // The bottom inset includes any keyboard, so opening one doesn't change the shape.
            height: size.height + safeArea.top + safeArea.bottom)
        style = ScreenStyle(
            isRegularWidth: isRegularWidth, size: window,
            hasSideInset: safeArea.leading > 0 || safeArea.trailing > 0)
        self.size = size
        self.safeArea = safeArea

        var middle = style == .landscape
            ? window.width / 2 - safeArea.leading : window.height / 2 - safeArea.top
        var width: CGFloat = 0
        if let division, (division.height > division.width) == (style == .landscape) {
            middle = style == .landscape ? division.midX : division.midY
            width = style == .landscape ? division.width : division.height
        }
        let half = max(width, Self.foldGap) / 2
        fold = (middle - half)...(middle + half)
    }

    /// Everything in one column. `top` is the global Y position of the safe area.
    func fullPane(top: CGFloat) -> Pane {
        guard style != .phone else { return Pane() }
        return Pane(
            style: style, insets: margins,
            fold: style == .upright ? (fold.lowerBound + top)...(fold.upperBound + top) : nil)
    }

    /// Left of the fold, for a view that ends at the middle of it.
    var leadingPane: Pane {
        var insets = margins
        insets.trailing = foldMargin
        return Pane(style: style, insets: insets)
    }

    /// Right of the fold, for a view that starts at the middle of it.
    var trailingPane: Pane {
        var insets = margins
        insets.leading = foldMargin
        return Pane(style: style, insets: insets)
    }

    var foldMiddle: CGFloat { (fold.lowerBound + fold.upperBound) / 2 }
    private var foldMargin: CGFloat { (fold.upperBound - fold.lowerBound) / 2 }

    /// Margins are measured from the edge of the display, so a safe area counts towards them.
    private var margins: EdgeInsets {
        let top = style == .outer ? 16 : style.margin
        return EdgeInsets(
            top: max(0, top - safeArea.top), leading: max(0, style.margin - safeArea.leading),
            bottom: max(0, style.margin - safeArea.bottom), trailing: max(0, style.margin - safeArea.trailing))
    }
}

/// Measures the window and the fold for its content.
struct ScreenReader<Content: View>: View {
    @ViewBuilder let content: (ScreenGeometry, _ fullPane: Pane) -> Content
    @Environment(\.horizontalSizeClass) private var widthClass

    var body: some View {
        GeometryReader { proxy in
            let screen = ScreenGeometry(
                isRegularWidth: widthClass == .regular, size: proxy.size,
                safeArea: proxy.safeAreaInsets, division: division(in: proxy))
            content(screen, screen.fullPane(top: proxy.frame(in: .global).minY))
        }
    }

    /// Includes a fold that is lying flat, so nothing moves as the phone starts to close.
    private func division(in proxy: GeometryProxy) -> CGRect? {
        guard #available(iOS 27.1, *) else { return nil }
        return proxy.reservedRegions(kind: .division, options: .includeInactive).first?.frame
    }
}
