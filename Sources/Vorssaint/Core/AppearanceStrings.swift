// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

struct AppearanceStrings {
    let label: String
    let system: String
    let light: String
    let dark: String
    let liquidGlass: String
    let panelAccent: String
    let accentLime: String
    let accentAmber: String
    let accentCyan: String
    let accentMagenta: String
    let accentIce: String
}

extension FeatureStrings {
    static func appearance(_ language: AppLanguage) -> AppearanceStrings {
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

extension AppearanceStrings {
    static let enUS = AppearanceStrings(
        label: "Appearance",
        system: "System",
        light: "Light",
        dark: "Dark",
        liquidGlass: "Liquid Glass",
        panelAccent: "Panel accent",
        accentLime: "Lime",
        accentAmber: "Amber",
        accentCyan: "Cyan",
        accentMagenta: "Magenta",
        accentIce: "Ice"
    )

    static let nl = AppearanceStrings(
        label: "Weergave",
        system: "Systeem",
        light: "Licht",
        dark: "Donker",
        liquidGlass: "Liquid Glass",
        panelAccent: "Paneelaccent",
        accentLime: "Limoen",
        accentAmber: "Amber",
        accentCyan: "Cyaan",
        accentMagenta: "Magenta",
        accentIce: "IJs"
    )

    static let ptBR = AppearanceStrings(
        label: "Aparência",
        system: "Sistema",
        light: "Clara",
        dark: "Escura",
        liquidGlass: "Liquid Glass",
        panelAccent: "Cor de destaque do painel",
        accentLime: "Lima",
        accentAmber: "Âmbar",
        accentCyan: "Ciano",
        accentMagenta: "Magenta",
        accentIce: "Gelo"
    )

    static let tr = AppearanceStrings(
        label: "Görünüm",
        system: "Sistem",
        light: "Açık",
        dark: "Koyu",
        liquidGlass: "Liquid Glass",
        panelAccent: "Panel vurgusu",
        accentLime: "Misket",
        accentAmber: "Kehribar",
        accentCyan: "Camgöbeği",
        accentMagenta: "Eflatun",
        accentIce: "Buz"
    )

    static let ru = AppearanceStrings(
        label: "Оформление",
        system: "Системное",
        light: "Светлое",
        dark: "Тёмное",
        liquidGlass: "Liquid Glass",
        panelAccent: "Акцент панели",
        accentLime: "Лайм",
        accentAmber: "Янтарный",
        accentCyan: "Бирюзовый",
        accentMagenta: "Маджента",
        accentIce: "Лёд"
    )

    static let es = AppearanceStrings(
        label: "Apariencia",
        system: "Sistema",
        light: "Clara",
        dark: "Oscura",
        liquidGlass: "Liquid Glass",
        panelAccent: "Acento del panel",
        accentLime: "Lima",
        accentAmber: "Ámbar",
        accentCyan: "Cian",
        accentMagenta: "Magenta",
        accentIce: "Hielo"
    )

    static let ca = AppearanceStrings(
        label: "Aspecte",
        system: "Sistema",
        light: "Clar",
        dark: "Fosc",
        liquidGlass: "Liquid Glass",
        panelAccent: "Accent del tauler",
        accentLime: "Llima",
        accentAmber: "Ambre",
        accentCyan: "Cian",
        accentMagenta: "Magenta",
        accentIce: "Gel"
    )

    static let sk = AppearanceStrings(
        label: "Vzhľad",
        system: "Systémový",
        light: "Svetlý",
        dark: "Tmavý",
        liquidGlass: "Liquid Glass",
        panelAccent: "Akcent panela",
        accentLime: "Limetková",
        accentAmber: "Jantárová",
        accentCyan: "Azúrová",
        accentMagenta: "Purpurová",
        accentIce: "Ľad"
    )

    static let cs = AppearanceStrings(
        label: "Vzhled",
        system: "Systémový",
        light: "Světlý",
        dark: "Tmavý",
        liquidGlass: "Liquid Glass",
        panelAccent: "Akcent panelu",
        accentLime: "Limetková",
        accentAmber: "Jantarová",
        accentCyan: "Azurová",
        accentMagenta: "Purpurová",
        accentIce: "Led"
    )

    static let de = AppearanceStrings(
        label: "Erscheinungsbild",
        system: "System",
        light: "Hell",
        dark: "Dunkel",
        liquidGlass: "Liquid Glass",
        panelAccent: "Panel-Akzent",
        accentLime: "Limette",
        accentAmber: "Bernstein",
        accentCyan: "Cyan",
        accentMagenta: "Magenta",
        accentIce: "Eis"
    )

    static let fr = AppearanceStrings(
        label: "Apparence",
        system: "Système",
        light: "Clair",
        dark: "Sombre",
        liquidGlass: "Liquid Glass",
        panelAccent: "Accent du panneau",
        accentLime: "Citron vert",
        accentAmber: "Ambre",
        accentCyan: "Cyan",
        accentMagenta: "Magenta",
        accentIce: "Glace"
    )

    static let it = AppearanceStrings(
        label: "Aspetto",
        system: "Sistema",
        light: "Chiaro",
        dark: "Scuro",
        liquidGlass: "Liquid Glass",
        panelAccent: "Accento del pannello",
        accentLime: "Lime",
        accentAmber: "Ambra",
        accentCyan: "Ciano",
        accentMagenta: "Magenta",
        accentIce: "Ghiaccio"
    )

    static let ja = AppearanceStrings(
        label: "外観",
        system: "システム",
        light: "ライト",
        dark: "ダーク",
        liquidGlass: "Liquid Glass",
        panelAccent: "パネルのアクセント",
        accentLime: "ライム",
        accentAmber: "アンバー",
        accentCyan: "シアン",
        accentMagenta: "マゼンタ",
        accentIce: "アイス"
    )

    static let ko = AppearanceStrings(
        label: "외관",
        system: "시스템",
        light: "밝게",
        dark: "어둡게",
        liquidGlass: "Liquid Glass",
        panelAccent: "패널 강조색",
        accentLime: "라임",
        accentAmber: "앰버",
        accentCyan: "시안",
        accentMagenta: "마젠타",
        accentIce: "아이스"
    )

    static let zhHans = AppearanceStrings(
        label: "外观",
        system: "跟随系统",
        light: "浅色",
        dark: "深色",
        liquidGlass: "Liquid Glass",
        panelAccent: "面板强调色",
        accentLime: "青柠",
        accentAmber: "琥珀",
        accentCyan: "青色",
        accentMagenta: "洋红",
        accentIce: "冰蓝"
    )

    static let zhTW = AppearanceStrings(
        label: "外觀",
        system: "跟隨系統",
        light: "淺色",
        dark: "深色",
        liquidGlass: "Liquid Glass",
        panelAccent: "面板強調色",
        accentLime: "萊姆",
        accentAmber: "琥珀",
        accentCyan: "青色",
        accentMagenta: "洋紅",
        accentIce: "冰藍"
    )

    static let zhHK = AppearanceStrings(
        label: "外觀",
        system: "跟隨系統",
        light: "淺色",
        dark: "深色",
        liquidGlass: "Liquid Glass",
        panelAccent: "面板強調色",
        accentLime: "青檸",
        accentAmber: "琥珀",
        accentCyan: "青色",
        accentMagenta: "洋紅",
        accentIce: "冰藍"
    )
    static let uk = AppearanceStrings(
        label: "Вигляд",
        system: "Система",
        light: "Світлий",
        dark: "Темний",
        liquidGlass: "Liquid Glass",
        panelAccent: "Акцент панелі",
        accentLime: "Лайм",
        accentAmber: "Бурштиновий",
        accentCyan: "Бірюзовий",
        accentMagenta: "Маджента",
        accentIce: "Лід"
    )
}

extension PanelAccent {
    func title(_ strings: AppearanceStrings) -> String {
        switch self {
        case .lime: return strings.accentLime
        case .amber: return strings.accentAmber
        case .cyan: return strings.accentCyan
        case .magenta: return strings.accentMagenta
        case .ice: return strings.accentIce
        }
    }
}
