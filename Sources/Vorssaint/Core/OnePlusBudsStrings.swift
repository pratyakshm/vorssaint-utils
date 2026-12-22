// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

/// Text for the OnePlus Buds tab. The grid labels and choices are short and
/// shown uppercase; "on", "off" and "auto" come from the Keep Awake HUD labels.
struct OnePlusBudsStrings {
    let left: String
    let right: String
    let caseLabel: String
    let dual: String
    let game: String
    let equalizer: String
    let customCurve: String
    let presetFormat: String  // + preset number
    let charging: String
    let cancellation: String  // short, under the gauge readout and the choice
    let transparency: String
    let noiseCancellation: String
    let strength: String
    let low: String
    let mid: String
    let high: String
    let dualHelp: String
    let gameHelp: String
    let bothInEar: String
    let bluetoothOff: String
    let denied: String
    let notConnected: String
    let connecting: String
    let connect: String
    let openSettings: String
}

extension FeatureStrings {
    static func onePlusBuds(_ language: AppLanguage) -> OnePlusBudsStrings {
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

extension OnePlusBudsStrings {
    static let enUS = OnePlusBudsStrings(
        left: "Left",
        right: "Right",
        caseLabel: "Case",
        dual: "Dual",
        game: "Game",
        equalizer: "Equalizer",
        customCurve: "Custom",
        presetFormat: "Preset %d",
        charging: "Charging",
        cancellation: "Cancellation",
        transparency: "Transparency",
        noiseCancellation: "Noise cancellation",
        strength: "Strength",
        low: "Low",
        mid: "Mid",
        high: "High",
        dualHelp: "Dual connection: stay connected to two devices",
        gameHelp: "Game mode: less audio delay",
        bothInEar: "Put both buds in your ears to change this",
        bluetoothOff: "Bluetooth is off",
        denied: "Vorssaint needs Bluetooth access to reach your buds",
        notConnected: "Your buds are not connected to this Mac",
        connecting: "Connecting…",
        connect: "Connect",
        openSettings: "Open Settings"
    )

    static let nl = OnePlusBudsStrings(
        left: "Links",
        right: "Rechts",
        caseLabel: "Etui",
        dual: "Dubbel",
        game: "Game",
        equalizer: "Equalizer",
        customCurve: "Aangepast",
        presetFormat: "Voorinstelling %d",
        charging: "Laadt op",
        cancellation: "Onderdrukking",
        transparency: "Transparantie",
        noiseCancellation: "Ruisonderdrukking",
        strength: "Sterkte",
        low: "Laag",
        mid: "Midden",
        high: "Hoog",
        dualHelp: "Dubbele verbinding: blijf verbonden met twee apparaten",
        gameHelp: "Gamemodus: minder audiovertraging",
        bothInEar: "Doe beide oordopjes in om dit te wijzigen",
        bluetoothOff: "Bluetooth staat uit",
        denied: "Vorssaint heeft Bluetooth-toegang nodig om je oordopjes te bereiken",
        notConnected: "Je oordopjes zijn niet verbonden met deze Mac",
        connecting: "Verbinden…",
        connect: "Verbind",
        openSettings: "Open Instellingen"
    )

    static let ptBR = OnePlusBudsStrings(
        left: "Esq.",
        right: "Dir.",
        caseLabel: "Estojo",
        dual: "Dupla",
        game: "Jogo",
        equalizer: "Equalizador",
        customCurve: "Personalizado",
        presetFormat: "Predefinição %d",
        charging: "Carregando",
        cancellation: "Cancelamento",
        transparency: "Ambiente",
        noiseCancellation: "Cancelamento de ruído",
        strength: "Intensidade",
        low: "Baixo",
        mid: "Médio",
        high: "Alto",
        dualHelp: "Conexão dupla: fique conectado a dois dispositivos",
        gameHelp: "Modo jogo: menos atraso no áudio",
        bothInEar: "Coloque os dois fones nos ouvidos para mudar isso",
        bluetoothOff: "O Bluetooth está desligado",
        denied: "O Vorssaint precisa de acesso ao Bluetooth para falar com seus fones",
        notConnected: "Seus fones não estão conectados a este Mac",
        connecting: "Conectando…",
        connect: "Conectar",
        openSettings: "Abrir Ajustes"
    )

    static let tr = OnePlusBudsStrings(
        left: "Sol",
        right: "Sağ",
        caseLabel: "Kutu",
        dual: "Çift",
        game: "Oyun",
        equalizer: "Ekolayzer",
        customCurve: "Özel",
        presetFormat: "Ön ayar %d",
        charging: "Şarj oluyor",
        cancellation: "Engelleme",
        transparency: "Şeffaflık",
        noiseCancellation: "Gürültü engelleme",
        strength: "Güç",
        low: "Düşük",
        mid: "Orta",
        high: "Yüksek",
        dualHelp: "Çift bağlantı: iki aygıta bağlı kal",
        gameHelp: "Oyun modu: daha az ses gecikmesi",
        bothInEar: "Bunu değiştirmek için iki kulaklığı da takın",
        bluetoothOff: "Bluetooth kapalı",
        denied: "Vorssaint’in kulaklığınıza ulaşması için Bluetooth erişimi gerekiyor",
        notConnected: "Kulaklığınız bu Mac’e bağlı değil",
        connecting: "Bağlanıyor…",
        connect: "Bağlan",
        openSettings: "Ayarları Aç"
    )

    static let ru = OnePlusBudsStrings(
        left: "Левый",
        right: "Правый",
        caseLabel: "Кейс",
        dual: "Два",
        game: "Игра",
        equalizer: "Эквалайзер",
        customCurve: "Свой",
        presetFormat: "Пресет %d",
        charging: "Заряжается",
        cancellation: "Шумодав",
        transparency: "Прозрачность",
        noiseCancellation: "Шумоподавление",
        strength: "Сила",
        low: "Низкая",
        mid: "Средняя",
        high: "Высокая",
        dualHelp: "Двойное подключение: связь с двумя устройствами",
        gameHelp: "Игровой режим: меньше задержка звука",
        bothInEar: "Наденьте оба наушника, чтобы изменить режим",
        bluetoothOff: "Bluetooth выключен",
        denied: "Vorssaint нужен доступ к Bluetooth, чтобы связаться с наушниками",
        notConnected: "Наушники не подключены к этому Mac",
        connecting: "Подключение…",
        connect: "Подключить",
        openSettings: "Открыть Настройки"
    )

    static let es = OnePlusBudsStrings(
        left: "Izq.",
        right: "Der.",
        caseLabel: "Estuche",
        dual: "Doble",
        game: "Juego",
        equalizer: "Ecualizador",
        customCurve: "Personalizado",
        presetFormat: "Ajuste %d",
        charging: "Cargando",
        cancellation: "Cancelación",
        transparency: "Transparencia",
        noiseCancellation: "Cancelación de ruido",
        strength: "Intensidad",
        low: "Baja",
        mid: "Media",
        high: "Alta",
        dualHelp: "Conexión doble: sigue conectado a dos dispositivos",
        gameHelp: "Modo juego: menos retraso de audio",
        bothInEar: "Ponte los dos auriculares para cambiar esto",
        bluetoothOff: "El Bluetooth está desactivado",
        denied: "Vorssaint necesita acceso a Bluetooth para llegar a tus auriculares",
        notConnected: "Tus auriculares no están conectados a este Mac",
        connecting: "Conectando…",
        connect: "Conectar",
        openSettings: "Abrir Ajustes"
    )

    static let ca = OnePlusBudsStrings(
        left: "Esq.",
        right: "Dret",
        caseLabel: "Estoig",
        dual: "Doble",
        game: "Joc",
        equalizer: "Equalitzador",
        customCurve: "Personalitzat",
        presetFormat: "Predefinit %d",
        charging: "S’està carregant",
        cancellation: "Cancel·lació",
        transparency: "Transparència",
        noiseCancellation: "Cancel·lació de soroll",
        strength: "Intensitat",
        low: "Baixa",
        mid: "Mitjana",
        high: "Alta",
        dualHelp: "Connexió doble: continua connectat a dos dispositius",
        gameHelp: "Mode de joc: menys retard d’àudio",
        bothInEar: "Posa’t els dos auriculars per canviar-ho",
        bluetoothOff: "El Bluetooth està desactivat",
        denied: "El Vorssaint necessita accés al Bluetooth per arribar als auriculars",
        notConnected: "Els auriculars no estan connectats a aquest Mac",
        connecting: "S’està connectant…",
        connect: "Connecta",
        openSettings: "Obre Configuració"
    )

    static let sk = OnePlusBudsStrings(
        left: "Ľavé",
        right: "Pravé",
        caseLabel: "Puzdro",
        dual: "Dvojité",
        game: "Hra",
        equalizer: "Ekvalizér",
        customCurve: "Vlastné",
        presetFormat: "Predvoľba %d",
        charging: "Nabíja sa",
        cancellation: "Potlačenie",
        transparency: "Priepustnosť",
        noiseCancellation: "Potlačenie hluku",
        strength: "Sila",
        low: "Nízka",
        mid: "Stredná",
        high: "Vysoká",
        dualHelp: "Dvojité pripojenie: ostaňte pripojení k dvom zariadeniam",
        gameHelp: "Herný režim: menšie oneskorenie zvuku",
        bothInEar: "Na zmenu si nasaďte obe slúchadlá",
        bluetoothOff: "Bluetooth je vypnutý",
        denied: "Vorssaint potrebuje prístup k Bluetooth, aby sa spojil so slúchadlami",
        notConnected: "Slúchadlá nie sú pripojené k tomuto Macu",
        connecting: "Pripája sa…",
        connect: "Pripojiť",
        openSettings: "Otvoriť Nastavenia"
    )

    static let cs = OnePlusBudsStrings(
        left: "Levé",
        right: "Pravé",
        caseLabel: "Pouzdro",
        dual: "Dvojí",
        game: "Hra",
        equalizer: "Ekvalizér",
        customCurve: "Vlastní",
        presetFormat: "Předvolba %d",
        charging: "Nabíjí se",
        cancellation: "Potlačení",
        transparency: "Propustnost",
        noiseCancellation: "Potlačení hluku",
        strength: "Síla",
        low: "Nízká",
        mid: "Střední",
        high: "Vysoká",
        dualHelp: "Dvojí připojení: zůstaňte připojeni ke dvěma zařízením",
        gameHelp: "Herní režim: menší zpoždění zvuku",
        bothInEar: "Pro změnu si nasaďte obě sluchátka",
        bluetoothOff: "Bluetooth je vypnutý",
        denied: "Vorssaint potřebuje přístup k Bluetooth, aby se spojil se sluchátky",
        notConnected: "Sluchátka nejsou připojena k tomuto Macu",
        connecting: "Připojování…",
        connect: "Připojit",
        openSettings: "Otevřít Nastavení"
    )

    static let de = OnePlusBudsStrings(
        left: "Links",
        right: "Rechts",
        caseLabel: "Etui",
        dual: "Dual",
        game: "Spiel",
        equalizer: "Equalizer",
        customCurve: "Eigene",
        presetFormat: "Voreinstellung %d",
        charging: "Lädt",
        cancellation: "ANC",
        transparency: "Transparenz",
        noiseCancellation: "Geräuschunterdrückung",
        strength: "Stärke",
        low: "Niedrig",
        mid: "Mittel",
        high: "Hoch",
        dualHelp: "Doppelverbindung: mit zwei Geräten verbunden bleiben",
        gameHelp: "Spielmodus: weniger Tonverzögerung",
        bothInEar: "Setze beide Ohrhörer ein, um das zu ändern",
        bluetoothOff: "Bluetooth ist aus",
        denied: "Vorssaint benötigt Bluetooth-Zugriff, um deine Ohrhörer zu erreichen",
        notConnected: "Deine Ohrhörer sind nicht mit diesem Mac verbunden",
        connecting: "Verbinden…",
        connect: "Verbinden",
        openSettings: "Einstellungen öffnen"
    )

    static let fr = OnePlusBudsStrings(
        left: "Gauche",
        right: "Droite",
        caseLabel: "Boîtier",
        dual: "Double",
        game: "Jeu",
        equalizer: "Égaliseur",
        customCurve: "Personnalisé",
        presetFormat: "Préréglage %d",
        charging: "En charge",
        cancellation: "Réduction",
        transparency: "Transparence",
        noiseCancellation: "Réduction de bruit",
        strength: "Intensité",
        low: "Faible",
        mid: "Moyenne",
        high: "Forte",
        dualHelp: "Double connexion : rester connecté à deux appareils",
        gameHelp: "Mode jeu : moins de retard audio",
        bothInEar: "Mettez les deux écouteurs pour changer ce réglage",
        bluetoothOff: "Le Bluetooth est désactivé",
        denied: "Vorssaint a besoin de l’accès Bluetooth pour joindre vos écouteurs",
        notConnected: "Vos écouteurs ne sont pas connectés à ce Mac",
        connecting: "Connexion…",
        connect: "Connecter",
        openSettings: "Ouvrir Réglages"
    )

    static let it = OnePlusBudsStrings(
        left: "Sinistro",
        right: "Destro",
        caseLabel: "Custodia",
        dual: "Doppia",
        game: "Gioco",
        equalizer: "Equalizzatore",
        customCurve: "Personale",
        presetFormat: "Preset %d",
        charging: "In carica",
        cancellation: "Cancellazione",
        transparency: "Trasparenza",
        noiseCancellation: "Cancellazione del rumore",
        strength: "Intensità",
        low: "Bassa",
        mid: "Media",
        high: "Alta",
        dualHelp: "Doppia connessione: resta connesso a due dispositivi",
        gameHelp: "Modalità gioco: meno ritardo audio",
        bothInEar: "Indossa entrambi gli auricolari per cambiare",
        bluetoothOff: "Il Bluetooth è spento",
        denied: "Vorssaint ha bisogno dell’accesso Bluetooth per raggiungere gli auricolari",
        notConnected: "Gli auricolari non sono connessi a questo Mac",
        connecting: "Connessione…",
        connect: "Connetti",
        openSettings: "Apri Impostazioni"
    )

    static let ja = OnePlusBudsStrings(
        left: "左",
        right: "右",
        caseLabel: "ケース",
        dual: "2台",
        game: "ゲーム",
        equalizer: "イコライザ",
        customCurve: "カスタム",
        presetFormat: "プリセット%d",
        charging: "充電中",
        cancellation: "ノイズ除去",
        transparency: "外部音",
        noiseCancellation: "ノイズキャンセリング",
        strength: "強さ",
        low: "弱",
        mid: "中",
        high: "強",
        dualHelp: "デュアル接続：2台のデバイスに同時接続",
        gameHelp: "ゲームモード：音の遅延を軽減",
        bothInEar: "変更するには両方のイヤホンを装着してください",
        bluetoothOff: "Bluetoothがオフです",
        denied: "イヤホンに接続するにはBluetoothへのアクセスが必要です",
        notConnected: "イヤホンはこのMacに接続されていません",
        connecting: "接続中…",
        connect: "接続",
        openSettings: "設定を開く"
    )

    static let ko = OnePlusBudsStrings(
        left: "왼쪽",
        right: "오른쪽",
        caseLabel: "케이스",
        dual: "듀얼",
        game: "게임",
        equalizer: "이퀄라이저",
        customCurve: "사용자 설정",
        presetFormat: "프리셋 %d",
        charging: "충전 중",
        cancellation: "소음 제거",
        transparency: "주변음",
        noiseCancellation: "노이즈 캔슬링",
        strength: "강도",
        low: "약",
        mid: "중",
        high: "강",
        dualHelp: "듀얼 연결: 두 기기에 동시에 연결",
        gameHelp: "게임 모드: 오디오 지연 감소",
        bothInEar: "변경하려면 양쪽 이어버드를 착용하세요",
        bluetoothOff: "Bluetooth가 꺼져 있습니다",
        denied: "이어버드에 연결하려면 Bluetooth 접근 권한이 필요합니다",
        notConnected: "이어버드가 이 Mac에 연결되어 있지 않습니다",
        connecting: "연결 중…",
        connect: "연결",
        openSettings: "설정 열기"
    )

    static let zhHans = OnePlusBudsStrings(
        left: "左耳",
        right: "右耳",
        caseLabel: "充电盒",
        dual: "双连",
        game: "游戏",
        equalizer: "均衡器",
        customCurve: "自定义",
        presetFormat: "预设 %d",
        charging: "正在充电",
        cancellation: "降噪",
        transparency: "通透",
        noiseCancellation: "主动降噪",
        strength: "强度",
        low: "低",
        mid: "中",
        high: "高",
        dualHelp: "双设备连接：同时连接两台设备",
        gameHelp: "游戏模式：降低音频延迟",
        bothInEar: "请佩戴两只耳机后再更改",
        bluetoothOff: "蓝牙已关闭",
        denied: "Vorssaint 需要蓝牙权限才能连接耳机",
        notConnected: "耳机未连接到这台 Mac",
        connecting: "正在连接…",
        connect: "连接",
        openSettings: "打开设置"
    )

    static let zhTW = OnePlusBudsStrings(
        left: "左耳",
        right: "右耳",
        caseLabel: "充電盒",
        dual: "雙連",
        game: "遊戲",
        equalizer: "等化器",
        customCurve: "自訂",
        presetFormat: "預設 %d",
        charging: "充電中",
        cancellation: "降噪",
        transparency: "通透",
        noiseCancellation: "主動降噪",
        strength: "強度",
        low: "低",
        mid: "中",
        high: "高",
        dualHelp: "雙裝置連線：同時連接兩部裝置",
        gameHelp: "遊戲模式：降低音訊延遲",
        bothInEar: "請戴上兩隻耳機後再更改",
        bluetoothOff: "藍牙已關閉",
        denied: "Vorssaint 需要藍牙權限才能連接耳機",
        notConnected: "耳機未連接到這部 Mac",
        connecting: "正在連接…",
        connect: "連接",
        openSettings: "打開設定"
    )

    static let zhHK = OnePlusBudsStrings(
        left: "左耳",
        right: "右耳",
        caseLabel: "充電盒",
        dual: "雙連",
        game: "遊戲",
        equalizer: "均衡器",
        customCurve: "自訂",
        presetFormat: "預設 %d",
        charging: "充電中",
        cancellation: "降噪",
        transparency: "通透",
        noiseCancellation: "主動降噪",
        strength: "強度",
        low: "低",
        mid: "中",
        high: "高",
        dualHelp: "雙裝置連線：同時連接兩部裝置",
        gameHelp: "遊戲模式：減少音訊延遲",
        bothInEar: "請戴上兩隻耳機後再更改",
        bluetoothOff: "藍牙已關閉",
        denied: "Vorssaint 需要藍牙權限才能連接耳機",
        notConnected: "耳機未連接到這部 Mac",
        connecting: "正在連接…",
        connect: "連接",
        openSettings: "開啟設定"
    )

    static let uk = OnePlusBudsStrings(
        left: "Лівий",
        right: "Правий",
        caseLabel: "Кейс",
        dual: "Два",
        game: "Гра",
        equalizer: "Еквалайзер",
        customCurve: "Власний",
        presetFormat: "Пресет %d",
        charging: "Заряджається",
        cancellation: "Шумозаглуш.",
        transparency: "Прозорість",
        noiseCancellation: "Шумозаглушення",
        strength: "Сила",
        low: "Низька",
        mid: "Середня",
        high: "Висока",
        dualHelp: "Подвійне підключення: зв’язок із двома пристроями",
        gameHelp: "Ігровий режим: менша затримка звуку",
        bothInEar: "Одягніть обидва навушники, щоб змінити режим",
        bluetoothOff: "Bluetooth вимкнено",
        denied: "Vorssaint потрібен доступ до Bluetooth, щоб зв’язатися з навушниками",
        notConnected: "Навушники не підключено до цього Mac",
        connecting: "Підключення…",
        connect: "Підключити",
        openSettings: "Відкрити Параметри"
    )
}
