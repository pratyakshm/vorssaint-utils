// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

struct CatalogAppStrings {
    let popover: String
    let forget: String
    let readings: String

    static func localized(_ language: AppLanguage) -> Self {
        switch language {
        case .enUS: return Self(popover: "Popover", forget: "Forget what I use most", readings: "Menu bar readings")
        case .nl: return Self(popover: "Uitklapvenster", forget: "Vergeet wat ik het meest gebruik", readings: "Metingen in de menubalk")
        case .ptBR: return Self(popover: "Painel", forget: "Esquecer o que mais uso", readings: "Medições na barra de menus")
        case .tr: return Self(popover: "Açılır panel", forget: "En çok kullandıklarımı unut", readings: "Menü çubuğu ölçümleri")
        case .ru: return Self(popover: "Всплывающая панель", forget: "Забыть, чем я пользуюсь чаще всего", readings: "Показатели в строке меню")
        case .es: return Self(popover: "Panel emergente", forget: "Olvidar lo que más uso", readings: "Indicadores de la barra de menús")
        case .ca: return Self(popover: "Tauler emergent", forget: "Oblida el que faig servir més", readings: "Indicadors de la barra de menús")
        case .sk: return Self(popover: "Vyskakovací panel", forget: "Zabudnúť, čo používam najčastejšie", readings: "Údaje v lište")
        case .cs: return Self(popover: "Vyskakovací panel", forget: "Zapomenout, co používám nejčastěji", readings: "Údaje v řádku nabídek")
        case .de: return Self(popover: "Einblendfenster", forget: "Vergessen, was ich am häufigsten nutze", readings: "Messwerte in der Menüleiste")
        case .fr: return Self(popover: "Panneau contextuel", forget: "Oublier ce que j’utilise le plus", readings: "Mesures dans la barre des menus")
        case .it: return Self(popover: "Pannello a comparsa", forget: "Dimentica ciò che uso di più", readings: "Valori nella barra dei menu")
        case .ja: return Self(popover: "ポップオーバー", forget: "よく使うツールの履歴を消去", readings: "メニューバーの測定値")
        case .ko: return Self(popover: "팝오버", forget: "자주 쓰는 도구 기록 지우기", readings: "메뉴 막대 측정값")
        case .zhHans: return Self(popover: "弹出面板", forget: "清除常用工具记录", readings: "菜单栏读数")
        case .zhTW: return Self(popover: "彈出式面板", forget: "清除常用工具記錄", readings: "選單列讀數")
        case .zhHK: return Self(popover: "彈出式面板", forget: "清除常用工具記錄", readings: "選單列讀數")
        case .uk: return Self(popover: "Спливна панель", forget: "Забути, чим я користуюся найчастіше", readings: "Показники в смузі меню")
        }
    }
}
