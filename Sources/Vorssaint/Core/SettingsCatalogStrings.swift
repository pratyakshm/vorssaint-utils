// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

/// The few words the Settings window needs beyond the names of its tools.
struct SettingsCatalogStrings {
    /// The search field on Home, empty.
    let ask: String
    /// A tool that needs a permission; %@ is the permission.
    let waitingFormat: String
    let allow: String
    let more: String
    let allToolsFormat: String
    let appSettings: String
    let mostUsedFirst: String
    let offSinceToday: String
    /// How many parts of a tool are on.
    let onCountFormat: String
    /// A choice whose saved keys match none of its options.
    let custom: String
    /// Under search results.
    let keysHint: String
    /// Which tool a found setting belongs to.
    let inToolFormat: String
    let open: String
    let newTab: String
    let openInNewTab: String
    let groupLaunch: String
    let groupCapture: String
    let groupSystem: String
}

extension FeatureStrings {
    static func settingsCatalog(_ language: AppLanguage) -> SettingsCatalogStrings {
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

extension SettingsCatalogStrings {
    static let enUS = SettingsCatalogStrings(
        ask: "What do you want to change?",
        waitingFormat: "Waiting for %@",
        allow: "Allow",
        more: "More",
        allToolsFormat: "All %d tools",
        appSettings: "App settings",
        mostUsedFirst: "Most used first",
        offSinceToday: "Off since today",
        onCountFormat: "%d on",
        custom: "Custom",
        keysHint: "Arrows move. Space switches. Return opens. Esc clears.",
        inToolFormat: "In %@",
        open: "Open",
        newTab: "New tab",
        openInNewTab: "Open in new tab",
        groupLaunch: "Launch",
        groupCapture: "Capture",
        groupSystem: "System"
    )

    static let nl = SettingsCatalogStrings(
        ask: "Wat wil je wijzigen?",
        waitingFormat: "Wacht op %@",
        allow: "Sta toe",
        more: "Meer",
        allToolsFormat: "Alle %d functies",
        appSettings: "App-instellingen",
        mostUsedFirst: "Meest gebruikt eerst",
        offSinceToday: "Uit sinds vandaag",
        onCountFormat: "%d aan",
        custom: "Aangepast",
        keysHint: "Pijlen verplaatsen. Spatie schakelt. Return opent. Esc wist.",
        inToolFormat: "In %@",
        open: "Open",
        newTab: "Nieuw tabblad",
        openInNewTab: "Open in nieuw tabblad",
        groupLaunch: "Starten",
        groupCapture: "Vastleggen",
        groupSystem: "Systeem"
    )

    static let ptBR = SettingsCatalogStrings(
        ask: "O que você quer mudar?",
        waitingFormat: "Aguardando %@",
        allow: "Permitir",
        more: "Mais",
        allToolsFormat: "Todas as %d ferramentas",
        appSettings: "Ajustes do app",
        mostUsedFirst: "Mais usadas primeiro",
        offSinceToday: "Desativado desde hoje",
        onCountFormat: "%d ativos",
        custom: "Personalizado",
        keysHint: "Setas movem. Espaço alterna. Return abre. Esc limpa.",
        inToolFormat: "Em %@",
        open: "Abrir",
        newTab: "Nova aba",
        openInNewTab: "Abrir em nova aba",
        groupLaunch: "Iniciar",
        groupCapture: "Captura",
        groupSystem: "Sistema"
    )

    static let tr = SettingsCatalogStrings(
        ask: "Neyi değiştirmek istiyorsun?",
        waitingFormat: "%@ bekleniyor",
        allow: "İzin ver",
        more: "Daha fazla",
        allToolsFormat: "%d aracın tümü",
        appSettings: "Uygulama ayarları",
        mostUsedFirst: "En çok kullanılan önce",
        offSinceToday: "Bugünden beri kapalı",
        onCountFormat: "%d açık",
        custom: "Özel",
        keysHint: "Oklar gezinir. Boşluk değiştirir. Return açar. Esc temizler.",
        inToolFormat: "%@ içinde",
        open: "Aç",
        newTab: "Yeni sekme",
        openInNewTab: "Yeni sekmede aç",
        groupLaunch: "Başlatma",
        groupCapture: "Yakalama",
        groupSystem: "Sistem"
    )

    static let ru = SettingsCatalogStrings(
        ask: "Что вы хотите изменить?",
        waitingFormat: "Ожидается: %@",
        allow: "Разрешить",
        more: "Ещё",
        allToolsFormat: "Все инструменты: %d",
        appSettings: "Настройки приложения",
        mostUsedFirst: "Сначала частые",
        offSinceToday: "Выключено сегодня",
        onCountFormat: "Включено: %d",
        custom: "Своё",
        keysHint: "Стрелки: выбор. Пробел: переключить. Return: открыть. Esc: очистить.",
        inToolFormat: "В «%@»",
        open: "Открыть",
        newTab: "Новая вкладка",
        openInNewTab: "Открыть в новой вкладке",
        groupLaunch: "Запуск",
        groupCapture: "Захват",
        groupSystem: "Система"
    )

    static let es = SettingsCatalogStrings(
        ask: "¿Qué quieres cambiar?",
        waitingFormat: "Esperando %@",
        allow: "Permitir",
        more: "Más",
        allToolsFormat: "Las %d herramientas",
        appSettings: "Ajustes de la app",
        mostUsedFirst: "Más usadas primero",
        offSinceToday: "Desactivado desde hoy",
        onCountFormat: "%d activados",
        custom: "Personalizado",
        keysHint: "Flechas: mover. Espacio: cambiar. Return: abrir. Esc: borrar.",
        inToolFormat: "En %@",
        open: "Abrir",
        newTab: "Nueva pestaña",
        openInNewTab: "Abrir en una pestaña nueva",
        groupLaunch: "Lanzar",
        groupCapture: "Captura",
        groupSystem: "Sistema"
    )

    static let ca = SettingsCatalogStrings(
        ask: "Què vols canviar?",
        waitingFormat: "S’espera %@",
        allow: "Permet",
        more: "Més",
        allToolsFormat: "Les %d eines",
        appSettings: "Configuració de l’app",
        mostUsedFirst: "Més usades primer",
        offSinceToday: "Desactivat des d’avui",
        onCountFormat: "%d activats",
        custom: "Personalitzat",
        keysHint: "Fletxes: moure. Espai: canviar. Retorn: obrir. Esc: esborrar.",
        inToolFormat: "A %@",
        open: "Obre",
        newTab: "Pestanya nova",
        openInNewTab: "Obre en una pestanya nova",
        groupLaunch: "Llançar",
        groupCapture: "Captura",
        groupSystem: "Sistema"
    )

    static let sk = SettingsCatalogStrings(
        ask: "Čo chcete zmeniť?",
        waitingFormat: "Čaká sa na: %@",
        allow: "Povoliť",
        more: "Viac",
        allToolsFormat: "Všetky nástroje: %d",
        appSettings: "Nastavenia aplikácie",
        mostUsedFirst: "Najpoužívanejšie prvé",
        offSinceToday: "Vypnuté od dnes",
        onCountFormat: "Zapnuté: %d",
        custom: "Vlastné",
        keysHint: "Šípky: pohyb. Medzerník: prepnúť. Return: otvoriť. Esc: vymazať.",
        inToolFormat: "V časti %@",
        open: "Otvoriť",
        newTab: "Nový panel",
        openInNewTab: "Otvoriť v novom paneli",
        groupLaunch: "Spúšťanie",
        groupCapture: "Snímanie",
        groupSystem: "Systém"
    )

    static let cs = SettingsCatalogStrings(
        ask: "Co chcete změnit?",
        waitingFormat: "Čeká se na: %@",
        allow: "Povolit",
        more: "Více",
        allToolsFormat: "Všechny nástroje: %d",
        appSettings: "Nastavení aplikace",
        mostUsedFirst: "Nejpoužívanější první",
        offSinceToday: "Vypnuto od dneška",
        onCountFormat: "Zapnuto: %d",
        custom: "Vlastní",
        keysHint: "Šipky: pohyb. Mezerník: přepnout. Return: otevřít. Esc: vymazat.",
        inToolFormat: "V části %@",
        open: "Otevřít",
        newTab: "Nový panel",
        openInNewTab: "Otevřít v novém panelu",
        groupLaunch: "Spouštění",
        groupCapture: "Snímání",
        groupSystem: "Systém"
    )

    static let de = SettingsCatalogStrings(
        ask: "Was möchtest du ändern?",
        waitingFormat: "Wartet auf %@",
        allow: "Erlauben",
        more: "Mehr",
        allToolsFormat: "Alle %d Werkzeuge",
        appSettings: "App-Einstellungen",
        mostUsedFirst: "Meistgenutzte zuerst",
        offSinceToday: "Seit heute aus",
        onCountFormat: "%d an",
        custom: "Eigene",
        keysHint: "Pfeile bewegen. Leertaste schaltet. Return öffnet. Esc leert.",
        inToolFormat: "In %@",
        open: "Öffnen",
        newTab: "Neuer Tab",
        openInNewTab: "In neuem Tab öffnen",
        groupLaunch: "Starten",
        groupCapture: "Aufnahme",
        groupSystem: "System"
    )

    static let fr = SettingsCatalogStrings(
        ask: "Que voulez-vous modifier\u{00A0}?",
        waitingFormat: "En attente de %@",
        allow: "Autoriser",
        more: "Plus",
        allToolsFormat: "Les %d outils",
        appSettings: "Réglages de l’app",
        mostUsedFirst: "Les plus utilisés d’abord",
        offSinceToday: "Désactivé depuis aujourd’hui",
        onCountFormat: "%d activés",
        custom: "Personnalisé",
        keysHint: "Flèches\u{00A0}: bouger. Espace\u{00A0}: basculer. Retour\u{00A0}: ouvrir. Échap\u{00A0}: effacer.",
        inToolFormat: "Dans %@",
        open: "Ouvrir",
        newTab: "Nouvel onglet",
        openInNewTab: "Ouvrir dans un nouvel onglet",
        groupLaunch: "Lancement",
        groupCapture: "Capture",
        groupSystem: "Système"
    )

    static let it = SettingsCatalogStrings(
        ask: "Cosa vuoi modificare?",
        waitingFormat: "In attesa di %@",
        allow: "Consenti",
        more: "Altro",
        allToolsFormat: "Tutti i %d strumenti",
        appSettings: "Impostazioni dell’app",
        mostUsedFirst: "Più usati per primi",
        offSinceToday: "Disattivato da oggi",
        onCountFormat: "%d attivi",
        custom: "Personalizzato",
        keysHint: "Frecce: sposta. Spazio: attiva. Invio: apre. Esc: cancella.",
        inToolFormat: "In %@",
        open: "Apri",
        newTab: "Nuovo pannello",
        openInNewTab: "Apri in un nuovo pannello",
        groupLaunch: "Avvio",
        groupCapture: "Acquisizione",
        groupSystem: "Sistema"
    )

    static let ja = SettingsCatalogStrings(
        ask: "何を変更しますか？",
        waitingFormat: "%@を待っています",
        allow: "許可",
        more: "その他",
        allToolsFormat: "すべてのツール（%d）",
        appSettings: "アプリの設定",
        mostUsedFirst: "よく使う順",
        offSinceToday: "今日オフにしました",
        onCountFormat: "%d個オン",
        custom: "カスタム",
        keysHint: "矢印で移動、スペースで切り替え、Returnで開く、Escで消去。",
        inToolFormat: "%@内",
        open: "開く",
        newTab: "新規タブ",
        openInNewTab: "新規タブで開く",
        groupLaunch: "起動",
        groupCapture: "キャプチャ",
        groupSystem: "システム"
    )

    static let ko = SettingsCatalogStrings(
        ask: "무엇을 변경할까요?",
        waitingFormat: "%@ 대기 중",
        allow: "허용",
        more: "더 보기",
        allToolsFormat: "모든 도구 %d개",
        appSettings: "앱 설정",
        mostUsedFirst: "많이 사용하는 순",
        offSinceToday: "오늘부터 꺼짐",
        onCountFormat: "%d개 켜짐",
        custom: "사용자 설정",
        keysHint: "화살표로 이동, 스페이스로 전환, Return으로 열기, Esc로 지우기.",
        inToolFormat: "%@에서",
        open: "열기",
        newTab: "새로운 탭",
        openInNewTab: "새로운 탭에서 열기",
        groupLaunch: "실행",
        groupCapture: "캡처",
        groupSystem: "시스템"
    )

    static let zhHans = SettingsCatalogStrings(
        ask: "你想更改什么？",
        waitingFormat: "正在等待“%@”",
        allow: "允许",
        more: "更多",
        allToolsFormat: "全部 %d 个工具",
        appSettings: "App 设置",
        mostUsedFirst: "最常用优先",
        offSinceToday: "今天已关闭",
        onCountFormat: "%d 项已开启",
        custom: "自定义",
        keysHint: "方向键移动，空格切换，回车打开，Esc 清除。",
        inToolFormat: "位于“%@”",
        open: "打开",
        newTab: "新建标签页",
        openInNewTab: "在新标签页中打开",
        groupLaunch: "启动",
        groupCapture: "捕捉",
        groupSystem: "系统"
    )

    static let zhTW = SettingsCatalogStrings(
        ask: "你想更改什麼？",
        waitingFormat: "正在等待「%@」",
        allow: "允許",
        more: "更多",
        allToolsFormat: "全部 %d 個工具",
        appSettings: "App 設定",
        mostUsedFirst: "最常用優先",
        offSinceToday: "今天已關閉",
        onCountFormat: "%d 項已開啟",
        custom: "自訂",
        keysHint: "方向鍵移動，空白鍵切換，Return 打開，Esc 清除。",
        inToolFormat: "位於「%@」",
        open: "打開",
        newTab: "新增標籤頁",
        openInNewTab: "在新標籤頁中打開",
        groupLaunch: "啟動",
        groupCapture: "擷取",
        groupSystem: "系統"
    )

    static let zhHK = SettingsCatalogStrings(
        ask: "你想更改甚麼？",
        waitingFormat: "正在等待「%@」",
        allow: "允許",
        more: "更多",
        allToolsFormat: "全部 %d 個工具",
        appSettings: "App 設定",
        mostUsedFirst: "最常用優先",
        offSinceToday: "今日已關閉",
        onCountFormat: "%d 項已開啟",
        custom: "自訂",
        keysHint: "方向鍵移動，空白鍵切換，Return 開啟，Esc 清除。",
        inToolFormat: "位於「%@」",
        open: "開啟",
        newTab: "新增分頁",
        openInNewTab: "在新分頁中開啟",
        groupLaunch: "啟動",
        groupCapture: "擷取",
        groupSystem: "系統"
    )

    static let uk = SettingsCatalogStrings(
        ask: "Що ви хочете змінити?",
        waitingFormat: "Очікується: %@",
        allow: "Дозволити",
        more: "Більше",
        allToolsFormat: "Усі інструменти: %d",
        appSettings: "Параметри програми",
        mostUsedFirst: "Спочатку найуживаніші",
        offSinceToday: "Вимкнено сьогодні",
        onCountFormat: "Увімкнено: %d",
        custom: "Власне",
        keysHint: "Стрілки: вибір. Пробіл: перемкнути. Return: відкрити. Esc: очистити.",
        inToolFormat: "У «%@»",
        open: "Відкрити",
        newTab: "Нова вкладка",
        openInNewTab: "Відкрити в новій вкладці",
        groupLaunch: "Запуск",
        groupCapture: "Захоплення",
        groupSystem: "Система"
    )
}
