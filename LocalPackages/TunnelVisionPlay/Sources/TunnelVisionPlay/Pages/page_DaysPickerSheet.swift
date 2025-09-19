import Foundation
import PlaySDK
import SwiftUI
import UIKit

extension UIK.Pages {
    public class DaysPickerSheet: UIKitBaseViewController<DaysPickerSheet.AvailProps, DaysPickerSheet> {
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
                initialize(engine: RuntimeEngine, playId: "3e6f0119d9c502MB1nG")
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

extension UIK.Pages.DaysPickerSheet {
    public struct AvailProps { 
        public init() { }
    }

    public enum TextElement {
        case text3
        case text3_1
        case text4
        case text4_1
        case text4_2
        case text4_3
        case text4_4
        case text4_5
        case text4_6

        var playId: String {
            switch self {
            case .text3:
                return "3e6f0119d9f892xQYow"
            case .text3_1:
                return "3e6f0119d9f8c4RrscP"
            case .text4:
                return "3e6f0119d9f964nKhNh/3e6ee53044d0e4b4tIo"
            case .text4_1:
                return "3e6f0119d9f98cWG01O/3e6ee53044d0e4b4tIo"
            case .text4_2:
                return "3e6f0119d9f9bepqDgV/3e6ee53044d0e4b4tIo"
            case .text4_3:
                return "3e6f0119d9f9e4UYdw9/3e6ee53044d0e4b4tIo"
            case .text4_4:
                return "3e6f0119d9fa18gkbxU/3e6ee53044d0e4b4tIo"
            case .text4_5:
                return "3e6f0119d9fa3ebPAKO/3e6ee53044d0e4b4tIo"
            case .text4_6:
                return "3e6f0119d9fa7ciOfYK/3e6ee53044d0e4b4tIo"
            }
        }
    }

}

extension SUI.Pages {
    public struct DaysPickerSheet: SwiftUIBaseViewController {
        public typealias UIViewControllerType = UIK.Pages.DaysPickerSheet
        public typealias ClassType = Self

        public var variables: UIK.Pages.DaysPickerSheet.AvailProps? = .init()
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
