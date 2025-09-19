import Foundation
import PlaySDK
import SwiftUI
import UIKit

extension UIK.Pages {
    public class VisionDetailView: UIKitBaseViewController<VisionDetailView.AvailProps, VisionDetailView> {
        override public var variables: AvailProps? { _variables }
        private var _variables: AvailProps = .init()

        override public var keyPathToPlayId: [AnyHashable: String] {
            get { _keyPathToPlayId }
            set { _keyPathToPlayId = newValue }
        }
        private var _keyPathToPlayId: [AnyHashable: String] = [:]

        public convenience init() {
            self.init(nibName: nil, bundle: nil)
        }

        public override init(nibName nibNameOrNil: String?, bundle nibBundleOrNil: Bundle?) {
            super.init(nibName: nil, bundle: nil)
            if let RuntimeEngine {
                initialize(engine: RuntimeEngine, playId: "3e5372309fdbe6GhaGL")
            }
        }

        required init?(coder: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }
    @discardableResult public func setText(_ element: TextElement, value: String?) -> Self {
        Self.setText(view: self, elementId: element.playId, value: value)
        return self
    }

    }
}

extension UIK.Pages.VisionDetailView {
    public struct AvailProps { 
        public init() { }
    }

    public enum TextElement {
        case text1
        case reminderAt

        var playId: String {
            switch self {
            case .text1:
                return "3e5391a5f3878esTBV4"
            case .reminderAt:
                return "3e5393998e43a4GxNxz"
            }
        }
    }

}

extension SUI.Pages {
    public struct VisionDetailView: SwiftUIBaseViewController {
        public typealias UIViewControllerType = UIK.Pages.VisionDetailView
        public typealias ClassType = Self

        public var variables: UIK.Pages.VisionDetailView.AvailProps? = .init()
        public var keyPathToPlayId: [AnyHashable: String] = [:]
        public var playIdToUpdateCall: [String : (Any?) -> Void] = [:]
        private var textToSet: [UIViewControllerType.TextElement: String?] = [:]


        public init() { }

        public func makeUIViewController(context: Context) -> UIViewControllerType {
            return UIViewControllerType()
        }

        public func updateUIViewController(_ uiViewController: UIViewControllerType, context: Context) {
            Self.updateUIViewController(uiViewController, suiController: self) { 
        textToSet.forEach { id, val in
        uiViewController.setText(id, value: val)
    }

            }
        }
        @discardableResult public func setText(_ element: UIViewControllerType.TextElement, value: String?) -> Self {
            var mutself = self
            mutself.textToSet[element] = value
            return mutself
        }

    }
}
