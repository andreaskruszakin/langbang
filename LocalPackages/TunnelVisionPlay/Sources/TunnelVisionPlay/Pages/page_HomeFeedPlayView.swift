import Foundation
import PlaySDK
import SwiftUI
import UIKit

extension UIK.Pages {
    public class HomeFeedPlayView: UIKitBaseViewController<HomeFeedPlayView.AvailProps, HomeFeedPlayView> {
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
                initialize(engine: RuntimeEngine, playId: "3e485c75313454wp2Ex")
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

extension UIK.Pages.HomeFeedPlayView {
    public struct AvailProps { 
        public init() { }
    }

    public enum ImageElement {
        case image
        case i64365446436076Fill1
        case image_1
        case image_2
        case i64365446436076Fill1_1
        case image_3

        var playId: String {
            switch self {
            case .image:
                return "3e5391426c20f4XGDJh/3e492ae68378c0bE6SL"
            case .i64365446436076Fill1:
                return "3e5391426c20f4XGDJh/3e4890bb4d6a36SBFNL"
            case .image_1:
                return "3e5391426c20f4XGDJh/3e4970f1797fcchitPX"
            case .image_2:
                return "3e4890bb4d99d2p0JOw-direct/3e492ae68378c0bE6SL"
            case .i64365446436076Fill1_1:
                return "3e4890bb4d99d2p0JOw-direct/3e4890bb4d6a36SBFNL"
            case .image_3:
                return "3e4890bb4d99d2p0JOw-direct/3e4970f1797fcchitPX"
            }
        }
    }

    public enum TextElement {
        case profile
        case profile_1
        case pukhadavd
        case pukhadavd_1
        case _1h
        case achievingMyDreamPhysique
        case floatingFlame1
        case floatingFlame2
        case floatingFlame3
        case floatingFlame4
        case text1
        case marcomargittai
        case marcomargittaiRespectDavid
        case marcomargittai_1
        case marcomargittaiRespectDavid_1
        case pukhadavd_2
        case pukhadavd_3
        case _1h_1
        case achievingMyDreamPhysique_1
        case floatingFlame1_1
        case floatingFlame2_1
        case floatingFlame3_1
        case floatingFlame4_1
        case text1_1
        case marcomargittai_2
        case marcomargittaiRespectDavid_2
        case marcomargittai_3
        case marcomargittaiRespectDavid_3

        var playId: String {
            switch self {
            case .profile:
                return "3e5390bc19645aQeBI7"
            case .profile_1:
                return "3e5390a19dafe2G5GAg"
            case .pukhadavd:
                return "3e5391426c20f4XGDJh/3e492ae68379aeqhR46"
            case .pukhadavd_1:
                return "3e5391426c20f4XGDJh/3e492ae6837908jj0AK"
            case ._1h:
                return "3e5391426c20f4XGDJh/3e492ae68378dcnnsqI"
            case .achievingMyDreamPhysique:
                return "3e5391426c20f4XGDJh/3e493902c98a52aBknO"
            case .floatingFlame1:
                return "3e5391426c20f4XGDJh/3e4d31d1362816BIx32"
            case .floatingFlame2:
                return "3e5391426c20f4XGDJh/3e4d31d1363cf44AQ3p"
            case .floatingFlame3:
                return "3e5391426c20f4XGDJh/3e4d31d1364f96ZVtzx"
            case .floatingFlame4:
                return "3e5391426c20f4XGDJh/3e4d31d13661b6dDbuJ"
            case .text1:
                return "3e5391426c20f4XGDJh/3e49395944f8a8WiwXH"
            case .marcomargittai:
                return "3e5391426c20f4XGDJh/3e493b8c1a63ba5nmAb"
            case .marcomargittaiRespectDavid:
                return "3e5391426c20f4XGDJh/3e493b8c1a63feCg7Ee"
            case .marcomargittai_1:
                return "3e5391426c20f4XGDJh/3e493bc6b85fccPILEd"
            case .marcomargittaiRespectDavid_1:
                return "3e5391426c20f4XGDJh/3e493bc6b89148iY2ho"
            case .pukhadavd_2:
                return "3e4890bb4d99d2p0JOw-direct/3e492ae68379aeqhR46"
            case .pukhadavd_3:
                return "3e4890bb4d99d2p0JOw-direct/3e492ae6837908jj0AK"
            case ._1h_1:
                return "3e4890bb4d99d2p0JOw-direct/3e492ae68378dcnnsqI"
            case .achievingMyDreamPhysique_1:
                return "3e4890bb4d99d2p0JOw-direct/3e493902c98a52aBknO"
            case .floatingFlame1_1:
                return "3e4890bb4d99d2p0JOw-direct/3e4d31d1362816BIx32"
            case .floatingFlame2_1:
                return "3e4890bb4d99d2p0JOw-direct/3e4d31d1363cf44AQ3p"
            case .floatingFlame3_1:
                return "3e4890bb4d99d2p0JOw-direct/3e4d31d1364f96ZVtzx"
            case .floatingFlame4_1:
                return "3e4890bb4d99d2p0JOw-direct/3e4d31d13661b6dDbuJ"
            case .text1_1:
                return "3e4890bb4d99d2p0JOw-direct/3e49395944f8a8WiwXH"
            case .marcomargittai_2:
                return "3e4890bb4d99d2p0JOw-direct/3e493b8c1a63ba5nmAb"
            case .marcomargittaiRespectDavid_2:
                return "3e4890bb4d99d2p0JOw-direct/3e493b8c1a63feCg7Ee"
            case .marcomargittai_3:
                return "3e4890bb4d99d2p0JOw-direct/3e493bc6b85fccPILEd"
            case .marcomargittaiRespectDavid_3:
                return "3e4890bb4d99d2p0JOw-direct/3e493bc6b89148iY2ho"
            }
        }
    }

}

extension SUI.Pages {
    public struct HomeFeedPlayView: SwiftUIBaseViewController {
        public typealias UIViewControllerType = UIK.Pages.HomeFeedPlayView
        public typealias ClassType = Self

        public var variables: UIK.Pages.HomeFeedPlayView.AvailProps? = .init()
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
