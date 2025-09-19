import Foundation
import UIKit

extension Images {

    public static let achievingMyDreamPhysique: ImageAsset = .init(playId: "3e492a6cf7cf0egdGYH")
    public static let i64365446436076Fill0: ImageAsset = .init(playId: "3e4890c1f3e686VZohp")
    public static let tagYourFriends: ImageAsset = .init(playId: "3e461609ff62c2TC7KZ")
    public static let shootContent: ImageAsset = .init(playId: "3e461d8656a8f8B78qv")
    public static let time: ImageAsset = .init(playId: "3e46160a1d2348waEf1")
    public static let selectAVision: ImageAsset = .init(playId: "3e46170d6d5026QGhCV")
    public static let tUNNELVISION: ImageAsset = .init(playId: "3e461d86583916Am0Rk")
    public static let shootContent_1: ImageAsset = .init(playId: "3e46170d6d3cbe8J6EN")
    public static let selectAVision_1: ImageAsset = .init(playId: "3e461d8656faeaenJxr")
    public static let tunnelvision: ImageAsset = .init(playId: "3e47d52911bb0eJnSuY")
    public static let shootContent_2: ImageAsset = .init(playId: "3e461609ffbde4x08kv")
    public static let iMG_5096jpg: ImageAsset = .init(playId: "3e5bf9adeded0eRkopL")
    public static let iMG_5327PNG: ImageAsset = .init(playId: "3e6e403724e85e5v6xi")
    public static let autoLayoutVertical: ImageAsset = .init(playId: "3e461d9c7c3a68VDooi")
    public static let tagYourFriends_1: ImageAsset = .init(playId: "3e461d865df66aVOeVu")
    public static let tUNNELVISION_1: ImageAsset = .init(playId: "3e488ee3f30892Owctq")
    public static let autoLayoutVertical_1: ImageAsset = .init(playId: "3e461d9c75173atAKto")
    public static let pastedImage: ImageAsset = .init(playId: "3e47da90fec228b7RYL")
    public static let time_1: ImageAsset = .init(playId: "3e461d861a1c10ios02")
    public static let iMG_5339PNG: ImageAsset = .init(playId: "3e6f06bfd05f5clwE1K")
    public static let image: ImageAsset = .init(playId: "3e4890c16c3a4eOMOv2")
    public static let selectAVision_2: ImageAsset = .init(playId: "3e461d9c1d0c20twPTk")
    public static let pastedImage_1: ImageAsset = .init(playId: "3e47da5e372848PHFCW")
    public static let profilepic: ImageAsset = .init(playId: "3e492a6ccc8a3agC9YQ")
    public static let time_2: ImageAsset = .init(playId: "3e46170d6d4ae0h68Pv")
    public static let tagYourFriends_2: ImageAsset = .init(playId: "3e46170d6d329eNeWmc")
    public static let selectAVision_3: ImageAsset = .init(playId: "3e46160a18ddeaQFI29")
    public static let pastedImage_2: ImageAsset = .init(playId: "3e7135664a94e4JTOgE")
    public static let i64365446436076Fill1: ImageAsset = .init(playId: "3e4890c28cf54eAK6wt")
    public static let pastedImage_3: ImageAsset = .init(playId: "3e47da52b3f618cEh4o")
    public static let tUNNELVISION_2: ImageAsset = .init(playId: "3e46170d6d3a8apsGtL")
    public static let tUNNELVISION_3: ImageAsset = .init(playId: "3e461609c4fb50EIlzb")
    public static let pastedImage_4: ImageAsset = .init(playId: "3e6a3db74af0aey8TRL")
}

public class ImageAsset {
    var playId: String

    init(playId: String) {
        self.playId = playId
    }

    public var uiImage: UIImage {
        if let _uiImage { return _uiImage }
        let img: UIImage = RuntimeEngine?.getImageAssetUIImage(playId: playId) ?? .init()
        _uiImage = img
        return img
    }
    weak private var _uiImage: UIImage?
}
