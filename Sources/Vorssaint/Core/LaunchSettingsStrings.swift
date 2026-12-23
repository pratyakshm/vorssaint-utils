// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

/// Words the Command Bar and Clipboard settings need beyond their features'
/// own strings.
struct LaunchSettingsStrings {
    /// Heading over what the Command Bar finds and shows.
    let results: String
    /// What the person saved to open from the Command Bar.
    let savedPlaces: String
    /// Command Bar rows the person pinned, renamed, hid or gave a shortcut.
    let changedRows: String
    /// The Command Bar's minimal look, by what it does.
    let oneLineRows: String
    /// The Command Bar's motion editor.
    let openingMotion: String
    let openingMotionNote: String
    let whatIsSaved: String
    let savedItems: String
    /// Heading over the settings that clear the system clipboard.
    let emptying: String
    /// Clears the clipboard this long after a copy.
    let afterCopy: String
    /// Clears the clipboard when the screen locks or the Mac sleeps.
    let steppingAway: String
    let lockOnly: String
    let lockOrSleep: String
    /// Asked before a smaller limit removes saved copies; %d is how many.
    let trimTitleFormat: String
    let trimMessage: String
    /// Short readout on the Clipboard row; %d is the saved item count.
    let itemsCountFormat: String
    /// One-line description of the combined Finder tool.
    let finderLine: String
}

