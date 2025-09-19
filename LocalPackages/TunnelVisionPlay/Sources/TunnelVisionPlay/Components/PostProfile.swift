import Foundation
import PlaySDK
import SwiftUI
import UIKit

extension UIK.Components {
    public class PostProfile: UIKitBaseView<PostProfile.AvailProps, PostProfile> {
        override public var variables: AvailProps? { _variables }
        public var state: State { Self.getState(Self.getCurrentState(view: self)) ?? .defaultState }

        private var _variables: AvailProps = .init()

        override public var keyPathToPlayId: [AnyHashable: String] {
            get { _keyPathToPlayId }
            set { _keyPathToPlayId = newValue }
        }
        private var _keyPathToPlayId: [AnyHashable: String] = [:]
        
        convenience public init() {
            self.init(frame: .zero)
        }

        override public init(frame: CGRect) {
            super.init(frame: frame)
            if let RuntimeEngine {
                initialize(engine: RuntimeEngine, playId: "3e504b7999ac54cyP7a")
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

extension UIK.Components.PostProfile {
    public struct AvailProps { 
        public init() { }
    }
    public enum State {
        case defaultState
        case custom1
        case custom2

        var playId: String {
            switch self {
            case .defaultState:
                return "default"
            case .custom1:
                return "3e5b5a2c91fad2lqavj"
            case .custom2:
                return "3e71f2dd845ea4HpfXx"

            }
        }
    }

    private static func getState(_ playId: String) -> State? {
        switch playId {
        case "default":
            return .defaultState
        case "3e5b5a2c91fad2lqavj":
            return .custom1
        case "3e71f2dd845ea4HpfXx":
            return .custom2

        default:
            return nil
        }
    }

    public enum ImageElement {
        case i64365446436076Fill1
        case image

        var playId: String {
            switch self {
            case .i64365446436076Fill1:
                return "3e504b7999ac827Y62W"
            case .image:
                return "3e504b7999ac98UarbX"
            }
        }
    }

    public enum TextElement {
        case text3

        var playId: String {
            switch self {
            case .text3:
                return "3e507ebdb23c50TwwB3"
            }
        }
    }

}


extension SUI.Components {
    public struct PostProfile: SwiftUIBaseView {
        public typealias State = UIViewType.State
        public typealias ClassType = Self

        @_State var layoutSize: CGSize = .zero
        @Binding var state: UIK.Components.PostProfile.State?

        public var variables: UIK.Components.PostProfile.AvailProps? = .init()
        public var keyPathToPlayId: [AnyHashable: String] = [:]
        public var playIdToUpdateCall: [String : (Any?) -> Void] = [:]

        private var onStateChange: ((State, Animation?) -> Void)?
                    private var imagesToSet: [UIViewType.ImageElement: UIImage?] = [:]
                private var textToSet: [UIViewType.TextElement: String?] = [:]

        public init() {
            self._state = .constant(nil)
        }

        public func makeUIView(context: Context) -> UIK.Components.PostProfile {
            let view = UIViewType().isSwiftUI(true).state(state ?? .defaultState)
            view.triggerLoadEvent()
            return view
        }

        public func updateUIView(_ uiView: UIK.Components.PostProfile, context: Context) {
            Self.updateUIView(uiView, suiView: self) { 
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

        public func sizeThatFits(_ proposal: ProposedViewSize, uiView: UIK.Components.PostProfile, context: Context) -> CGSize? {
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
    public typealias PostProfile = SUI.Components.PostProfile
}

extension UIResponder {
    public typealias PostProfile = UIK.Components.PostProfile
}

