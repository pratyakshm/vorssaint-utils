// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

/// Short labels for the Windows and Mouse & Keys catalog tools where existing
/// catalogs have no concise title or merged-choice wording.
struct WindowsInputStrings {
    let dockClickAction: String
    let dockClickMinimize: String
    let dockClickHide: String
    let layoutShortcuts: String
    let commonLayouts: String
    let snapZones: String
    let quitProtectionProtect: String
    let quitProtectionBoth: String
    let scrollingLine: String
    let mouseButtonsTitle: String
    let mouseButtonsLine: String
    let pointerTitle: String
    let pointerLine: String
    let focusBehavior: String
    let focusRaise: String
    let focusAfterStop: String
    let focusImmediately: String
    let superKeyModifiers: String
    let manageSnippets: String
    let snippetCountFormat: String
}

extension FeatureStrings {
    static func windowsInput(_ language: AppLanguage) -> WindowsInputStrings {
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

extension WindowsInputStrings {
    static let enUS = WindowsInputStrings(
        dockClickAction: "Click on an active Dock icon",
        dockClickMinimize: "Minimize",
        dockClickHide: "Hide",
        layoutShortcuts: "Layout shortcuts",
        commonLayouts: "Common",
        snapZones: "Snap zones",
        quitProtectionProtect: "Protect",
        quitProtectionBoth: "⌘Q and ⌘W",
        scrollingLine: "Change scroll direction, smoothness and wheel speed.",
        mouseButtonsTitle: "Mouse buttons",
        mouseButtonsLine: "Map extra buttons, middle-click on the trackpad and filter double clicks.",
        pointerTitle: "Pointer",
        pointerLine: "Tune mouse acceleration, hover focus and jumping between displays.",
        focusBehavior: "When hovering a window",
        focusRaise: "Bring to front",
        focusAfterStop: "Focus when pointer stops",
        focusImmediately: "Focus right away",
        superKeyModifiers: "Modifiers pressed",
        manageSnippets: "Manage snippets",
        snippetCountFormat: "%d snippets"
    )

    static let nl = WindowsInputStrings(
        dockClickAction: "Klik op een actief Dock-symbool",
        dockClickMinimize: "Minimaliseer",
        dockClickHide: "Verberg",
        layoutShortcuts: "Indelingssneltoetsen",
        commonLayouts: "Veelgebruikt",
        snapZones: "Uitlijnzones",
        quitProtectionProtect: "Bescherm",
        quitProtectionBoth: "⌘Q en ⌘W",
        scrollingLine: "Pas scrollrichting, vloeiend scrollen en wielsnelheid aan.",
        mouseButtonsTitle: "Muisknoppen",
        mouseButtonsLine: "Wijs extra knoppen toe, middelklik op het trackpad en filter dubbelklikken.",
        pointerTitle: "Aanwijzer",
        pointerLine: "Stel muisversnelling, focus onder de aanwijzer en springen tussen schermen in.",
        focusBehavior: "Bij aanwijzen van een venster",
        focusRaise: "Breng naar voren",
        focusAfterStop: "Focus zodra aanwijzer stopt",
        focusImmediately: "Focus direct",
        superKeyModifiers: "Ingedrukte wijzigingstoetsen",
        manageSnippets: "Beheer fragmenten",
        snippetCountFormat: "%d fragmenten"
    )

    static let ptBR = WindowsInputStrings(
        dockClickAction: "Clique no ícone ativo do Dock",
        dockClickMinimize: "Minimizar",
        dockClickHide: "Ocultar",
        layoutShortcuts: "Atalhos de layout",
        commonLayouts: "Comuns",
        snapZones: "Zonas de encaixe",
        quitProtectionProtect: "Proteger",
        quitProtectionBoth: "⌘Q e ⌘W",
        scrollingLine: "Ajuste direção, suavidade e velocidade da rolagem.",
        mouseButtonsTitle: "Botões do mouse",
        mouseButtonsLine: "Mapeie botões extras, clique do meio no trackpad e filtre cliques duplos.",
        pointerTitle: "Ponteiro",
        pointerLine: "Ajuste aceleração do mouse, foco ao passar e salto entre monitores.",
        focusBehavior: "Ao passar sobre uma janela",
        focusRaise: "Trazer para frente",
        focusAfterStop: "Focar quando o ponteiro parar",
        focusImmediately: "Focar imediatamente",
        superKeyModifiers: "Modificadores pressionados",
        manageSnippets: "Gerenciar snippets",
        snippetCountFormat: "%d snippets"
    )

    static let tr = WindowsInputStrings(
        dockClickAction: "Etkin Dock simgesine tıklama",
        dockClickMinimize: "Simge durumuna küçült",
        dockClickHide: "Gizle",
        layoutShortcuts: "Düzen kestirmeleri",
        commonLayouts: "Yaygın",
        snapZones: "Yerleştirme bölgeleri",
        quitProtectionProtect: "Koru",
        quitProtectionBoth: "⌘Q ve ⌘W",
        scrollingLine: "Kaydırma yönünü, akıcılığını ve tekerlek hızını değiştirin.",
        mouseButtonsTitle: "Fare düğmeleri",
        mouseButtonsLine: "Ek düğmeleri atayın, izleme dörtgeninde orta tıklayın ve çift tıklamaları filtreleyin.",
        pointerTitle: "İşaretçi",
        pointerLine: "Fare ivmesini, üzerine gelince odaklanmayı ve ekranlar arası geçişi ayarlayın.",
        focusBehavior: "Pencere üzerine gelindiğinde",
        focusRaise: "Öne getir",
        focusAfterStop: "İşaretçi durduğunda odakla",
        focusImmediately: "Hemen odakla",
        superKeyModifiers: "Basılan değiştiriciler",
        manageSnippets: "Parçacıkları yönet",
        snippetCountFormat: "%d parçacık"
    )

    static let ru = WindowsInputStrings(
        dockClickAction: "Щелчок по активному значку в Dock",
        dockClickMinimize: "Свернуть",
        dockClickHide: "Скрыть",
        layoutShortcuts: "Сочетания раскладки",
        commonLayouts: "Основные",
        snapZones: "Зоны привязки",
        quitProtectionProtect: "Защищать",
        quitProtectionBoth: "⌘Q и ⌘W",
        scrollingLine: "Настройте направление, плавность и скорость прокрутки колёсиком.",
        mouseButtonsTitle: "Кнопки мыши",
        mouseButtonsLine: "Назначьте боковые и лишние кнопки, среднюю кнопку на трекпаде и фильтр двойных щелчков.",
        pointerTitle: "Указатель",
        pointerLine: "Настройте ускорение мыши, фокус по наведению и переход между дисплеями.",
        focusBehavior: "При наведении на окно",
        focusRaise: "Выводить на передний план",
        focusAfterStop: "Фокус после остановки указателя",
        focusImmediately: "Фокус сразу",
        superKeyModifiers: "Нажимаемые модификаторы",
        manageSnippets: "Управление фрагментами",
        snippetCountFormat: "%d фрагм."
    )

    static let es = WindowsInputStrings(
        dockClickAction: "Clic en un icono activo del Dock",
        dockClickMinimize: "Minimizar",
        dockClickHide: "Ocultar",
        layoutShortcuts: "Atajos de diseño",
        commonLayouts: "Comunes",
        snapZones: "Zonas de ajuste",
        quitProtectionProtect: "Proteger",
        quitProtectionBoth: "⌘Q y ⌘W",
        scrollingLine: "Cambia la dirección, suavidad y velocidad de desplazamiento.",
        mouseButtonsTitle: "Botones del ratón",
        mouseButtonsLine: "Asigna botones extra, clic central en el trackpad y filtra clics dobles.",
        pointerTitle: "Puntero",
        pointerLine: "Ajusta la aceleración del ratón, el foco al pasar y el salto entre pantallas.",
        focusBehavior: "Al pasar sobre una ventana",
        focusRaise: "Traer al frente",
        focusAfterStop: "Enfocar al detener el puntero",
        focusImmediately: "Enfocar al instante",
        superKeyModifiers: "Modificadores pulsados",
        manageSnippets: "Gestionar fragmentos",
        snippetCountFormat: "%d fragmentos"
    )

    static let ca = WindowsInputStrings(
        dockClickAction: "Clic en una icona activa del Dock",
        dockClickMinimize: "Minimitza",
        dockClickHide: "Oculta",
        layoutShortcuts: "Dreceres de disposició",
        commonLayouts: "Habituals",
        snapZones: "Zones d’ancoratge",
        quitProtectionProtect: "Protegeix",
        quitProtectionBoth: "⌘Q i ⌘W",
        scrollingLine: "Canvia la direcció, la suavitat i la velocitat del desplaçament.",
        mouseButtonsTitle: "Botons del ratolí",
        mouseButtonsLine: "Assigna botons addicionals, clic central al trackpad i filtra clics dobles.",
        pointerTitle: "Punter",
        pointerLine: "Ajusta l’acceleració del ratolí, el focus en passar i el salt entre pantalles.",
        focusBehavior: "En passar sobre una finestra",
        focusRaise: "Porta al davant",
        focusAfterStop: "Enfoca quan el punter s’aturi",
        focusImmediately: "Enfoca immediatament",
        superKeyModifiers: "Modificadors premuts",
        manageSnippets: "Gestiona fragments",
        snippetCountFormat: "%d fragments"
    )

    static let sk = WindowsInputStrings(
        dockClickAction: "Kliknutie na aktívnu ikonu v Docku",
        dockClickMinimize: "Minimalizovať",
        dockClickHide: "Skryť",
        layoutShortcuts: "Skratky rozloženia",
        commonLayouts: "Bežné",
        snapZones: "Zóny prichytenia",
        quitProtectionProtect: "Chrániť",
        quitProtectionBoth: "⌘Q a ⌘W",
        scrollingLine: "Upravte smer, plynulosť a rýchlosť posúvania kolieskom.",
        mouseButtonsTitle: "Tlačidlá myši",
        mouseButtonsLine: "Priraďte ďalšie tlačidlá, stredné kliknutie na trackpade a filter dvojklikov.",
        pointerTitle: "Kurzor",
        pointerLine: "Nastavte zrýchlenie myši, zameranie pod kurzorom a presun medzi displejmi.",
        focusBehavior: "Pri prejdení na okno",
        focusRaise: "Preniesť do popredia",
        focusAfterStop: "Zamerať po zastavení kurzora",
        focusImmediately: "Zamerať okamžite",
        superKeyModifiers: "Stlačené modifikátory",
        manageSnippets: "Spravovať úryvky",
        snippetCountFormat: "%d úryvkov"
    )

    static let cs = WindowsInputStrings(
        dockClickAction: "Kliknutí na aktivní ikonu v Docku",
        dockClickMinimize: "Minimalizovat",
        dockClickHide: "Skrýt",
        layoutShortcuts: "Zkratky rozložení",
        commonLayouts: "Běžné",
        snapZones: "Zóny přichycení",
        quitProtectionProtect: "Chránit",
        quitProtectionBoth: "⌘Q a ⌘W",
        scrollingLine: "Upravte směr, plynulost a rychlost posouvání kolečkem.",
        mouseButtonsTitle: "Tlačítka myši",
        mouseButtonsLine: "Přiřaďte další tlačítka, prostřední klik na trackpadu a filtr dvojkliků.",
        pointerTitle: "Kurzor",
        pointerLine: "Nastavte zrychlení myši, zaměření pod kurzorem a přesun mezi displeji.",
        focusBehavior: "Při najetí na okno",
        focusRaise: "Přenést do popředí",
        focusAfterStop: "Zaměřit po zastavení kurzoru",
        focusImmediately: "Zaměřit okamžitě",
        superKeyModifiers: "Stisknuté modifikátory",
        manageSnippets: "Spravovat úryvky",
        snippetCountFormat: "%d úryvků"
    )

    static let de = WindowsInputStrings(
        dockClickAction: "Klick auf aktives Dock-Symbol",
        dockClickMinimize: "Minimieren",
        dockClickHide: "Ausblenden",
        layoutShortcuts: "Layout-Kürzel",
        commonLayouts: "Häufige",
        snapZones: "Einrastzonen",
        quitProtectionProtect: "Schützen",
        quitProtectionBoth: "⌘Q und ⌘W",
        scrollingLine: "Scrollrichtung, sanftes Scrollen und Radgeschwindigkeit anpassen.",
        mouseButtonsTitle: "Maustasten",
        mouseButtonsLine: "Zusatztasten belegen, Mittelklick auf dem Trackpad und Doppelklicks filtern.",
        pointerTitle: "Zeiger",
        pointerLine: "Mausbeschleunigung, Fokus unter dem Zeiger und Wechsel zwischen Displays anpassen.",
        focusBehavior: "Beim Zeigen auf ein Fenster",
        focusRaise: "Nach vorne bringen",
        focusAfterStop: "Fokussieren, wenn der Zeiger stoppt",
        focusImmediately: "Sofort fokussieren",
        superKeyModifiers: "Gedrückte Sondertasten",
        manageSnippets: "Textbausteine verwalten",
        snippetCountFormat: "%d Bausteine"
    )

    static let fr = WindowsInputStrings(
        dockClickAction: "Clic sur une icône active du Dock",
        dockClickMinimize: "Réduire",
        dockClickHide: "Masquer",
        layoutShortcuts: "Raccourcis de disposition",
        commonLayouts: "Courants",
        snapZones: "Zones d’ancrage",
        quitProtectionProtect: "Protéger",
        quitProtectionBoth: "⌘Q et ⌘W",
        scrollingLine: "Modifiez le sens, la fluidité et la vitesse de défilement.",
        mouseButtonsTitle: "Boutons de la souris",
        mouseButtonsLine: "Configurez les boutons supplémentaires, le clic central au trackpad et le filtre de doubles clics.",
        pointerTitle: "Pointeur",
        pointerLine: "Réglez l’accélération de la souris, le focus au survol et le saut d’écran.",
        focusBehavior: "Au survol d’une fenêtre",
        focusRaise: "Mettre au premier plan",
        focusAfterStop: "Activer à l’arrêt du pointeur",
        focusImmediately: "Activer immédiatement",
        superKeyModifiers: "Modificateurs simulés",
        manageSnippets: "Gérer les extraits",
        snippetCountFormat: "%d extraits"
    )

    static let it = WindowsInputStrings(
        dockClickAction: "Clic su un’icona attiva nel Dock",
        dockClickMinimize: "Riduci a icona",
        dockClickHide: "Nascondi",
        layoutShortcuts: "Scorciatoie layout",
        commonLayouts: "Comuni",
        snapZones: "Zone di aggancio",
        quitProtectionProtect: "Proteggi",
        quitProtectionBoth: "⌘Q e ⌘W",
        scrollingLine: "Cambia direzione, fluidità e velocità dello scorrimento.",
        mouseButtonsTitle: "Pulsanti del mouse",
        mouseButtonsLine: "Assegna pulsanti extra, clic centrale sul trackpad e filtra i doppi clic.",
        pointerTitle: "Puntatore",
        pointerLine: "Regola accelerazione del mouse, focus al passaggio e salto tra schermi.",
        focusBehavior: "Al passaggio su una finestra",
        focusRaise: "Porta in primo piano",
        focusAfterStop: "Attiva quando il puntatore si ferma",
        focusImmediately: "Attiva subito",
        superKeyModifiers: "Modificatori premuti",
        manageSnippets: "Gestisci snippet",
        snippetCountFormat: "%d snippet"
    )

    static let ja = WindowsInputStrings(
        dockClickAction: "アクティブなDockアイコンをクリック",
        dockClickMinimize: "しまう",
        dockClickHide: "隠す",
        layoutShortcuts: "配置ショートカット",
        commonLayouts: "よく使う配置",
        snapZones: "スナップ領域",
        quitProtectionProtect: "保護対象",
        quitProtectionBoth: "⌘Qと⌘W",
        scrollingLine: "スクロール方向、滑らかさ、ホイール速度を調整します。",
        mouseButtonsTitle: "マウスボタン",
        mouseButtonsLine: "追加ボタンの割り当て、トラックパッドの中クリック、二重クリック防止を設定します。",
        pointerTitle: "ポインタ",
        pointerLine: "マウスの加速、ホバー時のフォーカス、ディスプレイ間移動を調整します。",
        focusBehavior: "ウインドウ上にポインタを置いたとき",
        focusRaise: "前面に出す",
        focusAfterStop: "ポインタが止まったらフォーカス",
        focusImmediately: "すぐにフォーカス",
        superKeyModifiers: "押される修飾キー",
        manageSnippets: "スニペットを管理",
        snippetCountFormat: "%d件"
    )

    static let ko = WindowsInputStrings(
        dockClickAction: "활성 Dock 아이콘 클릭",
        dockClickMinimize: "최소화",
        dockClickHide: "가리기",
        layoutShortcuts: "배치 단축키",
        commonLayouts: "자주 사용",
        snapZones: "스냅 영역",
        quitProtectionProtect: "보호 대상",
        quitProtectionBoth: "⌘Q 및 ⌘W",
        scrollingLine: "스크롤 방향, 부드러움 및 휠 속도를 조절합니다.",
        mouseButtonsTitle: "마우스 버튼",
        mouseButtonsLine: "추가 버튼 단축키, 트랙패드 가운데 클릭 및 중복 클릭 필터를 설정합니다.",
        pointerTitle: "포인터",
        pointerLine: "마우스 가속, 호버 포커스 및 디스플레이 이동을 조절합니다.",
        focusBehavior: "윈도우 위에 올렸을 때",
        focusRaise: "앞으로 가져오기",
        focusAfterStop: "포인터가 멈추면 포커스",
        focusImmediately: "즉시 포커스",
        superKeyModifiers: "눌리는 보조 키",
        manageSnippets: "스니펫 관리",
        snippetCountFormat: "%d개"
    )

    static let uk = WindowsInputStrings(
        dockClickAction: "Клацання по активному значку в Dock",
        dockClickMinimize: "Згорнути",
        dockClickHide: "Сховати",
        layoutShortcuts: "Скорочення розкладки",
        commonLayouts: "Основні",
        snapZones: "Зони прикріплення",
        quitProtectionProtect: "Захищати",
        quitProtectionBoth: "⌘Q і ⌘W",
        scrollingLine: "Налаштуйте напрямок, плавність і швидкість прокручування коліщатком.",
        mouseButtonsTitle: "Кнопки миші",
        mouseButtonsLine: "Призначте додаткові кнопки, середнє клацання на трекпеді та фільтр подвійних клацань.",
        pointerTitle: "Вказівник",
        pointerLine: "Налаштуйте прискорення миші, фокус за наведенням і перехід між дисплеями.",
        focusBehavior: "Під час наведення на вікно",
        focusRaise: "Виводити на передній план",
        focusAfterStop: "Фокус після зупинки вказівника",
        focusImmediately: "Фокус одразу",
        superKeyModifiers: "Натиснуті модифікатори",
        manageSnippets: "Керування фрагментами",
        snippetCountFormat: "%d фрагм."
    )

    static let zhHans = WindowsInputStrings(
        dockClickAction: "点击活跃的 Dock 图标",
        dockClickMinimize: "最小化",
        dockClickHide: "隐藏",
        layoutShortcuts: "布局快捷键",
        commonLayouts: "常用",
        snapZones: "贴靠区域",
        quitProtectionProtect: "保护",
        quitProtectionBoth: "⌘Q 和 ⌘W",
        scrollingLine: "调整滚轮方向、平滑度与滚动速度。",
        mouseButtonsTitle: "鼠标按键",
        mouseButtonsLine: "映射侧键和额外按键、触控板中键点击及防误触连击。",
        pointerTitle: "指针",
        pointerLine: "调整鼠标加速、悬停聚焦与跨显示器跳转。",
        focusBehavior: "指针悬停在窗口上时",
        focusRaise: "置于最前",
        focusAfterStop: "指针停下后聚焦",
        focusImmediately: "立即聚焦",
        superKeyModifiers: "模拟按下的修饰键",
        manageSnippets: "管理片段",
        snippetCountFormat: "%d 个片段"
    )

    static let zhTW = WindowsInputStrings(
        dockClickAction: "點擊使用中的 Dock 圖示",
        dockClickMinimize: "縮到最小",
        dockClickHide: "隱藏",
        layoutShortcuts: "排列快速鍵",
        commonLayouts: "常用",
        snapZones: "貼齊區域",
        quitProtectionProtect: "保護",
        quitProtectionBoth: "⌘Q 與 ⌘W",
        scrollingLine: "調整滾輪方向、平滑度與捲動速度。",
        mouseButtonsTitle: "滑鼠按鍵",
        mouseButtonsLine: "對應額外按鍵、觸控式軌跡板中鍵點擊與連點過濾。",
        pointerTitle: "指標",
        pointerLine: "調整滑鼠加速、游標聚焦與跨顯示器跳轉。",
        focusBehavior: "指標停在視窗上時",
        focusRaise: "移到最前",
        focusAfterStop: "指標停下後聚焦",
        focusImmediately: "立即聚焦",
        superKeyModifiers: "模擬按下的變更鍵",
        manageSnippets: "管理片段",
        snippetCountFormat: "%d 個片段"
    )

    static let zhHK = WindowsInputStrings(
        dockClickAction: "點按使用中的 Dock 圖示",
        dockClickMinimize: "縮至最小",
        dockClickHide: "隱藏",
        layoutShortcuts: "排列快捷鍵",
        commonLayouts: "常用",
        snapZones: "貼齊區域",
        quitProtectionProtect: "保護",
        quitProtectionBoth: "⌘Q 與 ⌘W",
        scrollingLine: "調整滾輪方向、流暢度與捲動速度。",
        mouseButtonsTitle: "滑鼠按鍵",
        mouseButtonsLine: "對應額外按鍵、觸控板中鍵點按與重複點按過濾。",
        pointerTitle: "指標",
        pointerLine: "調整滑鼠加速、懸停聚焦與跨顯示器跳轉。",
        focusBehavior: "指標停在視窗上時",
        focusRaise: "移至最前",
        focusAfterStop: "指標停下後聚焦",
        focusImmediately: "立即聚焦",
        superKeyModifiers: "模擬按下的修飾鍵",
        manageSnippets: "管理片段",
        snippetCountFormat: "%d 個片段"
    )
}
