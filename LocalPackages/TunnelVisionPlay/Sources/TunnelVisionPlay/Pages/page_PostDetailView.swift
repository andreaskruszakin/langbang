import Foundation
import PlaySDK
import SwiftUI
import UIKit

extension UIK.Pages {
    public class PostDetailView: UIKitBaseViewController<PostDetailView.AvailProps, PostDetailView> {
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
                initialize(engine: RuntimeEngine, playId: "3e4df703676408GTtdD")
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

extension UIK.Pages.PostDetailView {
    public struct AvailProps { 
        public init() { }
    }

    public enum ImageElement {
        case i64365446436076Fill1
        case i64365446436076Fill1_1
        case image
        case image_1
        case image_2
        case image_3
        case image_4
        case image_5
        case image_6
        case image_7
        case image_8
        case image_9
        case image_10
        case image_11
        case image_12

        var playId: String {
            switch self {
            case .i64365446436076Fill1:
                return "3e6ad41acba6ee7ekiP"
            case .i64365446436076Fill1_1:
                return "3e6a6bce3b20bci176S"
            case .image:
                return "3e6a6bce3b209eVL1CW"
            case .image_1:
                return "3e4df8950c15ce9uKAL"
            case .image_2:
                return "3e4e2f80a25690BAIfZ"
            case .image_3:
                return "3e4e306b338bdai7xtZ"
            case .image_4:
                return "3e4e306b39b7be7ZMl4"
            case .image_5:
                return "3e4e9aa4347e22NSaBF"
            case .image_6:
                return "3e4e9aa4eeedbetBiKX"
            case .image_7:
                return "3e4e9aa529ffdcUfhFQ"
            case .image_8:
                return "3e4e9aa5695f24wXVLf"
            case .image_9:
                return "3e4e9aa5abae049B236"
            case .image_10:
                return "3e4e9c7f2d485abmT33"
            case .image_11:
                return "3e4ea8cc48a9d4yR5GX"
            case .image_12:
                return "3e4ea8f7f75f3c5YYtb"
            }
        }
    }

    public enum TextElement {
        case pukhadavd
        case pukhadavd_1
        case _1h
        case achievingMyDreamPhysique
        case text2
        case text2_1
        case text1
        case pukhadavd_2
        case text1_1
        case pukhadavd_3
        case text1_2
        case pukhadavd_4
        case text1_3
        case pukhadavd_5
        case text1_4
        case pukhadavd_6
        case text1_5
        case pukhadavd_7
        case text1_6
        case pukhadavd_8
        case text1_7
        case pukhadavd_9
        case text2_2
        case text2_3
        case pukhadavd_10
        case marcomargittaiRespectDavid
        case marcomargittaiRespectDavid_1
        case pukhadavd_11
        case marcomargittaiRespectDavid_2
        case marcomargittaiRespectDavid_3
        case pukhadavd_12
        case marcomargittaiRespectDavid_4
        case marcomargittaiRespectDavid_5

        var playId: String {
            switch self {
            case .pukhadavd:
                return "3e4df8950c14c0td7h7"
            case .pukhadavd_1:
                return "3e4df8950c15ae0DzwS"
            case ._1h:
                return "3e4df8950c15ec301ty"
            case .achievingMyDreamPhysique:
                return "3e4df8950c1452U15vH"
            case .text2:
                return "3e4e9720a27af8RBsPV"
            case .text2_1:
                return "3e4e97849f167erx0mC"
            case .text1:
                return "3e4e2f80a2560ctGbeC"
            case .pukhadavd_2:
                return "3e4e2f80a2567aUiU9N"
            case .text1_1:
                return "3e4e306b33b9acTzCyv"
            case .pukhadavd_3:
                return "3e4e306b33f07cr1hpF"
            case .text1_2:
                return "3e4e306b39d2daLAoxm"
            case .pukhadavd_4:
                return "3e4e306b39f8145Oqw6"
            case .text1_3:
                return "3e4e9aa434b556GGWu1"
            case .pukhadavd_5:
                return "3e4e9aa434f15eHx5IR"
            case .text1_4:
                return "3e4e9aa4ef20e2LD1h6"
            case .pukhadavd_6:
                return "3e4e9aa4ef5cf6iUPq7"
            case .text1_5:
                return "3e4e9aa52a1d00G77tz"
            case .pukhadavd_7:
                return "3e4e9aa52a4364deEM5"
            case .text1_6:
                return "3e4e9aa5697b26WKnyC"
            case .pukhadavd_8:
                return "3e4e9aa569a0240YHWJ"
            case .text1_7:
                return "3e4e9aa5abcb709Osfj"
            case .pukhadavd_9:
                return "3e4e9aa5abf1f4XNo87"
            case .text2_2:
                return "3e4e9b664d3c86YwMQV"
            case .text2_3:
                return "3e4e9b664d3c9cOGNgT"
            case .pukhadavd_10:
                return "3e4e9c7f2d481ej8etN"
            case .marcomargittaiRespectDavid:
                return "3e4ea7cb1c3cfcqHhqD"
            case .marcomargittaiRespectDavid_1:
                return "3e4ea83e99f9b2CzzUQ"
            case .pukhadavd_11:
                return "3e4ea8cc48d44cWPCqa"
            case .marcomargittaiRespectDavid_2:
                return "3e4ea8cc48f150Tpu7O"
            case .marcomargittaiRespectDavid_3:
                return "3e4ea8cc4908f4Rcq7c"
            case .pukhadavd_12:
                return "3e4ea8f7f7899c68a7K"
            case .marcomargittaiRespectDavid_4:
                return "3e4ea8f7f7a71akkcbT"
            case .marcomargittaiRespectDavid_5:
                return "3e4ea8f7f7c0a6bRCcQ"
            }
        }
    }

}

extension SUI.Pages {
    public struct PostDetailView: SwiftUIBaseViewController {
        public typealias UIViewControllerType = UIK.Pages.PostDetailView
        public typealias ClassType = Self

        public var variables: UIK.Pages.PostDetailView.AvailProps? = .init()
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
