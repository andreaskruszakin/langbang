import Foundation
import PlaySDK
import SwiftUI
import UIKit

extension UIK.Components {
    public class PostCard: UIKitBaseView<PostCard.AvailProps, PostCard> {
        override public var variables: AvailProps? { _variables }
        public var state: State { Self.getState(Self.getCurrentState(view: self)) ?? .defaultState }

        private var _variables: AvailProps = .init()

        override public var keyPathToPlayId: [AnyHashable: String] {
            get { _keyPathToPlayId }
            set { _keyPathToPlayId = newValue }
        }
        private var _keyPathToPlayId: [AnyHashable: String] = [
        \PostCard.AvailProps.respected: "3e49676e27bb06IJrjT",
        \PostCard.AvailProps.isHidden: "3e497156aac130ahLaK",
    ]
        
        convenience public init(respected: Bool? = nil, isHidden: Bool? = nil) {
            self.init(frame: .zero)
            self._variables.respected = respected
        self._variables.isHidden = isHidden
    }

        override public init(frame: CGRect) {
            super.init(frame: frame)
            if let RuntimeEngine {
                initialize(engine: RuntimeEngine, playId: "3e4890bb4d99d2p0JOw")
            }
        }

        required init?(coder aDecoder: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }

        @discardableResult public func state(_ state: State, runLayout: Bool = false) -> Self {
            Self.setState(view: self, stateId: state.playId, runLayout: runLayout)
            return self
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

extension UIK.Components.PostCard {
    public struct AvailProps { 
        public var respected: Bool?
        public var isHidden: Bool?
    
        public init() { }
    }
    public enum State {
        case defaultState
        case commentsTapped
        case respectTapped

        var playId: String {
            switch self {
            case .defaultState:
                return "default"
            case .commentsTapped:
                return "3e5f2d333b22d6lSOEj"
            case .respectTapped:
                return "3e72eebeae307cktWph"

            }
        }
    }

    private static func getState(_ playId: String) -> State? {
        switch playId {
        case "default":
            return .defaultState
        case "3e5f2d333b22d6lSOEj":
            return .commentsTapped
        case "3e72eebeae307cktWph":
            return .respectTapped

        default:
            return nil
        }
    }

    public enum ImageElement {
        case image
        case i64365446436076Fill1
        case image_1

        var playId: String {
            switch self {
            case .image:
                return "3e492ae68378c0bE6SL"
            case .i64365446436076Fill1:
                return "3e4890bb4d6a36SBFNL"
            case .image_1:
                return "3e4970f1797fcchitPX"
            }
        }
    }

    public enum TextElement {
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

        var playId: String {
            switch self {
            case .pukhadavd:
                return "3e492ae68379aeqhR46"
            case .pukhadavd_1:
                return "3e492ae6837908jj0AK"
            case ._1h:
                return "3e492ae68378dcnnsqI"
            case .achievingMyDreamPhysique:
                return "3e493902c98a52aBknO"
            case .floatingFlame1:
                return "3e4d31d1362816BIx32"
            case .floatingFlame2:
                return "3e4d31d1363cf44AQ3p"
            case .floatingFlame3:
                return "3e4d31d1364f96ZVtzx"
            case .floatingFlame4:
                return "3e4d31d13661b6dDbuJ"
            case .text1:
                return "3e49395944f8a8WiwXH"
            case .marcomargittai:
                return "3e493b8c1a63ba5nmAb"
            case .marcomargittaiRespectDavid:
                return "3e493b8c1a63feCg7Ee"
            case .marcomargittai_1:
                return "3e493bc6b85fccPILEd"
            case .marcomargittaiRespectDavid_1:
                return "3e493bc6b89148iY2ho"
            }
        }
    }

}


extension SUI.Components {
    public struct PostCard: SwiftUIBaseView {
        public typealias State = UIViewType.State
        public typealias ClassType = Self

        @_State var layoutSize: CGSize = .zero
        @Binding var state: UIK.Components.PostCard.State?

        public var variables: UIK.Components.PostCard.AvailProps? = .init()
        public var keyPathToPlayId: [AnyHashable: String] = [
        \UIViewType.AvailProps.respected: "3e49676e27bb06IJrjT",
        \UIViewType.AvailProps.isHidden: "3e497156aac130ahLaK",
    ]
        public var playIdToUpdateCall: [String : (Any?) -> Void] = [:]

        private var onStateChange: ((State, Animation?) -> Void)?
                    private var imagesToSet: [UIViewType.ImageElement: UIImage?] = [:]
                private var textToSet: [UIViewType.TextElement: String?] = [:]

        public init(respected: Bool? = nil, isHidden: Bool? = nil) {
            self._state = .constant(nil)
    
        self.variables?.respected = respected
        self.variables?.isHidden = isHidden
    }

        public func makeUIView(context: Context) -> UIK.Components.PostCard {
            let view = UIViewType().isSwiftUI(true).state(state ?? .defaultState)
            view.triggerLoadEvent()
            return view
        }

        public func updateUIView(_ uiView: UIK.Components.PostCard, context: Context) {
            Self.updateUIView(uiView, suiView: self) { 
                if let val = variables?.respected {
                    uiView.setVariable(keyPath: \.respected, value: val)
                }
                if let val = variables?.isHidden {
                    uiView.setVariable(keyPath: \.isHidden, value: val)
                }
        
                imagesToSet.forEach { id, val in
                    uiView.setImage(id, value: val)
                }
                textToSet.forEach { id, val in
                    uiView.setText(id, value: val)
                }

                // SwiftUI hack to get view to request size again
                let _ = layoutSize

                if let state,
                   uiView.state != state
                {
                    if let ani = context.transaction.animation {
                        uiView.onResize = nil
                        uiView.onStateChange = nil
                        let caAni = Self.getCAAnimation(ani) ?? .init()

                        if let caAni = caAni as? CASpringAnimation {
                            UIView.animate(withDuration: caAni.duration, delay: 0, usingSpringWithDamping: caAni.damping, initialSpringVelocity: caAni.initialVelocity) {
                                CATransaction.begin()
                                CATransaction.setAnimationTimingFunction(caAni.timingFunction)
                                uiView.state(state, runLayout: true)
                                CATransaction.commit()
                            }
                        } else {
                            UIView.animate(withDuration: caAni.duration, delay: 0, options: []) {
                                CATransaction.begin()
                                CATransaction.setAnimationTimingFunction(caAni.timingFunction)
                                uiView.state(state, runLayout: true)
                                CATransaction.commit()
                            }
                        }
                    } else {
                        uiView.state(state)
                    }
                }

                uiView.onResize = { size, ani in
                    if let ani {
                        withAnimation(ani) {
                            layoutSize = size
                        }
                    } else {
                        layoutSize = size
                    }
                }

                uiView.onStateChange = { [weak uiView] ani in
                    guard let uiView else { return }
                    if let ani {
                        withAnimation(ani) {
                            state = uiView.state
                        }
                    } else {
                        state = uiView.state
                    }
                    onStateChange?(uiView.state, ani)
                }
            }
        }

        public func sizeThatFits(_ proposal: ProposedViewSize, uiView: UIK.Components.PostCard, context: Context) -> CGSize? {
            var rSize: CGSize = uiView.nodeView.frame.size
            if !uiView.isWidthFixedValue, let val = proposal.width {
                rSize.width = val
            }
            if !uiView.isHeightFixedValue, let val = proposal.height {
                rSize.height = val
            }
            return rSize
        }

        @discardableResult public func state(_ state: Binding<State?>) -> Self {
            var mutSelf = self
            mutSelf._state = state
            return mutSelf
        }

        @discardableResult public func onStateChange(_ callback: @escaping ((State, Animation?) -> Void)) -> Self {
            var mutself =  self
            mutself.onStateChange = callback
            return mutself
        }
        @discardableResult public func setImage(_ element: UIViewType.ImageElement, value: UIImage?) -> Self {
            var mutself = self
            mutself.imagesToSet[element] = value
            return mutself
        }

        @discardableResult public func setText(_ element: UIViewType.TextElement, value: String?) -> Self {
            var mutself = self
            mutself.textToSet[element] = value
            return mutself
        }

    }
}

extension View {
    public typealias PostCard = SUI.Components.PostCard
}

extension UIResponder {
    public typealias PostCard = UIK.Components.PostCard
}

