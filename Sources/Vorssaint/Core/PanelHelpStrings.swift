// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

/// What each reading in the popover means, shown when the pointer rests on it.
struct PanelHelpStrings {
    let cpu: String
    let gpu: String
    let memory: String
    let compressed: String
    let cached: String
    let swap: String
    let used: String
    let apps: String
    let free: String
    let uptime: String
    let source: String
    let time: String
    let temperature: String
    let health: String
    let cycles: String
    let adapter: String
    let target: String
    let sensor: String
    let fan: String
    let charge: String
    let cancellation: String
    let noiseOff: String
    let transparency: String
}

extension FeatureStrings {
    static func panelHelp(_ language: AppLanguage) -> PanelHelpStrings {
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

extension PanelHelpStrings {
    static let enUS = PanelHelpStrings(
        cpu: "How hot and how busy the processor is. Click for the apps using it.",
        gpu: "How hot and how busy the graphics chip is. Click for the apps using it.",
        memory: "Memory in use now. Click for the apps using the most.",
        compressed: "Memory macOS has squeezed smaller to make room for more.",
        cached: "Recently used files kept in memory so they open faster. macOS frees it when needed.",
        swap: "Data moved from memory to the disk. A lot of it can slow the Mac down.",
        used: "All memory in use by apps and macOS.",
        apps: "Memory your open apps are using.",
        free: "Installed memory not in use, cached files included.",
        uptime: "Time since the Mac last started up.",
        source: "What the Mac is running on now: the charger or its battery.",
        time: "How long the battery should last at the current use. Shown only on battery.",
        temperature: "How warm the battery is. Heat wears it out faster.",
        health: "How much charge the battery can still hold compared with when it was new. Below 80%, consider service.",
        cycles: "Full charges used so far. Several partial charges add up to one.",
        adapter: "The most power the connected charger can deliver.",
        target: "The speed the fans are asked to reach. A dash means macOS decides.",
        sensor: "The hottest sensor on this chip.",
        fan: "How fast this fan is turning now, in turns per minute.",
        charge: "Charge left.",
        cancellation: "Blocks the sound around you.",
        noiseOff: "No noise cancellation and no transparency. Uses the least battery.",
        transparency: "Lets the sound around you in."
    )

    static let nl = PanelHelpStrings(
        cpu: "Hoe warm en hoe druk de processor is. Klik voor de apps die hem gebruiken.",
        gpu: "Hoe warm en hoe druk de grafische chip is. Klik voor de apps die hem gebruiken.",
        memory: "Geheugen dat nu in gebruik is. Klik voor de grootste gebruikers.",
        compressed: "Geheugen dat macOS kleiner heeft gemaakt om ruimte te winnen.",
        cached: "Recent gebruikte bestanden die in het geheugen blijven en zo sneller openen. macOS maakt dit vrij als het nodig is.",
        swap: "Gegevens die van het geheugen naar de schijf zijn verplaatst. Veel hiervan kan de Mac vertragen.",
        used: "Al het geheugen dat apps en macOS gebruiken.",
        apps: "Geheugen dat je geopende apps gebruiken.",
        free: "Geheugen dat niet in gebruik is, inclusief bestanden in de cache.",
        uptime: "Tijd sinds de Mac voor het laatst is opgestart.",
        source: "Waar de Mac nu op werkt: de lader of de batterij.",
        time: "Hoelang de batterij nog meegaat bij het huidige gebruik. Alleen zichtbaar op batterijstroom.",
        temperature: "Hoe warm de batterij is. Door warmte slijt hij sneller.",
        health: "Hoeveel lading de batterij nog kan bevatten vergeleken met nieuw. Overweeg onderhoud onder 80%.",
        cycles: "Aantal volledige laadbeurten tot nu toe. Meerdere gedeeltelijke tellen op tot één.",
        adapter: "Het hoogste vermogen dat de aangesloten lader kan leveren.",
        target: "De snelheid die de ventilatoren moeten halen. Een streepje betekent dat macOS beslist.",
        sensor: "De warmste sensor op deze chip.",
        fan: "Hoe snel deze ventilator nu draait, in toeren per minuut.",
        charge: "Resterende lading.",
        cancellation: "Dempt het geluid om je heen.",
        noiseOff: "Geen ruisonderdrukking en geen transparantie. Verbruikt de minste batterij.",
        transparency: "Laat het geluid om je heen door."
    )

    static let ptBR = PanelHelpStrings(
        cpu: "A temperatura e o uso do processador. Clique para ver os apps que o usam.",
        gpu: "A temperatura e o uso do chip gráfico. Clique para ver os apps que o usam.",
        memory: "Memória em uso agora. Clique para ver os apps que mais usam.",
        compressed: "Memória que o macOS compactou para liberar espaço.",
        cached: "Arquivos recentes mantidos na memória para abrir mais rápido. O macOS a libera quando precisa.",
        swap: "Dados movidos da memória para o disco. Em excesso, podem deixar o Mac lento.",
        used: "Toda a memória em uso pelos apps e pelo macOS.",
        apps: "Memória usada pelos apps abertos.",
        free: "Memória instalada que não está em uso, incluindo arquivos em cache.",
        uptime: "Tempo desde a última inicialização do Mac.",
        source: "O que alimenta o Mac agora: o carregador ou a bateria.",
        time: "Quanto a bateria deve durar no uso atual. Aparece só ao usar a bateria.",
        temperature: "A temperatura da bateria. O calor a desgasta mais rápido.",
        health: "Quanta carga a bateria ainda guarda em comparação com uma nova. Abaixo de 80%, considere o reparo.",
        cycles: "Cargas completas usadas até agora. Várias cargas parciais somam uma.",
        adapter: "A potência máxima que o carregador conectado pode fornecer.",
        target: "A velocidade pedida às ventoinhas. Um traço indica que o macOS decide.",
        sensor: "O sensor mais quente deste chip.",
        fan: "A velocidade atual desta ventoinha, em rotações por minuto.",
        charge: "Carga restante.",
        cancellation: "Bloqueia o som ao seu redor.",
        noiseOff: "Sem cancelamento de ruído e sem transparência. Gasta menos bateria.",
        transparency: "Deixa entrar o som ao seu redor."
    )

    static let tr = PanelHelpStrings(
        cpu: "İşlemcinin sıcaklığı ve yoğunluğu. Kullanan uygulamalar için tıkla.",
        gpu: "Grafik yongasının sıcaklığı ve yoğunluğu. Kullanan uygulamalar için tıkla.",
        memory: "Şu anda kullanılan bellek. En çok kullanan uygulamalar için tıkla.",
        compressed: "macOS’in yer açmak için sıkıştırdığı bellek.",
        cached: "Daha hızlı açılsın diye bellekte tutulan son dosyalar. macOS gerektiğinde boşaltır.",
        swap: "Bellekten diske taşınan veriler. Fazlası Mac’i yavaşlatabilir.",
        used: "Uygulamaların ve macOS’in kullandığı tüm bellek.",
        apps: "Açık uygulamaların kullandığı bellek.",
        free: "Önbellekteki dosyalar dahil, kullanılmayan bellek.",
        uptime: "Mac’in son açılışından bu yana geçen süre.",
        source: "Mac’in şu anki güç kaynağı: şarj aleti veya pil.",
        time: "Pilin şu anki kullanımla ne kadar dayanacağı. Yalnızca pil kullanılırken görünür.",
        temperature: "Pilin sıcaklığı. Isı pili daha hızlı yıpratır.",
        health: "Pilin yeni haline göre hâlâ ne kadar şarj tutabildiği. %80’in altında servis düşün.",
        cycles: "Şimdiye kadarki tam şarj sayısı. Birkaç kısmi şarj bir tam şarj eder.",
        adapter: "Bağlı şarj aletinin verebileceği en yüksek güç.",
        target: "Fanlardan istenen hız. Çizgi, kararı macOS’in verdiğini gösterir.",
        sensor: "Bu yongadaki en sıcak sensör.",
        fan: "Bu fanın şu anki hızı, dakikadaki devir olarak.",
        charge: "Kalan şarj.",
        cancellation: "Çevrendeki sesi engeller.",
        noiseOff: "Gürültü engelleme ve şeffaflık kapalı. En az pili harcar.",
        transparency: "Çevrendeki sesi içeri alır."
    )

    static let ru = PanelHelpStrings(
        cpu: "Температура и загрузка процессора. Нажмите, чтобы увидеть приложения, которые его используют.",
        gpu: "Температура и загрузка графического чипа. Нажмите, чтобы увидеть приложения, которые его используют.",
        memory: "Память, занятая сейчас. Нажмите, чтобы увидеть самые требовательные приложения.",
        compressed: "Память, которую macOS сжала, чтобы освободить место.",
        cached: "Недавние файлы, которые хранятся в памяти и открываются быстрее. macOS освобождает её при необходимости.",
        swap: "Данные, перенесённые из памяти на диск. Если их много, Mac может замедлиться.",
        used: "Вся память, занятая приложениями и macOS.",
        apps: "Память, занятая открытыми приложениями.",
        free: "Незанятая память, включая кэшированные файлы.",
        uptime: "Время с последнего запуска Mac.",
        source: "От чего сейчас работает Mac: от зарядного устройства или аккумулятора.",
        time: "На сколько хватит аккумулятора при текущей нагрузке. Видно только при работе от него.",
        temperature: "Температура аккумулятора. От тепла он изнашивается быстрее.",
        health: "Сколько заряда аккумулятор ещё держит по сравнению с новым. Ниже 80% стоит подумать о замене.",
        cycles: "Число полных зарядок. Несколько частичных складываются в одну.",
        adapter: "Наибольшая мощность подключённого зарядного устройства.",
        target: "Скорость, которой должны достичь вентиляторы. Прочерк означает, что решает macOS.",
        sensor: "Самый горячий датчик этого чипа.",
        fan: "Текущая скорость этого вентилятора в оборотах в минуту.",
        charge: "Оставшийся заряд.",
        cancellation: "Заглушает звуки вокруг.",
        noiseOff: "Без шумоподавления и прозрачности. Меньше всего расходует заряд.",
        transparency: "Пропускает звуки вокруг."
    )

    static let es = PanelHelpStrings(
        cpu: "La temperatura y el uso del procesador. Haz clic para ver las apps que lo usan.",
        gpu: "La temperatura y el uso del chip gráfico. Haz clic para ver las apps que lo usan.",
        memory: "Memoria en uso ahora. Haz clic para ver las apps que más usan.",
        compressed: "Memoria que macOS ha comprimido para hacer sitio.",
        cached: "Archivos recientes guardados en memoria para abrirlos más rápido. macOS la libera cuando hace falta.",
        swap: "Datos pasados de la memoria al disco. Si son muchos, el Mac puede ir más lento.",
        used: "Toda la memoria que usan las apps y macOS.",
        apps: "Memoria que usan tus apps abiertas.",
        free: "Memoria instalada sin usar, incluidos los archivos en caché.",
        uptime: "Tiempo desde el último arranque del Mac.",
        source: "Lo que alimenta el Mac ahora: el cargador o la batería.",
        time: "Cuánto debería durar la batería con el uso actual. Solo aparece al usar la batería.",
        temperature: "La temperatura de la batería. El calor la desgasta antes.",
        health: "Cuánta carga admite aún la batería en comparación con una nueva. Por debajo del 80%, plantéate repararla.",
        cycles: "Cargas completas hasta ahora. Varias cargas parciales suman una.",
        adapter: "La potencia máxima que puede dar el cargador conectado.",
        target: "La velocidad que se pide a los ventiladores. Un guion indica que decide macOS.",
        sensor: "El sensor más caliente de este chip.",
        fan: "La velocidad actual de este ventilador, en revoluciones por minuto.",
        charge: "Carga restante.",
        cancellation: "Bloquea el sonido a tu alrededor.",
        noiseOff: "Sin cancelación de ruido ni transparencia. Es lo que menos batería gasta.",
        transparency: "Deja entrar el sonido a tu alrededor."
    )

    static let ca = PanelHelpStrings(
        cpu: "La temperatura i l’ús del processador. Fes clic per veure les apps que l’usen.",
        gpu: "La temperatura i l’ús del xip gràfic. Fes clic per veure les apps que l’usen.",
        memory: "Memòria en ús ara. Fes clic per veure les apps que n’usen més.",
        compressed: "Memòria que macOS ha comprimit per fer lloc.",
        cached: "Fitxers recents desats a la memòria perquè s’obrin més de pressa. macOS l’allibera quan cal.",
        swap: "Dades passades de la memòria al disc. Si n’hi ha moltes, el Mac pot anar més lent.",
        used: "Tota la memòria que usen les apps i macOS.",
        apps: "Memòria que usen les apps obertes.",
        free: "Memòria instal·lada sense usar, inclosos els fitxers a la cau.",
        uptime: "Temps des de l’última arrencada del Mac.",
        source: "Què alimenta el Mac ara: el carregador o la bateria.",
        time: "Quant hauria de durar la bateria amb l’ús actual. Només es mostra en usar la bateria.",
        temperature: "La temperatura de la bateria. La calor la desgasta abans.",
        health: "Quanta càrrega admet encara la bateria en comparació amb una de nova. Per sota del 80%, planteja’t reparar-la.",
        cycles: "Càrregues completes fins ara. Diverses càrregues parcials en sumen una.",
        adapter: "La potència màxima que pot donar el carregador connectat.",
        target: "La velocitat que es demana als ventiladors. Un guió indica que decideix macOS.",
        sensor: "El sensor més calent d’aquest xip.",
        fan: "La velocitat actual d’aquest ventilador, en revolucions per minut.",
        charge: "Càrrega restant.",
        cancellation: "Bloqueja el so del teu voltant.",
        noiseOff: "Sense cancel·lació de soroll ni transparència. És el que gasta menys bateria.",
        transparency: "Deixa entrar el so del teu voltant."
    )

    static let sk = PanelHelpStrings(
        cpu: "Teplota a vyťaženie procesora. Kliknutím zobrazíte aplikácie, ktoré ho používajú.",
        gpu: "Teplota a vyťaženie grafického čipu. Kliknutím zobrazíte aplikácie, ktoré ho používajú.",
        memory: "Práve používaná pamäť. Kliknutím zobrazíte najnáročnejšie aplikácie.",
        compressed: "Pamäť, ktorú macOS stlačil, aby získal miesto.",
        cached: "Nedávne súbory ponechané v pamäti, aby sa otvárali rýchlejšie. macOS ju v prípade potreby uvoľní.",
        swap: "Údaje presunuté z pamäte na disk. Veľké množstvo môže Mac spomaliť.",
        used: "Všetka pamäť, ktorú používajú aplikácie a macOS.",
        apps: "Pamäť, ktorú používajú otvorené aplikácie.",
        free: "Nepoužívaná pamäť vrátane súborov v cache.",
        uptime: "Čas od posledného spustenia Macu.",
        source: "Z čoho je Mac práve napájaný: z nabíjačky alebo batérie.",
        time: "Ako dlho vydrží batéria pri súčasnom používaní. Zobrazuje sa len pri napájaní z batérie.",
        temperature: "Teplota batérie. Teplo ju opotrebúva rýchlejšie.",
        health: "Koľko nabitia batéria ešte udrží v porovnaní s novou. Pod 80% zvážte servis.",
        cycles: "Počet úplných nabití. Viaceré čiastočné sa sčítajú do jedného.",
        adapter: "Najvyšší výkon, ktorý dokáže dodať pripojená nabíjačka.",
        target: "Rýchlosť, ktorú majú ventilátory dosiahnuť. Pomlčka znamená, že rozhoduje macOS.",
        sensor: "Najteplejší snímač tohto čipu.",
        fan: "Aktuálna rýchlosť tohto ventilátora v otáčkach za minútu.",
        charge: "Zostávajúce nabitie.",
        cancellation: "Tlmí zvuky okolo vás.",
        noiseOff: "Bez potlačenia hluku a bez priepustnosti. Spotrebuje najmenej batérie.",
        transparency: "Prepúšťa zvuky okolo vás."
    )

    static let cs = PanelHelpStrings(
        cpu: "Teplota a vytížení procesoru. Kliknutím zobrazíte aplikace, které ho používají.",
        gpu: "Teplota a vytížení grafického čipu. Kliknutím zobrazíte aplikace, které ho používají.",
        memory: "Právě používaná paměť. Kliknutím zobrazíte nejnáročnější aplikace.",
        compressed: "Paměť, kterou macOS zkomprimoval, aby získal místo.",
        cached: "Nedávné soubory ponechané v paměti, aby se otevíraly rychleji. macOS ji v případě potřeby uvolní.",
        swap: "Data přesunutá z paměti na disk. Velké množství může Mac zpomalit.",
        used: "Veškerá paměť, kterou používají aplikace a macOS.",
        apps: "Paměť, kterou používají otevřené aplikace.",
        free: "Nepoužívaná paměť včetně souborů v mezipaměti.",
        uptime: "Čas od posledního spuštění Macu.",
        source: "Z čeho je Mac právě napájen: z nabíječky nebo baterie.",
        time: "Jak dlouho vydrží baterie při současném používání. Zobrazuje se jen při napájení z baterie.",
        temperature: "Teplota baterie. Teplo ji opotřebovává rychleji.",
        health: "Kolik nabití baterie ještě udrží ve srovnání s novou. Pod 80% zvažte servis.",
        cycles: "Počet úplných nabití. Několik částečných se sčítá do jednoho.",
        adapter: "Nejvyšší výkon, který dokáže dodat připojená nabíječka.",
        target: "Rychlost, které mají ventilátory dosáhnout. Pomlčka znamená, že rozhoduje macOS.",
        sensor: "Nejteplejší snímač tohoto čipu.",
        fan: "Aktuální rychlost tohoto ventilátoru v otáčkách za minutu.",
        charge: "Zbývající nabití.",
        cancellation: "Tlumí zvuky kolem vás.",
        noiseOff: "Bez potlačení hluku a bez propustnosti. Spotřebuje nejméně baterie.",
        transparency: "Propouští zvuky kolem vás."
    )

    static let de = PanelHelpStrings(
        cpu: "Temperatur und Auslastung des Prozessors. Klicken zeigt die Apps, die ihn nutzen.",
        gpu: "Temperatur und Auslastung des Grafikchips. Klicken zeigt die Apps, die ihn nutzen.",
        memory: "Derzeit belegter Speicher. Klicken zeigt die Apps mit dem größten Verbrauch.",
        compressed: "Speicher, den macOS komprimiert hat, um Platz zu schaffen.",
        cached: "Zuletzt genutzte Dateien, die im Speicher bleiben und so schneller öffnen. macOS gibt ihn bei Bedarf frei.",
        swap: "Daten, die vom Speicher auf das Laufwerk verschoben wurden. Viel davon kann den Mac verlangsamen.",
        used: "Der gesamte von Apps und macOS belegte Speicher.",
        apps: "Speicher, den geöffnete Apps belegen.",
        free: "Nicht belegter Speicher, einschließlich Dateien im Cache.",
        uptime: "Zeit seit dem letzten Start des Mac.",
        source: "Womit der Mac gerade läuft: Netzteil oder Batterie.",
        time: "Wie lange die Batterie bei aktueller Nutzung reicht. Nur im Batteriebetrieb sichtbar.",
        temperature: "Temperatur der Batterie. Wärme lässt sie schneller altern.",
        health: "Wie viel Ladung die Batterie im Vergleich zum Neuzustand noch fasst. Unter 80% ist ein Service sinnvoll.",
        cycles: "Bisherige volle Ladungen. Mehrere Teilladungen ergeben zusammen eine.",
        adapter: "Die höchste Leistung, die das angeschlossene Netzteil liefern kann.",
        target: "Die Drehzahl, die die Lüfter erreichen sollen. Ein Strich bedeutet, dass macOS entscheidet.",
        sensor: "Der heißeste Sensor auf diesem Chip.",
        fan: "Aktuelle Drehzahl dieses Lüfters in Umdrehungen pro Minute.",
        charge: "Verbleibende Ladung.",
        cancellation: "Blendet Umgebungsgeräusche aus.",
        noiseOff: "Keine Geräuschunterdrückung und keine Transparenz. Verbraucht am wenigsten Batterie.",
        transparency: "Lässt Umgebungsgeräusche durch."
    )

    static let fr = PanelHelpStrings(
        cpu: "La température et l’activité du processeur. Cliquez pour voir les apps qui l’utilisent.",
        gpu: "La température et l’activité de la puce graphique. Cliquez pour voir les apps qui l’utilisent.",
        memory: "Mémoire utilisée en ce moment. Cliquez pour voir les apps les plus gourmandes.",
        compressed: "Mémoire que macOS a compressée pour faire de la place.",
        cached: "Fichiers récents gardés en mémoire pour s’ouvrir plus vite. macOS la libère au besoin.",
        swap: "Données déplacées de la mémoire vers le disque. En grande quantité, elles peuvent ralentir le Mac.",
        used: "Toute la mémoire utilisée par les apps et macOS.",
        apps: "Mémoire utilisée par vos apps ouvertes.",
        free: "Mémoire installée non utilisée, fichiers en cache compris.",
        uptime: "Temps écoulé depuis le dernier démarrage du Mac.",
        source: "Ce qui alimente le Mac en ce moment : le chargeur ou la batterie.",
        time: "Autonomie estimée selon l’utilisation actuelle. Affichée seulement sur batterie.",
        temperature: "La température de la batterie. La chaleur l’use plus vite.",
        health: "La charge que la batterie peut encore contenir par rapport à une neuve. Sous 80 %, pensez à la faire réparer.",
        cycles: "Charges complètes effectuées. Plusieurs charges partielles en font une.",
        adapter: "La puissance maximale que peut fournir le chargeur branché.",
        target: "La vitesse demandée aux ventilateurs. Un tiret indique que macOS décide.",
        sensor: "Le capteur le plus chaud de cette puce.",
        fan: "La vitesse actuelle de ce ventilateur, en tours par minute.",
        charge: "Charge restante.",
        cancellation: "Bloque les sons autour de vous.",
        noiseOff: "Ni réduction de bruit ni transparence. Consomme le moins de batterie.",
        transparency: "Laisse passer les sons autour de vous."
    )

    static let it = PanelHelpStrings(
        cpu: "Temperatura e utilizzo del processore. Fai clic per vedere le app che lo usano.",
        gpu: "Temperatura e utilizzo del chip grafico. Fai clic per vedere le app che lo usano.",
        memory: "Memoria in uso ora. Fai clic per vedere le app che ne usano di più.",
        compressed: "Memoria che macOS ha compresso per fare spazio.",
        cached: "File recenti tenuti in memoria per aprirsi più in fretta. macOS la libera quando serve.",
        swap: "Dati spostati dalla memoria al disco. Se sono molti, il Mac può rallentare.",
        used: "Tutta la memoria usata dalle app e da macOS.",
        apps: "Memoria usata dalle app aperte.",
        free: "Memoria installata non in uso, compresi i file nella cache.",
        uptime: "Tempo trascorso dall’ultimo avvio del Mac.",
        source: "Cosa alimenta il Mac ora: il caricatore o la batteria.",
        time: "Quanto dovrebbe durare la batteria con l’uso attuale. Appare solo quando si usa la batteria.",
        temperature: "La temperatura della batteria. Il calore la consuma prima.",
        health: "Quanta carica può ancora contenere la batteria rispetto a una nuova. Sotto l’80%, valuta l’assistenza.",
        cycles: "Cariche complete finora. Più cariche parziali ne formano una.",
        adapter: "La potenza massima che il caricatore collegato può fornire.",
        target: "La velocità richiesta alle ventole. Un trattino indica che decide macOS.",
        sensor: "Il sensore più caldo di questo chip.",
        fan: "La velocità attuale di questa ventola, in giri al minuto.",
        charge: "Carica rimanente.",
        cancellation: "Blocca i suoni intorno a te.",
        noiseOff: "Senza cancellazione del rumore né trasparenza. Consuma meno batteria.",
        transparency: "Lascia entrare i suoni intorno a te."
    )

    static let ja = PanelHelpStrings(
        cpu: "プロセッサの温度と使用率です。クリックすると使用中のアプリを表示します。",
        gpu: "グラフィックチップの温度と使用率です。クリックすると使用中のアプリを表示します。",
        memory: "現在使用中のメモリです。クリックすると使用量の多いアプリを表示します。",
        compressed: "空きを増やすためにmacOSが圧縮したメモリです。",
        cached: "すばやく開けるようにメモリに残した最近のファイルです。必要になるとmacOSが解放します。",
        swap: "メモリからディスクに移されたデータです。多いとMacが遅くなることがあります。",
        used: "アプリとmacOSが使用しているすべてのメモリです。",
        apps: "開いているアプリが使用しているメモリです。",
        free: "使用されていないメモリです。キャッシュされたファイルも含みます。",
        uptime: "Macが最後に起動してからの時間です。",
        source: "Macの現在の電源です。充電器またはバッテリーです。",
        time: "現在の使い方でバッテリーが持つ時間の目安です。バッテリー使用時のみ表示します。",
        temperature: "バッテリーの温度です。熱は劣化を早めます。",
        health: "新品と比べてバッテリーが蓄えられる量です。80%を下回ったら修理を検討してください。",
        cycles: "これまでのフル充電の回数です。部分的な充電は合計して1回と数えます。",
        adapter: "接続中の充電器が供給できる最大電力です。",
        target: "ファンに指示している回転数です。ダッシュはmacOSの自動制御を示します。",
        sensor: "このチップで最も熱いセンサーの温度です。",
        fan: "このファンの現在の回転数（1分あたり）です。",
        charge: "バッテリー残量です。",
        cancellation: "周囲の音を遮ります。",
        noiseOff: "ノイズキャンセリングも外部音取り込みも使いません。電池の消費が最も少なくなります。",
        transparency: "周囲の音を取り込みます。"
    )

    static let ko = PanelHelpStrings(
        cpu: "프로세서의 온도와 사용률입니다. 클릭하면 사용 중인 앱을 볼 수 있습니다.",
        gpu: "그래픽 칩의 온도와 사용률입니다. 클릭하면 사용 중인 앱을 볼 수 있습니다.",
        memory: "현재 사용 중인 메모리입니다. 클릭하면 가장 많이 쓰는 앱을 볼 수 있습니다.",
        compressed: "공간을 확보하려고 macOS가 압축한 메모리입니다.",
        cached: "더 빨리 열리도록 메모리에 보관한 최근 파일입니다. 필요하면 macOS가 비웁니다.",
        swap: "메모리에서 디스크로 옮긴 데이터입니다. 많으면 Mac이 느려질 수 있습니다.",
        used: "앱과 macOS가 사용 중인 전체 메모리입니다.",
        apps: "열려 있는 앱이 사용 중인 메모리입니다.",
        free: "캐시된 파일을 포함해 사용하지 않는 메모리입니다.",
        uptime: "Mac을 마지막으로 시동한 후 지난 시간입니다.",
        source: "Mac의 현재 전원입니다. 충전기 또는 배터리입니다.",
        time: "현재 사용량으로 배터리를 쓸 수 있는 시간입니다. 배터리 사용 중에만 표시됩니다.",
        temperature: "배터리의 온도입니다. 열은 배터리를 더 빨리 닳게 합니다.",
        health: "새 배터리와 비교해 아직 충전할 수 있는 양입니다. 80% 미만이면 서비스를 고려하세요.",
        cycles: "지금까지의 완전 충전 횟수입니다. 부분 충전은 합쳐서 한 번으로 셉니다.",
        adapter: "연결된 충전기가 공급할 수 있는 최대 전력입니다.",
        target: "팬에 요청한 속도입니다. 줄표는 macOS가 결정한다는 뜻입니다.",
        sensor: "이 칩에서 가장 뜨거운 센서입니다.",
        fan: "이 팬의 현재 분당 회전수입니다.",
        charge: "남은 충전량입니다.",
        cancellation: "주변 소리를 차단합니다.",
        noiseOff: "소음 제거와 주변음 허용을 모두 끕니다. 배터리를 가장 적게 씁니다.",
        transparency: "주변 소리를 들려줍니다."
    )

    static let zhHans = PanelHelpStrings(
        cpu: "处理器的温度和占用率。点击可查看正在使用它的 App。",
        gpu: "图形芯片的温度和占用率。点击可查看正在使用它的 App。",
        memory: "当前使用的内存。点击可查看占用最多的 App。",
        compressed: "macOS 为腾出空间而压缩的内存。",
        cached: "保留在内存中以便更快打开的近期文件。需要时 macOS 会释放。",
        swap: "从内存移到磁盘的数据。过多时 Mac 可能变慢。",
        used: "App 和 macOS 使用的全部内存。",
        apps: "已打开的 App 使用的内存。",
        free: "未使用的内存，包括已缓存的文件。",
        uptime: "Mac 上次启动以来的时间。",
        source: "Mac 当前的电源：充电器或电池。",
        time: "按当前用量估算的电池可用时间。仅在使用电池时显示。",
        temperature: "电池的温度。高温会加快老化。",
        health: "与全新时相比，电池还能储存的电量。低于 80% 时可考虑维修。",
        cycles: "迄今的完整充电次数。多次部分充电合计为一次。",
        adapter: "已连接的充电器可提供的最大功率。",
        target: "要求风扇达到的转速。短横线表示由 macOS 决定。",
        sensor: "此芯片上最热的传感器。",
        fan: "此风扇当前每分钟的转数。",
        charge: "剩余电量。",
        cancellation: "隔绝周围的声音。",
        noiseOff: "关闭降噪和通透模式，最省电。",
        transparency: "让周围的声音传入。"
    )

    static let zhTW = PanelHelpStrings(
        cpu: "處理器的溫度和使用率。點按可查看正在使用它的 App。",
        gpu: "圖形晶片的溫度和使用率。點按可查看正在使用它的 App。",
        memory: "目前使用的記憶體。點按可查看用量最多的 App。",
        compressed: "macOS 為騰出空間而壓縮的記憶體。",
        cached: "保留在記憶體中以便更快打開的近期檔案。需要時 macOS 會釋放。",
        swap: "從記憶體移到磁碟的資料。過多時 Mac 可能變慢。",
        used: "App 和 macOS 使用的全部記憶體。",
        apps: "已打開的 App 使用的記憶體。",
        free: "未使用的記憶體，包括已快取的檔案。",
        uptime: "Mac 上次開機以來的時間。",
        source: "Mac 目前的電源：充電器或電池。",
        time: "依目前用量估算的電池可用時間。僅在使用電池時顯示。",
        temperature: "電池的溫度。高溫會加快老化。",
        health: "與全新時相比，電池還能儲存的電量。低於 80% 時可考慮維修。",
        cycles: "至今的完整充電次數。多次部分充電合計為一次。",
        adapter: "已連接的充電器可提供的最大功率。",
        target: "要求風扇達到的轉速。短橫線表示由 macOS 決定。",
        sensor: "此晶片上最熱的感測器。",
        fan: "此風扇目前每分鐘的轉數。",
        charge: "剩餘電量。",
        cancellation: "隔絕周圍的聲音。",
        noiseOff: "關閉降噪和通透模式，最省電。",
        transparency: "讓周圍的聲音傳入。"
    )

    static let zhHK = PanelHelpStrings(
        cpu: "處理器的溫度和使用率。點按可查看正在使用它的 App。",
        gpu: "圖形晶片的溫度和使用率。點按可查看正在使用它的 App。",
        memory: "目前使用的記憶體。點按可查看用量最多的 App。",
        compressed: "macOS 為騰出空間而壓縮的記憶體。",
        cached: "保留在記憶體中以便更快打開的近期檔案。需要時 macOS 會釋放。",
        swap: "從記憶體移到磁碟的資料。過多時 Mac 可能變慢。",
        used: "App 和 macOS 使用的全部記憶體。",
        apps: "已打開的 App 使用的記憶體。",
        free: "未使用的記憶體，包括已快取的檔案。",
        uptime: "Mac 上次開機以來的時間。",
        source: "Mac 目前的電源：充電器或電池。",
        time: "依目前用量估算的電池可用時間。僅在使用電池時顯示。",
        temperature: "電池的溫度。高溫會加快老化。",
        health: "與全新時相比，電池還能儲存的電量。低於 80% 時可考慮維修。",
        cycles: "至今的完整充電次數。多次部分充電合計為一次。",
        adapter: "已連接的充電器可提供的最大功率。",
        target: "要求風扇達到的轉速。短橫線表示由 macOS 決定。",
        sensor: "此晶片上最熱的感測器。",
        fan: "此風扇目前每分鐘的轉數。",
        charge: "剩餘電量。",
        cancellation: "隔絕周圍的聲音。",
        noiseOff: "關閉降噪和通透模式，最省電。",
        transparency: "讓周圍的聲音傳入。"
    )

    static let uk = PanelHelpStrings(
        cpu: "Температура й завантаження процесора. Натисніть, щоб побачити програми, які його використовують.",
        gpu: "Температура й завантаження графічного чипа. Натисніть, щоб побачити програми, які його використовують.",
        memory: "Пам’ять, зайнята зараз. Натисніть, щоб побачити найвимогливіші програми.",
        compressed: "Пам’ять, яку macOS стиснула, щоб звільнити місце.",
        cached: "Недавні файли, які зберігаються в пам’яті й відкриваються швидше. macOS звільняє її за потреби.",
        swap: "Дані, перенесені з пам’яті на диск. Якщо їх багато, Mac може сповільнитися.",
        used: "Уся пам’ять, зайнята програмами й macOS.",
        apps: "Пам’ять, зайнята відкритими програмами.",
        free: "Незайнята пам’ять, зокрема кешовані файли.",
        uptime: "Час від останнього запуску Mac.",
        source: "Від чого зараз працює Mac: від зарядного пристрою чи акумулятора.",
        time: "На скільки вистачить акумулятора за поточного навантаження. Видно лише під час роботи від нього.",
        temperature: "Температура акумулятора. Від тепла він зношується швидше.",
        health: "Скільки заряду акумулятор ще тримає порівняно з новим. Нижче 80% варто подумати про заміну.",
        cycles: "Кількість повних заряджень. Кілька часткових складаються в одне.",
        adapter: "Найбільша потужність під’єднаного зарядного пристрою.",
        target: "Швидкість, якої мають досягти вентилятори. Риска означає, що вирішує macOS.",
        sensor: "Найгарячіший датчик цього чипа.",
        fan: "Поточна швидкість цього вентилятора в обертах за хвилину.",
        charge: "Залишок заряду.",
        cancellation: "Заглушує звуки навколо.",
        noiseOff: "Без шумозаглушення та прозорості. Найменше витрачає заряд.",
        transparency: "Пропускає звуки навколо."
    )
}
