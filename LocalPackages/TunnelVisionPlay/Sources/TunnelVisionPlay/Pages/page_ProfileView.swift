import Foundation
import PlaySDK
import SwiftUI
import UIKit

extension UIK.Pages {
    public class ProfileView: UIKitBaseViewController<ProfileView.AvailProps, ProfileView> {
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
                initialize(engine: RuntimeEngine, playId: "3e4f955533ef0aIt3Tx")
            }
        }

        required init?(coder: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }
    @discardableResult public func setImage(_ element: ImageElement, value: UIImage?) -> Self {
        Self.setImage(view: self, elementId: element.playId, value: value)
        return self
    }

    @discardableResult public func setText(_ element: TextElement, value: String?) -> Self {
        Self.setText(view: self, elementId: element.playId, value: value)
        return self
    }

    }
}

extension UIK.Pages.ProfileView {
    public struct AvailProps { 
        public init() { }
    }

    public enum ImageElement {
        case autoLayoutVertical
        case i64365446436076Fill1
        case image
        case i64365446436076Fill1_1
        case image_1
        case i64365446436076Fill1_2
        case image_2
        case i64365446436076Fill1_3
        case image_3

        var playId: String {
            switch self {
            case .autoLayoutVertical:
                return "3e4f9bd8a6b97az16uy"
            case .i64365446436076Fill1:
                return "3e54f553e96160i1Prv/3e504b7999ac827Y62W"
            case .image:
                return "3e54f553e96160i1Prv/3e504b7999ac98UarbX"
            case .i64365446436076Fill1_1:
                return "3e54f553f01ee2DBiTg/3e504b7999ac827Y62W"
            case .image_1:
                return "3e54f553f01ee2DBiTg/3e504b7999ac98UarbX"
            case .i64365446436076Fill1_2:
                return "3e54f625c08786c47bh/3e504b7999ac827Y62W"
            case .image_2:
                return "3e54f625c08786c47bh/3e504b7999ac98UarbX"
            case .i64365446436076Fill1_3:
                return "3e54f625ca1742vxbfM/3e504b7999ac827Y62W"
            case .image_3:
                return "3e54f625ca1742vxbfM/3e504b7999ac98UarbX"
            }
        }
    }

    public enum TextElement {
        case text1
        case text1_1
        case text1_2
        case text1_3
        case text1_4
        case text2
        case text2_1
        case text2_2
        case text2_3
        case text2_4
        case text4
        case text3
        case text3_1
        case text3_2
        case text3_3

        var playId: String {
            switch self {
            case .text1:
                return "3e592a7698eebafQNd2"
            case .text1_1:
                return "3e592a7698eee0T7blX"
            case .text1_2:
                return "3e592a7698ef08ugjaJ"
            case .text1_3:
                return "3e592a7698ef30Dlvza"
            case .text1_4:
                return "3e4fb1dff5d3c6tGlyV"
            case .text2:
                return "3e51dd548a5e8eGoRq9/3e4fb2cfc121e4oekB3"
            case .text2_1:
                return "3e5205634efbdaz7zQ4/3e4fb2cfc121e4oekB3"
            case .text2_2:
                return "3e520577540e9ct7RNa/3e4fb2cfc121e4oekB3"
            case .text2_3:
                return "3e59e9aa577606OeCb1/3e4fb2cfc121e4oekB3"
            case .text2_4:
                return "3e51cbfa12fb146MGRO"
            case .text4:
                return "3e7202d9ec0fccOlMEb"
            case .text3:
                return "3e54f553e96160i1Prv/3e507ebdb23c50TwwB3"
            case .text3_1:
                return "3e54f553f01ee2DBiTg/3e507ebdb23c50TwwB3"
            case .text3_2:
                return "3e54f625c08786c47bh/3e507ebdb23c50TwwB3"
            case .text3_3:
                return "3e54f625ca1742vxbfM/3e507ebdb23c50TwwB3"
            }
        }
    }

}

extension SUI.Pages {
    public struct ProfileView: SwiftUIBaseViewController {
        public typealias UIViewControllerType = UIK.Pages.ProfileView
        public typealias ClassType = Self

        public var variables: UIK.Pages.ProfileView.AvailProps? = .init()
        public var keyPathToPlayId: [AnyHashable: String] = [:]
        public var playIdToUpdateCall: [String : (Any?) -> Void] = [:]
        private var imagesToSet: [UIViewControllerType.ImageElement: UIImage?] = [:]
    private var textToSet: [UIViewControllerType.TextElement: String?] = [:]


        public init() { }

        public func makeUIViewController(context: Context) -> UIViewControllerType {
            return UIViewControllerType()
        }

        public func updateUIViewController(_ uiViewController: UIViewControllerType, context: Context) {
            Self.updateUIViewController(uiViewController, suiController: self) { 
        imagesToSet.forEach { id, val in
        uiViewController.setImage(id, value: val)
    }
    textToSet.forEach { id, val in
        uiViewController.setText(id, value: val)
    }

            }
        }
        @discardableResult public func setImage(_ element: UIViewControllerType.ImageElement, value: UIImage?) -> Self {
            var mutself = self
            mutself.imagesToSet[element] = value
            return mutself
        }

        @discardableResult public func setText(_ element: UIViewControllerType.TextElement, value: String?) -> Self {
            var mutself = self
            mutself.textToSet[element] = value
            return mutself
        }

    }
}
