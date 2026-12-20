// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

/// Short HUD labels for the System popover grid (shown uppercase). Full names
/// stay in the tooltips (`memoryCompressed`, `memoryCachedFiles`, `memorySwapUsed`).
struct SystemHUDStrings {
    let compressed: String
    let cached: String
    let swap: String
}

extension FeatureStrings {
    static func systemHUD(_ language: AppLanguage) -> SystemHUDStrings {
        switch language {
        case .enUS: return .enUS
        case .nl: return .nl
        case .ptBR: return .ptBR
        case .tr: return .tr
        case .ru: return .ru
        case .es: return .es
        case .ca: return .ca
        case .sk: return .sk
        case .cs: return .cs
        case .de: return .de
        case .fr: return .fr
        case .it: return .it
        case .ja: return .ja
        case .ko: return .ko
        case .zhHans: return .zhHans
        case .zhTW: return .zhTW
        case .zhHK: return .zhHK
        case .uk: return .uk
        }
    }
}

extension SystemHUDStrings {
    static let enUS = SystemHUDStrings(
        compressed: "Compressed",
        cached: "Cached",
        swap: "Swap"
    )

    static let nl = SystemHUDStrings(
        compressed: "Compressie",
        cached: "Cache",
        swap: "Swap"
    )

    static let ptBR = SystemHUDStrings(
        compressed: "Comprimida",
        cached: "Cache",
        swap: "Swap"
    )

    static let tr = SystemHUDStrings(
        compressed: "Sıkıştırma",
        cached: "Önbellek",
        swap: "Takas"
    )

    static let ru = SystemHUDStrings(
        compressed: "Сжатая",
        cached: "Кэш",
        swap: "Подкачка"
    )

    static let es = SystemHUDStrings(
        compressed: "Comprimida",
        cached: "Caché",
        swap: "Swap"
    )

    static let ca = SystemHUDStrings(
        compressed: "Comprimida",
        cached: "Cau",
        swap: "Intercanvi"
    )

    static let sk = SystemHUDStrings(
        compressed: "Stlačená",
        cached: "Cache",
        swap: "Odkladanie"
    )

    static let cs = SystemHUDStrings(
        compressed: "Komprese",
        cached: "Mezipaměť",
        swap: "Odkládání"
    )

    static let de = SystemHUDStrings(
        compressed: "Komprimiert",
        cached: "Cache",
        swap: "Swap"
    )

    static let fr = SystemHUDStrings(
        compressed: "Compressée",
        cached: "Cache",
        swap: "Swap"
    )

    static let it = SystemHUDStrings(
        compressed: "Compressa",
        cached: "Cache",
        swap: "Swap"
    )

    static let ja = SystemHUDStrings(
        compressed: "圧縮",
        cached: "キャッシュ",
        swap: "スワップ"
    )

    static let ko = SystemHUDStrings(
        compressed: "압축",
        cached: "캐시",
        swap: "스왑"
    )

    static let zhHans = SystemHUDStrings(
        compressed: "已压缩",
        cached: "缓存",
        swap: "交换"
    )

    static let zhTW = SystemHUDStrings(
        compressed: "已壓縮",
        cached: "快取",
        swap: "置換"
    )

    static let zhHK = SystemHUDStrings(
        compressed: "已壓縮",
        cached: "快取",
        swap: "置換"
    )

    static let uk = SystemHUDStrings(
        compressed: "Стиснута",
        cached: "Кеш",
        swap: "Підкачка"
    )
}
