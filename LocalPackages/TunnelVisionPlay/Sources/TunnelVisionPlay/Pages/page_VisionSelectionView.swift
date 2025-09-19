import Foundation
import PlaySDK
import SwiftUI
import UIKit

extension UIK.Pages {
    public class VisionSelectionView: UIKitBaseViewController<VisionSelectionView.AvailProps, VisionSelectionView> {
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
                initialize(engine: RuntimeEngine, playId: "3e51d360392a60VWq1O")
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

extension UIK.Pages.VisionSelectionView {
    public struct AvailProps { 
        public init() { }
    }

    public enum TextElement {
        case text1
        case text1_1
        case text
        case text2
        case text2_1
        case text2_2
        case text2_3
        case text2_4
        case text2_5
        case text2_6
        case text_1
        case text2_7
        case text2_8
        case text2_9
        case text2_10
        case text_2
        case text2_11
        case text2_12
        case text2_13
        case text2_14
        case text2_15
        case text_3
        case text2_16
        case text2_17
        case text2_18
        case text_4
        case text2_19
        case text2_20
        case text2_21
        case text2_22
        case text_5
        case text2_23
        case text2_24
        case text2_25
        case text_6
        case text2_26
        case text2_27
        case text2_28
        case text2_29

        var playId: String {
            switch self {
            case .text1:
                return "3e51d49b5cb8a4v5u4A"
            case .text1_1:
                return "3e51dad0ef192c60hJz"
            case .text:
                return "3e51dcaf7c5472XCbjf"
            case .text2:
                return "3e52059f706c8ednnJx/3e4fb2cfc121e4oekB3"
            case .text2_1:
                return "3e520596869d26cJU8s/3e4fb2cfc121e4oekB3"
            case .text2_2:
                return "3e5205b891aea0IvhGO/3e4fb2cfc121e4oekB3"
            case .text2_3:
                return "3e5205c187c75cJcFbK/3e4fb2cfc121e4oekB3"
            case .text2_4:
                return "3e5205c1877ab0fgfCe/3e4fb2cfc121e4oekB3"
            case .text2_5:
                return "3e52080e177af620Uv3/3e4fb2cfc121e4oekB3"
            case .text2_6:
                return "3e52080e1714bau1opU/3e4fb2cfc121e4oekB3"
            case .text_1:
                return "3e5206103e4bb8iV3rn"
            case .text2_7:
                return "3e5206103ed518KuYEX/3e4fb2cfc121e4oekB3"
            case .text2_8:
                return "3e5206103e9080PZLvh/3e4fb2cfc121e4oekB3"
            case .text2_9:
                return "3e5206103eb01aOHOwr/3e4fb2cfc121e4oekB3"
            case .text2_10:
                return "3e5206103f21a00xyTJ/3e4fb2cfc121e4oekB3"
            case .text_2:
                return "3e52065c9a0734KSz1a"
            case .text2_11:
                return "3e52065c9a48caQYzRv/3e4fb2cfc121e4oekB3"
            case .text2_12:
                return "3e52065c9a72a8vYZ8V/3e4fb2cfc121e4oekB3"
            case .text2_13:
                return "3e520890400d8cY44Og/3e4fb2cfc121e4oekB3"
            case .text2_14:
                return "3e52089fdd5df08cxgc/3e4fb2cfc121e4oekB3"
            case .text2_15:
                return "3e5208ab8158c0CAKDd/3e4fb2cfc121e4oekB3"
            case .text_3:
                return "3e5206853bf0967Z4oT"
            case .text2_16:
                return "3e5206853c30f4Hj75V/3e4fb2cfc121e4oekB3"
            case .text2_17:
                return "3e5206853c5c3c2sn6C/3e4fb2cfc121e4oekB3"
            case .text2_18:
                return "3e5206853c836aguOwv/3e4fb2cfc121e4oekB3"
            case .text_4:
                return "3e5208e4cfcbe6l2B4e"
            case .text2_19:
                return "3e5208e4d02532XMWJV/3e4fb2cfc121e4oekB3"
            case .text2_20:
                return "3e5208e4d0607287Yk5/3e4fb2cfc121e4oekB3"
            case .text2_21:
                return "3e5208e4d09828fPG9W/3e4fb2cfc121e4oekB3"
            case .text2_22:
                return "3e5209077befe2PMprD/3e4fb2cfc121e4oekB3"
            case .text_5:
                return "3e52093bc2dcfeQdABZ"
            case .text2_23:
                return "3e52093bc32704Br95R/3e4fb2cfc121e4oekB3"
            case .text2_24:
                return "3e52093bc35c1auAtww/3e4fb2cfc121e4oekB3"
            case .text2_25:
                return "3e52093bc3dea6tjEQl/3e4fb2cfc121e4oekB3"
            case .text_6:
                return "3e520bf4c79ce0h8oRD"
            case .text2_26:
                return "3e520bf4c7e6cazOLlx/3e4fb2cfc121e4oekB3"
            case .text2_27:
                return "3e520bf4c81feer0DWo/3e4fb2cfc121e4oekB3"
            case .text2_28:
                return "3e520bf4c87108GOGF4/3e4fb2cfc121e4oekB3"
            case .text2_29:
                return "3e520cb1ff4c24mt0KF/3e4fb2cfc121e4oekB3"
            }
        }
    }

}

extension SUI.Pages {
    public struct VisionSelectionView: SwiftUIBaseViewController {
        public typealias UIViewControllerType = UIK.Pages.VisionSelectionView
        public typealias ClassType = Self

        public var variables: UIK.Pages.VisionSelectionView.AvailProps? = .init()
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
