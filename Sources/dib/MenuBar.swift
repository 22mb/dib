import AppKit

private let face: CGPath = {
    func rounded(_ x: ClosedRange<CGFloat>, _ y: ClosedRange<CGFloat>, radius: CGFloat) -> CGPath {
        let rect = CGRect(
            x: x.lowerBound, y: y.lowerBound,
            width: x.upperBound - x.lowerBound, height: y.upperBound - y.lowerBound)
        return CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
    }
    func halfClosedEye(centerX: CGFloat) -> CGPath {
        let eyeball = CGPath(ellipseIn: CGRect(x: centerX - 1.5, y: 6.3, width: 3, height: 4.1), transform: nil)
        let belowEyelid = CGPath(rect: CGRect(x: 0, y: 7.5, width: 18, height: 18), transform: nil)
        return eyeball.intersection(belowEyelid)
    }
    let gapAroundBand = rounded(0...18, 5...12.5, radius: 3)
    let head = rounded(2.5...15.5, 1...17, radius: 6.5).subtracting(gapAroundBand)
    let band = rounded(0.5...17.5, 6...11.5, radius: 2.5)
        .subtracting(halfClosedEye(centerX: 8.6))
        .subtracting(halfClosedEye(centerX: 13.2))
    return head.union(band)
}()

private func faceImage() -> NSImage {
    let image = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { _ in
        NSBezierPath(cgPath: face).fill()
        return true
    }
    image.isTemplate = true
    return image
}

final class MenuBar: NSObject, NSApplicationDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let switcher: Switcher
    private let menu: MicrophoneMenu

    init(switcher: Switcher) {
        self.switcher = switcher
        menu = MicrophoneMenu(switcher: switcher)
        super.init()
        item.behavior = .terminationOnRemoval
        item.isVisible = true  // macOS remembers a removal even after the next launch
        item.menu = menu.menu
        item.button?.image = faceImage()
    }

    func refresh() {
        let status = switcher.status
        guard status != item.button?.toolTip else { return }
        item.button?.toolTip = status
        item.button?.setAccessibilityLabel("dib: \(status)")
        item.button?.setAccessibilityHelp("")
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        item.button?.performClick(nil)
        giveFocusBack()
        return false
    }
}

func giveFocusBack() { NSApplication.shared.hide(nil) }
