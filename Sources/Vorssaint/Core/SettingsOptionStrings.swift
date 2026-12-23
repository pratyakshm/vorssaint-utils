// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

/// Words the option pages of the most used tools need beyond the ones their
/// features already have.
struct SettingsOptionStrings {
    /// How many copies the clipboard keeps.
    let keepUpTo: String
    let macSleeps: String
    let displaySleeps: String
    /// Starts or ends a session by hand.
    let keepAwakeNow: String
    /// Heading over what starts Keep awake without a click.
    let turnsOnByItself: String
    /// Any or all of the chosen conditions.
    let conditionsNeeded: String
    let whatToWatch: String
    /// What the Dynamic Island is, in one short line.
    let islandLine: String
    /// Volume, battery and other things the island shows for a moment.
    let popUps: String
    let look: String
    let openClose: String
    /// Which tools use the island instead of a window of their own.
    let opensInIsland: String
    /// The island's plain background.
    let black: String
    /// Where the island's sections are put in order.
    let order: String
    /// The three numbers of a spring.
    let weight: String
    let stiffness: String
    let damping: String

    init(_ language: AppLanguage) {
        let w = Self.words(language)
        (keepUpTo, macSleeps, displaySleeps, keepAwakeNow) = (w[0], w[1], w[2], w[3])
        (turnsOnByItself, conditionsNeeded, whatToWatch, islandLine) = (w[4], w[5], w[6], w[7])
        (popUps, look, openClose, opensInIsland) = (w[8], w[9], w[10], w[11])
        (black, order, weight, stiffness, damping) = (w[12], w[13], w[14], w[15], w[16])
    }

