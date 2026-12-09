import SwiftUI

public enum BrandAssetName: String, CaseIterable, Sendable {
    case brandLogo = "BrandLogo"
    case qiankunjieMark = "QiankunjieMark"
    case wechatSource = "WechatSource"
    case emptyLibraryLight = "EmptyLibraryLight"
    case emptyLibraryDark = "EmptyLibraryDark"

    public var image: Image {
        Image(rawValue, bundle: .main)
    }

    public var accessibilityLabel: String {
        switch self {
        case .brandLogo, .qiankunjieMark:
            "乾坤戒"
        case .wechatSource:
            "微信"
        case .emptyLibraryLight, .emptyLibraryDark:
            "资料库为空"
        }
    }
}
