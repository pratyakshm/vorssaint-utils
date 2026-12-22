// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

/// Short HUD labels for the Keep Awake popover grid (shown uppercase), and
/// what each cell means.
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
    /// Tooltip text for the cells whose settings have none of their own.
    let startedHelp: String
    let endsHelp: String
    let displayTitle: String
    let displayHelp: String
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
        jiggle: "Jiggle",
        startedHelp: "When this session began.",
        endsHelp: "When the Mac may sleep again. ∞ means it stays awake until you turn it off.",
        displayTitle: "Keep the display on",
        displayHelp: "The screen stays lit too. When off, it goes dark on its normal timer while the Mac keeps working."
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
        jiggle: "Beweeg",
        startedHelp: "Wanneer deze sessie begon.",
        endsHelp: "Wanneer de Mac weer mag sluimeren. ∞ betekent wakker tot je het uitzet.",
        displayTitle: "Beeldscherm aan houden",
        displayHelp: "Ook het scherm blijft aan. Indien uit, gaat het op de normale timer uit terwijl de Mac doorwerkt."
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
        jiggle: "Mover",
        startedHelp: "Quando esta sessão começou.",
        endsHelp: "Quando o Mac pode voltar a repousar. ∞ significa acordado até você desligar.",
        displayTitle: "Manter a tela ligada",
        displayHelp: "A tela também fica acesa. Desligado, ela apaga no tempo normal enquanto o Mac continua trabalhando."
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
        jiggle: "Kıpırdat",
        startedHelp: "Bu oturumun başladığı saat.",
        endsHelp: "Mac’in yeniden uyuyabileceği saat. ∞, siz kapatana kadar uyanık kalır demektir.",
        displayTitle: "Ekranı açık tut",
        displayHelp: "Ekran da açık kalır. Kapalıyken Mac çalışmayı sürdürür, ekran normal süresinde kararır."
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
        jiggle: "Мышь",
        startedHelp: "Когда начался этот сеанс.",
        endsHelp: "Когда Mac снова сможет уснуть. ∞ означает: до выключения вручную.",
        displayTitle: "Не выключать экран",
        displayHelp: "Экран тоже остаётся включённым. Если выключено, он гаснет по обычному таймеру, а Mac продолжает работать."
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
        jiggle: "Mover",
        startedHelp: "Cuándo empezó esta sesión.",
        endsHelp: "Cuándo podrá volver a dormir el Mac. ∞ significa activo hasta que lo apagues.",
        displayTitle: "Mantener la pantalla encendida",
        displayHelp: "La pantalla también sigue encendida. Si está desactivado, se apaga con su temporizador normal mientras el Mac sigue trabajando."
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
        jiggle: "Moure",
        startedHelp: "Quan ha començat aquesta sessió.",
        endsHelp: "Quan el Mac podrà tornar a dormir. ∞ vol dir actiu fins que l’aturis.",
        displayTitle: "Mantén la pantalla encesa",
        displayHelp: "La pantalla també continua encesa. Si està desactivat, s’apaga amb el temporitzador normal mentre el Mac continua treballant."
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
        jiggle: "Myš",
        startedHelp: "Kedy sa táto relácia začala.",
        endsHelp: "Kedy môže Mac opäť zaspať. ∞ znamená bdelý, kým to nevypnete.",
        displayTitle: "Nechať displej zapnutý",
        displayHelp: "Displej tiež ostane svietiť. Keď je vypnuté, zhasne podľa bežného časovača a Mac pracuje ďalej."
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
        jiggle: "Myš",
        startedHelp: "Kdy tato relace začala.",
        endsHelp: "Kdy může Mac znovu usnout. ∞ znamená vzhůru, dokud to nevypnete.",
        displayTitle: "Nechat displej zapnutý",
        displayHelp: "Displej také zůstane svítit. Když je vypnuto, zhasne podle běžného časovače a Mac pracuje dál."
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
        jiggle: "Maus",
        startedHelp: "Wann diese Sitzung begann.",
        endsHelp: "Wann der Mac wieder schlafen darf. ∞ heißt wach, bis du es ausschaltest.",
        displayTitle: "Display eingeschaltet lassen",
        displayHelp: "Auch das Display bleibt an. Wenn aus, wird es nach der üblichen Zeit dunkel, während der Mac weiterarbeitet."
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
        jiggle: "Souris",
        startedHelp: "Heure de début de cette session.",
        endsHelp: "Quand le Mac pourra se remettre en veille. ∞ signifie éveillé jusqu’à l’arrêt manuel.",
        displayTitle: "Garder l’écran allumé",
        displayHelp: "L’écran reste aussi allumé. Désactivé, il s’éteint après son délai habituel pendant que le Mac continue de travailler."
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
        jiggle: "Mouse",
        startedHelp: "Quando è iniziata questa sessione.",
        endsHelp: "Quando il Mac potrà tornare in stop. ∞ significa attivo finché non lo spegni.",
        displayTitle: "Mantieni acceso lo schermo",
        displayHelp: "Anche lo schermo resta acceso. Se disattivato, si spegne con il normale timer mentre il Mac continua a lavorare."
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
        jiggle: "マウス",
        startedHelp: "このセッションを開始した時刻。",
        endsHelp: "Macが再びスリープできる時刻。∞はオフにするまで続きます。",
        displayTitle: "ディスプレイを点灯したままにする",
        displayHelp: "画面も点灯したままにします。オフの場合、Macは動作を続け、画面は通常の時間で消灯します。"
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
        jiggle: "마우스",
        startedHelp: "이 세션이 시작된 시각입니다.",
        endsHelp: "Mac이 다시 잠들 수 있는 시각입니다. ∞는 끌 때까지 깨어 있음을 뜻합니다.",
        displayTitle: "디스플레이 켜 두기",
        displayHelp: "화면도 켜진 상태로 둡니다. 끄면 Mac은 계속 작동하고 화면은 평소 시간에 꺼집니다."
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
        jiggle: "鼠标",
        startedHelp: "本次会话开始的时间。",
        endsHelp: "Mac 可以再次睡眠的时间。∞ 表示保持唤醒，直到你关闭。",
        displayTitle: "保持显示器开启",
        displayHelp: "屏幕也保持点亮。关闭后，Mac 继续工作，屏幕按正常时间熄灭。"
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
        jiggle: "滑鼠",
        startedHelp: "這次工作階段開始的時間。",
        endsHelp: "Mac 可以再次睡眠的時間。∞ 表示保持喚醒，直到你關閉。",
        displayTitle: "保持顯示器開啟",
        displayHelp: "螢幕也會保持點亮。關閉後，Mac 繼續工作，螢幕依正常時間熄滅。"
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
        jiggle: "滑鼠",
        startedHelp: "今次工作階段開始的時間。",
        endsHelp: "Mac 可以再次睡眠的時間。∞ 表示保持喚醒，直到你關閉。",
        displayTitle: "保持顯示器開啟",
        displayHelp: "螢幕也會保持點亮。關閉後，Mac 繼續工作，螢幕會按正常時間熄滅。"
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
        jiggle: "Миша",
        startedHelp: "Коли почався цей сеанс.",
        endsHelp: "Коли Mac знову зможе заснути. ∞ означає активний, доки ви не вимкнете.",
        displayTitle: "Не вимикати екран",
        displayHelp: "Екран теж лишається ввімкненим. Якщо вимкнено, він гасне за звичайним таймером, а Mac працює далі."
    )
}
