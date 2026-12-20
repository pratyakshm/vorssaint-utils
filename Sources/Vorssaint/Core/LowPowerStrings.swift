// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

/// Strings for the Low Power Mode control and the Power hero meta grid.
struct LowPowerStrings {
    let title: String
    let short: String
    let health: String
    let source: String
    let time: String
    let temp: String
    let ac: String
    let adminPrompt: String
    let failed: String
}

extension FeatureStrings {
    static func lowPower(_ language: AppLanguage) -> LowPowerStrings {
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

extension LowPowerStrings {
    static let enUS = LowPowerStrings(
        title: "Low Power Mode",
        short: "Low Power",
        health: "Health",
        source: "Source",
        time: "Time",
        temp: "Temp",
        ac: "AC",
        adminPrompt: "Vorssaint will create a restricted rule (pmset lowpowermode only) to toggle Low Power Mode without asking for a password. This is the only time the password is needed.",
        failed: "Not applied"
    )

    static let nl = LowPowerStrings(
        title: "Lage-energiemodus",
        short: "Lage energie",
        health: "Gezond.",
        source: "Bron",
        time: "Tijd",
        temp: "Temp.",
        ac: "Netstroom",
        adminPrompt: "Vorssaint maakt een beperkte regel (alleen pmset lowpowermode) om de lage-energiemodus te wisselen zonder wachtwoord. Dit is de enige keer dat het wachtwoord nodig is.",
        failed: "Niet toegepast"
    )

    static let ptBR = LowPowerStrings(
        title: "Modo de Pouca Energia",
        short: "Pouca energia",
        health: "Saúde",
        source: "Fonte",
        time: "Tempo",
        temp: "Temp.",
        ac: "Tomada",
        adminPrompt: "O Vorssaint vai criar uma regra restrita (somente pmset lowpowermode) para alternar o Modo de Pouca Energia sem pedir senha. Esta é a única vez que a senha será necessária.",
        failed: "Não aplicado"
    )

    static let tr = LowPowerStrings(
        title: "Düşük Güç Modu",
        short: "Düşük güç",
        health: "Sağlık",
        source: "Kaynak",
        time: "Süre",
        temp: "Sıc.",
        ac: "Şebeke",
        adminPrompt: "Vorssaint, parola sormadan Düşük Güç Modunu açıp kapatmak için kısıtlı bir kural oluşturacak (yalnızca pmset lowpowermode). Parolanın gerektiği tek zaman bu.",
        failed: "Uygulanamadı"
    )

    static let ru = LowPowerStrings(
        title: "Режим энергосбережения",
        short: "Энергосбер.",
        health: "Здоровье",
        source: "Источник",
        time: "Время",
        temp: "Темп.",
        ac: "Сеть",
        adminPrompt: "Vorssaint создаст ограниченное правило (только pmset lowpowermode), чтобы переключать режим энергосбережения без запроса пароля. Пароль понадобится только сейчас.",
        failed: "Не применено"
    )

    static let es = LowPowerStrings(
        title: "Modo de bajo consumo",
        short: "Bajo consumo",
        health: "Salud",
        source: "Fuente",
        time: "Tiempo",
        temp: "Temp.",
        ac: "Red",
        adminPrompt: "Vorssaint creará una regla restringida (solo pmset lowpowermode) para alternar el modo de bajo consumo sin pedir contraseña. Es la única vez que se necesitará la contraseña.",
        failed: "No aplicado"
    )

    static let ca = LowPowerStrings(
        title: "Mode de baix consum",
        short: "Baix consum",
        health: "Salut",
        source: "Font",
        time: "Temps",
        temp: "Temp.",
        ac: "Xarxa",
        adminPrompt: "Vorssaint crearà una regla restringida (només pmset lowpowermode) per alternar el mode de baix consum sense demanar contrasenya. Aquesta és l'única vegada que caldrà la contrasenya.",
        failed: "No aplicat"
    )

    static let sk = LowPowerStrings(
        title: "Režim nízkej spotreby",
        short: "Nízka spotr.",
        health: "Zdravie",
        source: "Zdroj",
        time: "Čas",
        temp: "Teplota",
        ac: "Sieť",
        adminPrompt: "Vorssaint vytvorí obmedzené pravidlo (iba pmset lowpowermode) na prepínanie režimu nízkej spotreby bez hesla. Heslo bude potrebné iba teraz.",
        failed: "Nepoužité"
    )

    static let cs = LowPowerStrings(
        title: "Režim nízké spotřeby",
        short: "Nízká spotř.",
        health: "Zdraví",
        source: "Zdroj",
        time: "Čas",
        temp: "Teplota",
        ac: "Síť",
        adminPrompt: "Vorssaint vytvoří omezené pravidlo (pouze pmset lowpowermode) pro přepínání režimu nízké spotřeby bez hesla. Heslo bude potřeba jen teď.",
        failed: "Nepoužito"
    )

    static let de = LowPowerStrings(
        title: "Energiesparmodus",
        short: "Sparmodus",
        health: "Zustand",
        source: "Quelle",
        time: "Zeit",
        temp: "Temp.",
        ac: "Netz",
        adminPrompt: "Vorssaint legt eine eingeschränkte Regel an (nur pmset lowpowermode), um den Energiesparmodus ohne Passwort umzuschalten. Nur dieses eine Mal wird das Passwort benötigt.",
        failed: "Nicht angewendet"
    )

    static let fr = LowPowerStrings(
        title: "Mode économie d'énergie",
        short: "Éco. énergie",
        health: "État",
        source: "Source",
        time: "Temps",
        temp: "Temp.",
        ac: "Secteur",
        adminPrompt: "Vorssaint va créer une règle restreinte (pmset lowpowermode uniquement) pour activer le mode économie d'énergie sans mot de passe. C'est la seule fois où le mot de passe est requis.",
        failed: "Non appliqué"
    )

    static let it = LowPowerStrings(
        title: "Modo risparmio energia",
        short: "Risparmio",
        health: "Salute",
        source: "Fonte",
        time: "Tempo",
        temp: "Temp.",
        ac: "Rete",
        adminPrompt: "Vorssaint creerà una regola limitata (solo pmset lowpowermode) per attivare il modo risparmio energia senza password. Questa è l'unica volta in cui serve la password.",
        failed: "Non applicato"
    )

    static let ja = LowPowerStrings(
        title: "低電力モード",
        short: "低電力",
        health: "状態",
        source: "電源",
        time: "時間",
        temp: "温度",
        ac: "AC",
        adminPrompt: "Vorssaintは、パスワードなしで低電力モードを切り替えるための制限付きルール(pmset lowpowermodeのみ)を作成します。パスワードが必要なのはこの1回だけです。",
        failed: "適用できません"
    )

    static let ko = LowPowerStrings(
        title: "저전력 모드",
        short: "저전력",
        health: "상태",
        source: "전원",
        time: "시간",
        temp: "온도",
        ac: "AC",
        adminPrompt: "Vorssaint가 암호 없이 저전력 모드를 전환할 수 있도록 제한된 규칙(pmset lowpowermode만)을 만듭니다. 암호가 필요한 것은 이번 한 번뿐입니다.",
        failed: "적용 안 됨"
    )

    static let zhHans = LowPowerStrings(
        title: "低电量模式",
        short: "低电量",
        health: "健康",
        source: "电源",
        time: "时间",
        temp: "温度",
        ac: "电源适配",
        adminPrompt: "Vorssaint 将创建一条受限规则(仅 pmset lowpowermode),以便无需密码即可切换低电量模式。仅此一次需要输入密码。",
        failed: "未应用"
    )

    static let zhTW = LowPowerStrings(
        title: "低耗電模式",
        short: "低耗電",
        health: "健康",
        source: "電源",
        time: "時間",
        temp: "溫度",
        ac: "交流電",
        adminPrompt: "Vorssaint 會建立一條受限規則(僅限 pmset lowpowermode),以便不需密碼即可切換低耗電模式。只有這一次需要輸入密碼。",
        failed: "未套用"
    )

    static let zhHK = LowPowerStrings(
        title: "低耗電模式",
        short: "低耗電",
        health: "健康",
        source: "電源",
        time: "時間",
        temp: "溫度",
        ac: "交流電",
        adminPrompt: "Vorssaint 會建立一條受限規則(僅限 pmset lowpowermode),以便不需密碼即可切換低耗電模式。只有這一次需要輸入密碼。",
        failed: "未套用"
    )

    static let uk = LowPowerStrings(
        title: "Режим енергозбереження",
        short: "Енергозбер.",
        health: "Стан",
        source: "Джерело",
        time: "Час",
        temp: "Темп.",
        ac: "Мережа",
        adminPrompt: "Vorssaint створить обмежене правило (лише pmset lowpowermode), щоб перемикати режим енергозбереження без пароля. Пароль знадобиться лише цього разу.",
        failed: "Не застосовано"
    )
}
