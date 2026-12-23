// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

/// Names of the places on Settings' Home, in plain words. Dynamic Island,
/// Sound and Capture already have theirs elsewhere.
struct SettingsPlaceStrings {
    let mac: String
    let write: String
    let launch: String
    let sleep: String
    let windows: String
    let input: String
    let apps: String
    /// Under a place's tools: shows the ones that are off.
    let add: String

    static func localized(_ language: AppLanguage) -> Self {
        func words(_ mac: String, _ write: String, _ launch: String, _ sleep: String,
                   _ windows: String, _ input: String, _ apps: String, _ add: String) -> Self {
            Self(mac: mac, write: write, launch: launch, sleep: sleep,
                 windows: windows, input: input, apps: apps, add: add)
        }
        switch language {
        case .enUS: return words("My Mac", "Copy & write", "Launcher", "Sleep & screen",
                                 "Windows", "Mouse & keys", "Apps & files", "Add")
        case .nl: return words("Mijn Mac", "Kopiëren en schrijven", "Starter", "Sluimer en scherm",
                               "Vensters", "Muis en toetsen", "Apps en bestanden", "Voeg toe")
        case .ptBR: return words("Meu Mac", "Copiar e escrever", "Lançador", "Repouso e tela",
                                 "Janelas", "Mouse e teclas", "Apps e arquivos", "Adicionar")
        case .tr: return words("Mac’im", "Kopyala ve yaz", "Başlatıcı", "Uyku ve ekran",
                               "Pencereler", "Fare ve tuşlar", "Uygulamalar ve dosyalar", "Ekle")
        case .ru: return words("Мой Mac", "Копии и текст", "Запуск", "Сон и экран",
                               "Окна", "Мышь и клавиши", "Программы и файлы", "Добавить")
        case .es: return words("Mi Mac", "Copiar y escribir", "Lanzador", "Reposo y pantalla",
                               "Ventanas", "Ratón y teclas", "Apps y archivos", "Añadir")
        case .ca: return words("El meu Mac", "Copiar i escriure", "Llançador", "Repòs i pantalla",
                               "Finestres", "Ratolí i tecles", "Apps i arxius", "Afegeix")
        case .sk: return words("Môj Mac", "Kopírovanie a písanie", "Spúšťač", "Spánok a obrazovka",
                               "Okná", "Myš a klávesy", "Aplikácie a súbory", "Pridať")
        case .cs: return words("Můj Mac", "Kopírování a psaní", "Spouštěč", "Spánek a obrazovka",
                               "Okna", "Myš a klávesy", "Aplikace a soubory", "Přidat")
        case .de: return words("Mein Mac", "Kopieren und Schreiben", "Starter", "Ruhezustand und Bildschirm",
                               "Fenster", "Maus und Tasten", "Apps und Dateien", "Hinzufügen")
        case .fr: return words("Mon Mac", "Copier et écrire", "Lanceur", "Veille et écran",
                               "Fenêtres", "Souris et touches", "Apps et fichiers", "Ajouter")
        case .it: return words("Il mio Mac", "Copia e scrivi", "Avvio rapido", "Stop e schermo",
                               "Finestre", "Mouse e tasti", "App e file", "Aggiungi")
        case .ja: return words("このMac", "コピーと入力", "ランチャー", "スリープと画面",
                               "ウインドウ", "マウスとキー", "アプリとファイル", "追加")
        case .ko: return words("내 Mac", "복사 및 입력", "런처", "잠자기 및 화면",
                               "윈도우", "마우스 및 키", "앱 및 파일", "추가")
        case .zhHans: return words("我的 Mac", "复制与输入", "启动器", "睡眠与屏幕",
                                   "窗口", "鼠标与按键", "应用与文件", "添加")
        case .zhTW: return words("我的 Mac", "複製與輸入", "啟動器", "睡眠與螢幕",
                                 "視窗", "滑鼠與按鍵", "應用程式與檔案", "加入")
        case .zhHK: return words("我的 Mac", "複製與輸入", "啟動器", "睡眠與螢幕",
                                 "視窗", "滑鼠與按鍵", "應用程式與檔案", "加入")
        case .uk: return words("Мій Mac", "Копії та текст", "Запуск", "Сон і екран",
                               "Вікна", "Миша та клавіші", "Програми та файли", "Додати")
        }
    }
}
