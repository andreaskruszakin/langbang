import Foundation
import PlaySDK
import SwiftUI
import UIKit

extension UIK.Pages {
    public class NewVisionView: UIKitBaseViewController<NewVisionView.AvailProps, NewVisionView> {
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
                initialize(engine: RuntimeEngine, playId: "3e6e3f6337110eCU9pl")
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

extension UIK.Pages.NewVisionView {
    public struct AvailProps { 
        public init() { }
    }

    public enum TextElement {
        case text2
        case text2_1
        case text2_2
        case text2_3
        case text2_4
        case text3
        case text3_1
        case text3_2
        case text3_3
        case text3_4
        case text3_5

        var playId: String {
            switch self {
            case .text2:
                return "3e6e4ce306beaeQJ46p"
            case .text2_1:
                return "3e6e4d1594d900f64VB"
            case .text2_2:
                return "3e6e4d324fdf2coCGLx"
            case .text2_3:
                return "3e6e4d3282c8884gIV1"
            case .text2_4:
                return "3e6e4fb667bc365PEMv"
            case .text3:
                return "3e6eb779a0eabeSAYgh"
            case .text3_1:
                return "3e6eb866f490cc8CVKn"
            case .text3_2:
                return "3e6ebdb67aa9cesHsKY"
            case .text3_3:
                return "3e6ebdb67adaccbXi4O"
            case .text3_4:
                return "3e6ec03702cb9297vaZ"
            case .text3_5:
                return "3e6ec03703173avP8hZ"
            }
        }
    }

}

extension SUI.Pages {
    public struct NewVisionView: SwiftUIBaseViewController {
        public typealias UIViewControllerType = UIK.Pages.NewVisionView
        public typealias ClassType = Self

        public var variables: UIK.Pages.NewVisionView.AvailProps? = .init()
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