extension FeatureStrings {
    static func launchSettings(_ language: AppLanguage) -> LaunchSettingsStrings {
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

extension LaunchSettingsStrings {
    static let enUS = LaunchSettingsStrings(
        results: "Results",
        savedPlaces: "Sites, folders and scripts",
        changedRows: "Pinned, renamed and hidden results",
        oneLineRows: "One line per result",
        openingMotion: "Opening animation",
        openingMotionNote: "For fine-tuning. Most people never need this.",
        whatIsSaved: "What is saved",
        savedItems: "Saved items",
        emptying: "Empty the clipboard",
        afterCopy: "After a copy",
        steppingAway: "When I step away",
        lockOnly: "Screen locks",
        lockOrSleep: "Screen locks or sleeps",
        trimTitleFormat: "Remove older items (%d)?",
        trimMessage: "Pinned items stay. This can’t be undone.",
        itemsCountFormat: "%d items",
        finderLine: "Cut and paste, rename with a key, create new files and install disk images."
    )

    static let nl = LaunchSettingsStrings(
        results: "Resultaten",
        savedPlaces: "Sites, mappen en scripts",
        changedRows: "Vastgezette, hernoemde en verborgen resultaten",
        oneLineRows: "Eén regel per resultaat",
        openingMotion: "Openingsanimatie",
        openingMotionNote: "Voor de fijnafstelling. De meeste mensen hebben dit nooit nodig.",
        whatIsSaved: "Wat wordt bewaard",
        savedItems: "Bewaarde onderdelen",
        emptying: "Klembord leegmaken",
        afterCopy: "Na het kopiëren",
        steppingAway: "Als ik wegloop",
        lockOnly: "Bij schermvergrendeling",
        lockOrSleep: "Bij vergrendeling of sluimerstand",
        trimTitleFormat: "Oudere onderdelen verwijderen (%d)?",
        trimMessage: "Vastgezette onderdelen blijven staan. Dit kan niet ongedaan worden gemaakt.",
        itemsCountFormat: "%d onderdelen",
        finderLine: "Knippen en plakken, hernoemen met een toets, nieuwe bestanden maken en schijfkopieën installeren."
    )

    static let ptBR = LaunchSettingsStrings(
        results: "Resultados",
        savedPlaces: "Sites, pastas e scripts",
        changedRows: "Resultados fixados, renomeados e ocultos",
        oneLineRows: "Uma linha por resultado",
        openingMotion: "Animação de abertura",
        openingMotionNote: "Para ajustes finos. A maioria das pessoas nunca precisa disto.",
        whatIsSaved: "O que é salvo",
        savedItems: "Itens salvos",
        emptying: "Esvaziar a área de transferência",
        afterCopy: "Depois de copiar",
        steppingAway: "Quando eu me afastar",
        lockOnly: "Ao bloquear a tela",
        lockOrSleep: "Ao bloquear ou repousar",
        trimTitleFormat: "Remover itens mais antigos (%d)?",
        trimMessage: "Os itens fixados ficam. Isso não pode ser desfeito.",
        itemsCountFormat: "%d itens",
        finderLine: "Recorte e cole, renomeie com uma tecla, crie arquivos e instale imagens de disco."
    )

    static let tr = LaunchSettingsStrings(
        results: "Sonuçlar",
        savedPlaces: "Siteler, klasörler ve betikler",
        changedRows: "Sabitlenen, yeniden adlandırılan ve gizlenen sonuçlar",
        oneLineRows: "Her sonuç tek satırda",
        openingMotion: "Açılış animasyonu",
        openingMotionNote: "İnce ayar içindir. Çoğu kişinin buna ihtiyacı olmaz.",
        whatIsSaved: "Neler kaydedilir",
        savedItems: "Kayıtlı öğeler",
        emptying: "Panoyu boşalt",
        afterCopy: "Kopyaladıktan sonra",
        steppingAway: "Başından ayrıldığımda",
        lockOnly: "Ekran kilitlenince",
        lockOrSleep: "Ekran kilitlenince veya uyuyunca",
        trimTitleFormat: "Eski öğeler kaldırılsın mı (%d)?",
        trimMessage: "Sabitlenen öğeler kalır. Bu işlem geri alınamaz.",
        itemsCountFormat: "%d öğe",
        finderLine: "Kesip yapıştırın, tek tuşla adlandırın, yeni dosya oluşturun ve disk görüntülerini yükleyin."
    )

    static let ru = LaunchSettingsStrings(
        results: "Результаты",
        savedPlaces: "Сайты, папки и скрипты",
        changedRows: "Закреплённые, переименованные и скрытые результаты",
        oneLineRows: "Одна строка на результат",
        openingMotion: "Анимация открытия",
        openingMotionNote: "Для тонкой настройки. Большинству это не нужно.",
        whatIsSaved: "Что сохраняется",
        savedItems: "Сохранённые элементы",
        emptying: "Очистка буфера обмена",
        afterCopy: "После копирования",
        steppingAway: "Когда я отхожу",
        lockOnly: "При блокировке экрана",
        lockOrSleep: "При блокировке или сне",
        trimTitleFormat: "Удалить старые элементы (%d)?",
        trimMessage: "Закреплённые элементы останутся. Это действие нельзя отменить.",
        itemsCountFormat: "Элементов: %d",
        finderLine: "Вырезание и вставка, переименование клавишей, создание файлов и установка образов дисков."
    )

    static let es = LaunchSettingsStrings(
        results: "Resultados",
        savedPlaces: "Sitios, carpetas y scripts",
        changedRows: "Resultados fijados, renombrados y ocultos",
        oneLineRows: "Una línea por resultado",
        openingMotion: "Animación de apertura",
        openingMotionNote: "Para ajustes finos. La mayoría de las personas no lo necesita.",
        whatIsSaved: "Qué se guarda",
        savedItems: "Elementos guardados",
        emptying: "Vaciar el portapapeles",
        afterCopy: "Después de copiar",
        steppingAway: "Cuando me alejo",
        lockOnly: "Al bloquear la pantalla",
        lockOrSleep: "Al bloquear o entrar en reposo",
        trimTitleFormat: "¿Eliminar los elementos más antiguos (%d)?",
        trimMessage: "Los elementos fijados se conservan. Esta acción no se puede deshacer.",
        itemsCountFormat: "%d elementos",
        finderLine: "Corta y pega, renombra con una tecla, crea archivos nuevos e instala imágenes de disco."
    )

    static let ca = LaunchSettingsStrings(
        results: "Resultats",
        savedPlaces: "Llocs web, carpetes i scripts",
        changedRows: "Resultats fixats, reanomenats i ocults",
        oneLineRows: "Una línia per resultat",
        openingMotion: "Animació d’obertura",
        openingMotionNote: "Per a ajustos fins. La majoria de persones no ho necessita.",
        whatIsSaved: "Què es desa",
        savedItems: "Elements desats",
        emptying: "Buida el porta-retalls",
        afterCopy: "Després de copiar",
        steppingAway: "Quan m’allunyo",
        lockOnly: "En bloquejar la pantalla",
        lockOrSleep: "En bloquejar o entrar en repòs",
        trimTitleFormat: "Vols eliminar els elements més antics (%d)?",
        trimMessage: "Els elements fixats es conserven. Aquesta acció no es pot desfer.",
        itemsCountFormat: "%d elements",
        finderLine: "Retalla i enganxa, reanomena amb una tecla, crea fitxers nous i instal·la imatges de disc."
    )

    static let sk = LaunchSettingsStrings(
        results: "Výsledky",
        savedPlaces: "Weby, priečinky a skripty",
        changedRows: "Pripnuté, premenované a skryté výsledky",
        oneLineRows: "Jeden riadok na výsledok",
        openingMotion: "Animácia otvorenia",
        openingMotionNote: "Na jemné doladenie. Väčšina ľudí to nikdy nepotrebuje.",
        whatIsSaved: "Čo sa ukladá",
        savedItems: "Uložené položky",
        emptying: "Vyprázdniť schránku",
        afterCopy: "Po skopírovaní",
        steppingAway: "Keď odídem",
        lockOnly: "Pri zamknutí obrazovky",
        lockOrSleep: "Pri zamknutí alebo uspaní",
        trimTitleFormat: "Odstrániť staršie položky (%d)?",
        trimMessage: "Pripnuté položky zostanú. Túto akciu nemožno vrátiť späť.",
        itemsCountFormat: "Položiek: %d",
        finderLine: "Vystrihovanie a vkladanie, premenovanie klávesom, vytváranie súborov a inštalácia obrazov diskov."
    )

    static let cs = LaunchSettingsStrings(
        results: "Výsledky",
        savedPlaces: "Weby, složky a skripty",
        changedRows: "Připnuté, přejmenované a skryté výsledky",
        oneLineRows: "Jeden řádek na výsledek",
        openingMotion: "Animace otevření",
        openingMotionNote: "K jemnému doladění. Většina lidí to nikdy nepotřebuje.",
        whatIsSaved: "Co se ukládá",
        savedItems: "Uložené položky",
        emptying: "Vyprázdnit schránku",
        afterCopy: "Po zkopírování",
        steppingAway: "Když odejdu",
        lockOnly: "Při zamknutí obrazovky",
        lockOrSleep: "Při zamknutí nebo uspání",
        trimTitleFormat: "Odstranit starší položky (%d)?",
        trimMessage: "Připnuté položky zůstanou. Tuto akci nelze vzít zpět.",
        itemsCountFormat: "Položek: %d",
        finderLine: "Vyjmutí a vložení, přejmenování klávesou, vytváření souborů a instalace obrazů disků."
    )

    static let de = LaunchSettingsStrings(
        results: "Ergebnisse",
        savedPlaces: "Websites, Ordner und Skripte",
        changedRows: "Angeheftete, umbenannte und ausgeblendete Ergebnisse",
        oneLineRows: "Eine Zeile pro Ergebnis",
        openingMotion: "Animation beim Öffnen",
        openingMotionNote: "Zur Feinabstimmung. Die meisten brauchen das nie.",
        whatIsSaved: "Was gesichert wird",
        savedItems: "Gesicherte Objekte",
        emptying: "Zwischenablage leeren",
        afterCopy: "Nach dem Kopieren",
        steppingAway: "Wenn ich weggehe",
        lockOnly: "Bei Bildschirmsperre",
        lockOrSleep: "Bei Sperre oder Ruhezustand",
        trimTitleFormat: "Ältere Objekte entfernen (%d)?",
        trimMessage: "Angeheftete Objekte bleiben erhalten. Das kann nicht rückgängig gemacht werden.",
        itemsCountFormat: "%d Objekte",
        finderLine: "Ausschneiden und einfügen, per Taste umbenennen, neue Dateien anlegen und Images installieren."
    )

    static let fr = LaunchSettingsStrings(
        results: "Résultats",
        savedPlaces: "Sites, dossiers et scripts",
        changedRows: "Résultats épinglés, renommés et masqués",
        oneLineRows: "Une ligne par résultat",
        openingMotion: "Animation d’ouverture",
        openingMotionNote: "Pour les réglages fins. La plupart des gens n’en ont jamais besoin.",
        whatIsSaved: "Ce qui est enregistré",
        savedItems: "Éléments enregistrés",
        emptying: "Vider le presse-papiers",
        afterCopy: "Après une copie",
        steppingAway: "Quand je m’absente",
        lockOnly: "Au verrouillage de l’écran",
        lockOrSleep: "Au verrouillage ou à la mise en veille",
        trimTitleFormat: "Supprimer les éléments plus anciens (%d)\u{00A0}?",
        trimMessage: "Les éléments épinglés sont conservés. Cette action est irréversible.",
        itemsCountFormat: "%d éléments",
        finderLine: "Couper et coller, renommer avec une touche, créer des fichiers et installer des images disque."
    )

    static let it = LaunchSettingsStrings(
        results: "Risultati",
        savedPlaces: "Siti, cartelle e script",
        changedRows: "Risultati fissati, rinominati e nascosti",
        oneLineRows: "Una riga per risultato",
        openingMotion: "Animazione di apertura",
        openingMotionNote: "Per la messa a punto. Alla maggior parte delle persone non serve mai.",
        whatIsSaved: "Cosa viene salvato",
        savedItems: "Elementi salvati",
        emptying: "Svuota gli appunti",
        afterCopy: "Dopo una copia",
        steppingAway: "Quando mi allontano",
        lockOnly: "Al blocco dello schermo",
        lockOrSleep: "Al blocco o in stop",
        trimTitleFormat: "Rimuovere gli elementi meno recenti (%d)?",
        trimMessage: "Gli elementi fissati restano. Questa azione non può essere annullata.",
        itemsCountFormat: "%d elementi",
        finderLine: "Taglia e incolla, rinomina con un tasto, crea nuovi file e installa immagini disco."
    )

    static let ja = LaunchSettingsStrings(
        results: "検索結果",
        savedPlaces: "サイト、フォルダ、スクリプト",
        changedRows: "固定、名前変更、非表示にした結果",
        oneLineRows: "1件を1行で表示",
        openingMotion: "開くときのアニメーション",
        openingMotionNote: "細かい調整用です。ほとんどの人には必要ありません。",
        whatIsSaved: "保存する内容",
        savedItems: "保存済みの項目",
        emptying: "クリップボードを空にする",
        afterCopy: "コピーしたあと",
        steppingAway: "席を離れたとき",
        lockOnly: "画面ロック時",
        lockOrSleep: "画面ロック時またはスリープ時",
        trimTitleFormat: "古い項目を削除しますか（%d件）？",
        trimMessage: "固定した項目は残ります。この操作は取り消せません。",
        itemsCountFormat: "%d件",
        finderLine: "切り取りと貼り付け、キーでの名前変更、新規ファイル作成、ディスクイメージのインストール。"
    )

    static let ko = LaunchSettingsStrings(
        results: "결과",
        savedPlaces: "사이트, 폴더 및 스크립트",
        changedRows: "고정하거나 이름을 바꾸거나 숨긴 결과",
        oneLineRows: "결과를 한 줄로 표시",
        openingMotion: "열기 애니메이션",
        openingMotionNote: "세밀한 조정용입니다. 대부분은 필요하지 않습니다.",
        whatIsSaved: "저장되는 내용",
        savedItems: "저장된 항목",
        emptying: "클립보드 비우기",
        afterCopy: "복사한 후",
        steppingAway: "자리를 비울 때",
        lockOnly: "화면이 잠길 때",
        lockOrSleep: "화면이 잠기거나 잠자기할 때",
        trimTitleFormat: "오래된 항목을 제거할까요(%d개)?",
        trimMessage: "고정된 항목은 유지됩니다. 이 작업은 취소할 수 없습니다.",
        itemsCountFormat: "%d개 항목",
        finderLine: "잘라내기 및 붙여넣기, 키로 이름 바꾸기, 새 파일 만들기 및 디스크 이미지 설치."
    )

    static let zhHans = LaunchSettingsStrings(
        results: "结果",
        savedPlaces: "网站、文件夹和脚本",
        changedRows: "已固定、重命名和隐藏的结果",
        oneLineRows: "每个结果一行",
        openingMotion: "打开动画",
        openingMotionNote: "用于细微调整，大多数人用不到。",
        whatIsSaved: "保存的内容",
        savedItems: "已保存的项目",
        emptying: "清空剪贴板",
        afterCopy: "复制之后",
        steppingAway: "我离开时",
        lockOnly: "屏幕锁定时",
        lockOrSleep: "屏幕锁定或睡眠时",
        trimTitleFormat: "移除较旧的项目（%d）？",
        trimMessage: "已固定的项目会保留。此操作无法撤销。",
        itemsCountFormat: "%d 项",
        finderLine: "剪切和粘贴、按键重命名、新建文件以及安装磁盘映像。"
    )

    static let zhTW = LaunchSettingsStrings(
        results: "結果",
        savedPlaces: "網站、檔案夾和指令碼",
        changedRows: "已釘選、重新命名和隱藏的結果",
        oneLineRows: "每個結果一行",
        openingMotion: "開啟動畫",
        openingMotionNote: "用於細部調整，大多數人用不到。",
        whatIsSaved: "儲存的內容",
        savedItems: "已儲存的項目",
        emptying: "清空剪貼簿",
        afterCopy: "拷貝之後",
        steppingAway: "我離開時",
        lockOnly: "螢幕鎖定時",
        lockOrSleep: "螢幕鎖定或睡眠時",
        trimTitleFormat: "移除較舊的項目（%d）？",
        trimMessage: "已釘選的項目會保留。此動作無法還原。",
        itemsCountFormat: "%d 項目",
        finderLine: "剪下與貼上、按鍵重新命名、新增檔案以及安裝磁碟映像檔。"
    )

    static let zhHK = LaunchSettingsStrings(
        results: "結果",
        savedPlaces: "網站、資料夾和指令碼",
        changedRows: "已釘選、重新命名和隱藏的結果",
        oneLineRows: "每個結果一行",
        openingMotion: "開啟動畫",
        openingMotionNote: "用於細微調整，大部分人都用不到。",
        whatIsSaved: "儲存的內容",
        savedItems: "已儲存的項目",
        emptying: "清空剪貼板",
        afterCopy: "複製之後",
        steppingAway: "我離開時",
        lockOnly: "螢幕鎖定時",
        lockOrSleep: "螢幕鎖定或睡眠時",
        trimTitleFormat: "移除較舊的項目（%d）？",
        trimMessage: "已釘選的項目會保留。此動作無法還原。",
        itemsCountFormat: "%d 項目",
        finderLine: "剪下及貼上、按鍵重新命名、新增檔案及安裝磁碟映像檔。"
    )

    static let uk = LaunchSettingsStrings(
        results: "Результати",
        savedPlaces: "Сайти, папки та скрипти",
        changedRows: "Закріплені, перейменовані та приховані результати",
        oneLineRows: "Один рядок на результат",
        openingMotion: "Анімація відкриття",
        openingMotionNote: "Для тонкого налаштування. Більшості це не потрібно.",
        whatIsSaved: "Що зберігається",
        savedItems: "Збережені елементи",
        emptying: "Очищення буфера обміну",
        afterCopy: "Після копіювання",
        steppingAway: "Коли я відходжу",
        lockOnly: "Під час блокування екрана",
        lockOrSleep: "Під час блокування або сну",
        trimTitleFormat: "Видалити старіші елементи (%d)?",
        trimMessage: "Закріплені елементи залишаться. Цю дію не можна скасувати.",
        itemsCountFormat: "Елементів: %d",
        finderLine: "Вирізання і вставлення, перейменування клавішею, створення файлів та встановлення образів дисків."
    )
}