    private static func words(_ language: AppLanguage) -> [String] {
        switch language {
        case .enUS: return ["Keep up to", "Mac sleeps", "Display sleeps", "Keep awake now",
                            "Turns on by itself", "Conditions needed", "What to watch",
                            "Music, controls and tools at the top of your screen",
                            "What pops up", "Size and look", "Opening and closing", "Opens in the island", "Black", "Order",
                            "Weight", "Stiffness", "Damping"]
        case .nl: return ["Bewaar maximaal", "Mac sluimert", "Scherm sluimert", "Nu wakker houden",
                          "Gaat vanzelf aan", "Vereiste voorwaarden", "Wat je wilt volgen",
                          "Muziek, regelaars en hulpmiddelen bovenaan je scherm",
                          "Wat er verschijnt", "Formaat en uiterlijk", "Openen en sluiten", "Opent in het eiland", "Zwart", "Volgorde",
                          "Gewicht", "Stijfheid", "Demping"]
        case .ptBR: return ["Guardar até", "O Mac entra em repouso", "A tela entra em repouso", "Manter acordado agora",
                            "Liga sozinho", "Condições necessárias", "O que acompanhar",
                            "Música, controles e ferramentas no topo da tela",
                            "O que aparece", "Tamanho e aparência", "Abrir e fechar", "Abre na ilha", "Preto", "Ordem",
                            "Peso", "Rigidez", "Amortecimento"]
        case .tr: return ["En fazla sakla", "Mac uyuduğunda", "Ekran uyuduğunda", "Şimdi uyanık tut",
                          "Kendiliğinden açılır", "Gereken koşullar", "Neler izlensin",
                          "Müzik, denetimler ve araçlar ekranınızın üstünde",
                          "Neler belirsin", "Boyut ve görünüm", "Açılma ve kapanma", "Adada açılır", "Siyah", "Sıralama",
                          "Ağırlık", "Sertlik", "Sönümleme"]
        case .ru: return ["Хранить не более", "Mac засыпает", "Экран гаснет", "Не давать уснуть сейчас",
                          "Включается само", "Нужные условия", "За чем следить",
                          "Музыка, управление и инструменты вверху экрана",
                          "Что всплывает", "Размер и вид", "Открытие и закрытие", "Открывается в острове", "Чёрный", "Порядок",
                          "Вес", "Жёсткость", "Затухание"]
        case .es: return ["Guardar hasta", "El Mac entra en reposo", "La pantalla entra en reposo", "Mantener activo ahora",
                          "Se activa solo", "Condiciones necesarias", "Qué vigilar",
                          "Música, controles y herramientas en la parte superior de la pantalla",
                          "Qué aparece", "Tamaño y aspecto", "Abrir y cerrar", "Se abre en la isla", "Negro", "Orden",
                          "Peso", "Rigidez", "Amortiguación"]
        case .ca: return ["Desa fins a", "El Mac entra en repòs", "La pantalla entra en repòs", "Mantenir actiu ara",
                          "S’activa sol", "Condicions necessàries", "Què cal vigilar",
                          "Música, controls i eines a la part superior de la pantalla",
                          "Què apareix", "Mida i aspecte", "Obrir i tancar", "S’obre a la Dynamic Island", "Negre", "Ordre",
                          "Pes", "Rigidesa", "Amortiment"]
        case .sk: return ["Uchovať najviac", "Mac zaspí", "Obrazovka zaspí", "Bdelý režim teraz",
                          "Zapína sa samo", "Potrebné podmienky", "Čo sledovať",
                          "Hudba, ovládanie a nástroje v hornej časti obrazovky",
                          "Čo sa zobrazí", "Veľkosť a vzhľad", "Otváranie a zatváranie", "Otvára sa v Dynamic Island", "Čierna", "Poradie",
                          "Hmotnosť", "Tuhosť", "Tlmenie"]
        case .cs: return ["Uchovat nejvýše", "Mac usne", "Obrazovka usne", "Bdělý režim teď",
                          "Zapíná se samo", "Potřebné podmínky", "Co sledovat",
                          "Hudba, ovládání a nástroje v horní části obrazovky",
                          "Co se zobrazí", "Velikost a vzhled", "Otevírání a zavírání", "Otevírá se v Dynamic Island", "Černá", "Pořadí",
                          "Hmotnost", "Tuhost", "Tlumení"]
        case .de: return ["Höchstens behalten", "Mac schläft ein", "Bildschirm schläft ein", "Jetzt wachhalten",
                          "Schaltet sich selbst ein", "Nötige Bedingungen", "Was beobachtet wird",
                          "Musik, Steuerung und Werkzeuge oben am Bildschirm",
                          "Was eingeblendet wird", "Größe und Aussehen", "Öffnen und Schließen", "Öffnet in der Insel", "Schwarz", "Reihenfolge",
                          "Gewicht", "Steifigkeit", "Dämpfung"]
        case .fr: return ["Garder au plus", "Le Mac se met en veille", "L’écran se met en veille", "Garder éveillé maintenant",
                          "S’active tout seul", "Conditions requises", "Ce qui est surveillé",
                          "Musique, commandes et outils en haut de l’écran",
                          "Ce qui s’affiche", "Taille et aspect", "Ouverture et fermeture", "S’ouvre dans l’île", "Noir", "Ordre",
                          "Poids", "Rigidité", "Amortissement"]
        case .it: return ["Conserva fino a", "Il Mac va in stop", "Lo schermo va in stop", "Mantieni attivo ora",
                          "Si attiva da solo", "Condizioni necessarie", "Cosa controllare",
                          "Musica, controlli e strumenti in cima allo schermo",
                          "Cosa compare", "Dimensioni e aspetto", "Apertura e chiusura", "Si apre nell’isola", "Nero", "Ordine",
                          "Peso", "Rigidità", "Smorzamento"]
        case .ja: return ["保存する最大数", "Macのスリープ時", "画面のスリープ時", "今すぐスリープを防止",
                          "自動でオンにする条件", "必要な条件", "監視する項目",
                          "音楽、操作、ツールを画面の上部に",
                          "表示するお知らせ", "サイズと外観", "開閉の動作", "島で開くもの", "黒", "並び順",
                          "重さ", "硬さ", "減衰"]
        case .ko: return ["최대 보관 개수", "Mac이 잠잘 때", "화면이 잠잘 때", "지금 절전 방지",
                          "자동으로 켜지는 조건", "필요한 조건", "지켜볼 항목",
                          "화면 위쪽의 음악, 제어 및 도구",
                          "잠시 나타나는 항목", "크기 및 모양", "열기 및 닫기", "섬에서 열기", "검은색", "순서",
                          "무게", "강성", "감쇠"]
        case .zhHans: return ["最多保留", "Mac 睡眠时", "显示器睡眠时", "立即保持唤醒",
                              "自动开启", "所需条件", "监控内容",
                              "音乐、控制和工具，就在屏幕顶部",
                              "弹出内容", "大小和外观", "打开和关闭", "在岛中打开", "黑色", "顺序",
                              "重量", "刚度", "阻尼"]
        case .zhTW: return ["最多保留", "Mac 睡眠時", "顯示器睡眠時", "立即保持喚醒",
                            "自動開啟", "所需條件", "監看項目",
                            "音樂、控制和工具，就在螢幕頂端",
                            "彈出內容", "大小與外觀", "開啟與關閉", "在島中開啟", "黑色", "順序",
                            "重量", "剛性", "阻尼"]
        case .zhHK: return ["最多保留", "Mac 睡眠時", "顯示器睡眠時", "立即保持喚醒",
                            "自動開啟", "所需條件", "監察項目",
                            "音樂、控制和工具，就在螢幕頂部",
                            "彈出內容", "大小與外觀", "開啟與關閉", "在島中開啟", "黑色", "次序",
                            "重量", "剛度", "阻尼"]
        case .uk: return ["Зберігати не більше", "Mac засинає", "Екран засинає", "Не давати заснути зараз",
                          "Вмикається само", "Потрібні умови", "За чим стежити",
                          "Музика, керування й інструменти вгорі екрана",
                          "Що спливає", "Розмір і вигляд", "Відкриття й закриття", "Відкривається в острівці", "Чорний", "Порядок",
                          "Вага", "Жорсткість", "Загасання"]
        }
    }
}
