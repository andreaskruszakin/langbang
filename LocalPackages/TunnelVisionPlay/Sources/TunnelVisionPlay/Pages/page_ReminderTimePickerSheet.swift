import Foundation
import PlaySDK
import SwiftUI
import UIKit

extension UIK.Pages {
    public class ReminderTimePickerSheet: UIKitBaseViewController<ReminderTimePickerSheet.AvailProps, ReminderTimePickerSheet> {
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
                initialize(engine: RuntimeEngine, playId: "3e6ed82b84aa50gy92q")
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

extension UIK.Pages.ReminderTimePickerSheet {
    public struct AvailProps { 
        public init() { }
    }

    public enum TextElement {
        case text3
        case text3_1
        case text3_2
        case text3_3

        var playId: String {
            switch self {
            case .text3:
                return "3e6ed92bc6869cRwOEQ"
            case .text3_1:
                return "3e6ed92bc686e0Qoo0X"
            case .text3_2:
                return "3e6eda689488e6njnfK"
            case .text3_3:
                return "3e6eda6894b7acE9HOa"
            }
        }
    }

}

extension SUI.Pages {
    public struct ReminderTimePickerSheet: SwiftUIBaseViewController {
        public typealias UIViewControllerType = UIK.Pages.ReminderTimePickerSheet
        public typealias ClassType = Self

        public var variables: UIK.Pages.ReminderTimePickerSheet.AvailProps? = .init()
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
