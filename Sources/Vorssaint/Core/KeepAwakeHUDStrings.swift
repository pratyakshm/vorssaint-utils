// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

/// Short HUD labels for the Keep Awake popover grid (shown uppercase).
struct KeepAwakeHUDStrings {
    let ends: String
    let started: String
    let mode: String
    let timed: String
    let auto: String
    let on: String
    let off: String
    let lid: String
    let display: String
    let jiggle: String
}

extension FeatureStrings {
    static func keepAwakeHUD(_ language: AppLanguage) -> KeepAwakeHUDStrings {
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

extension KeepAwakeHUDStrings {
    static let enUS = KeepAwakeHUDStrings(
        ends: "Ends",
        started: "Started",
        mode: "Mode",
        timed: "Timed",
        auto: "Auto",
        on: "On",
        off: "Off",
        lid: "Lid",
        display: "Display",
        jiggle: "Jiggle"
    )

    static let nl = KeepAwakeHUDStrings(
        ends: "Eindigt",
        started: "Gestart",
        mode: "Modus",
        timed: "Timer",
        auto: "Auto",
        on: "Aan",
        off: "Uit",
        lid: "Deksel",
        display: "Scherm",
        jiggle: "Beweeg"
    )

    static let ptBR = KeepAwakeHUDStrings(
        ends: "Termina",
        started: "Iniciado",
        mode: "Modo",
        timed: "Tempo",
        auto: "Auto",
        on: "Lig.",
        off: "Desl.",
        lid: "Tampa",
        display: "Tela",
        jiggle: "Mover"
    )

    static let tr = KeepAwakeHUDStrings(
        ends: "Biter",
        started: "Başladı",
        mode: "Mod",
        timed: "Süreli",
        auto: "Otomatik",
        on: "Açık",
        off: "Kapalı",
        lid: "Kapak",
        display: "Ekran",
        jiggle: "Kıpırdat"
    )

    static let ru = KeepAwakeHUDStrings(
        ends: "Конец",
        started: "Начало",
        mode: "Режим",
        timed: "Таймер",
        auto: "Авто",
        on: "Вкл.",
        off: "Выкл.",
        lid: "Крышка",
        display: "Экран",
        jiggle: "Мышь"
    )

    static let es = KeepAwakeHUDStrings(
        ends: "Termina",
        started: "Inicio",
        mode: "Modo",
        timed: "Tiempo",
        auto: "Auto",
        on: "Act.",
        off: "Des.",
        lid: "Tapa",
        display: "Pantalla",
        jiggle: "Mover"
    )

    static let ca = KeepAwakeHUDStrings(
        ends: "Acaba",
        started: "Inici",
        mode: "Mode",
        timed: "Temps",
        auto: "Auto",
        on: "Act.",
        off: "Des.",
        lid: "Tapa",
        display: "Pantalla",
        jiggle: "Moure"
    )

    static let sk = KeepAwakeHUDStrings(
        ends: "Koniec",
        started: "Začiatok",
        mode: "Režim",
        timed: "Časovač",
        auto: "Auto",
        on: "Zap.",
        off: "Vyp.",
        lid: "Veko",
        display: "Displej",
        jiggle: "Myš"
    )

    static let cs = KeepAwakeHUDStrings(
        ends: "Konec",
        started: "Začátek",
        mode: "Režim",
        timed: "Časovač",
        auto: "Auto",
        on: "Zap.",
        off: "Vyp.",
        lid: "Víko",
        display: "Displej",
        jiggle: "Myš"
    )

    static let de = KeepAwakeHUDStrings(
        ends: "Ende",
        started: "Start",
        mode: "Modus",
        timed: "Timer",
        auto: "Auto",
        on: "An",
        off: "Aus",
        lid: "Deckel",
        display: "Display",
        jiggle: "Maus"
    )

    static let fr = KeepAwakeHUDStrings(
        ends: "Fin",
        started: "Début",
        mode: "Mode",
        timed: "Minuté",
        auto: "Auto",
        on: "Actif",
        off: "Inactif",
        lid: "Capot",
        display: "Écran",
        jiggle: "Souris"
    )

    static let it = KeepAwakeHUDStrings(
        ends: "Fine",
        started: "Inizio",
        mode: "Modo",
        timed: "A tempo",
        auto: "Auto",
        on: "On",
        off: "Off",
        lid: "Coperchio",
        display: "Display",
        jiggle: "Mouse"
    )

    static let ja = KeepAwakeHUDStrings(
        ends: "終了",
        started: "開始",
        mode: "モード",
        timed: "タイマー",
        auto: "自動",
        on: "オン",
        off: "オフ",
        lid: "蓋",
        display: "ディスプレイ",
        jiggle: "マウス"
    )

    static let ko = KeepAwakeHUDStrings(
        ends: "종료",
        started: "시작",
        mode: "모드",
        timed: "타이머",
        auto: "자동",
        on: "켬",
        off: "끔",
        lid: "덮개",
        display: "디스플레이",
        jiggle: "마우스"
    )

    static let zhHans = KeepAwakeHUDStrings(
        ends: "结束",
        started: "开始",
        mode: "模式",
        timed: "定时",
        auto: "自动",
        on: "开",
        off: "关",
        lid: "盖子",
        display: "显示器",
        jiggle: "鼠标"
    )

    static let zhTW = KeepAwakeHUDStrings(
        ends: "結束",
        started: "開始",
        mode: "模式",
        timed: "定時",
        auto: "自動",
        on: "開",
        off: "關",
        lid: "上蓋",
        display: "顯示器",
        jiggle: "滑鼠"
    )

    static let zhHK = KeepAwakeHUDStrings(
        ends: "結束",
        started: "開始",
        mode: "模式",
        timed: "定時",
        auto: "自動",
        on: "開",
        off: "關",
        lid: "上蓋",
        display: "顯示器",
        jiggle: "滑鼠"
    )

    static let uk = KeepAwakeHUDStrings(
        ends: "Кінець",
        started: "Початок",
        mode: "Режим",
        timed: "Таймер",
        auto: "Авто",
        on: "Вкл.",
        off: "Вимк.",
        lid: "Кришка",
        display: "Екран",
        jiggle: "Миша"
    )
}
