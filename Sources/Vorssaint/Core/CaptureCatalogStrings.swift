// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

/// Short headings and merged choice labels for capture, sound and display settings.
struct CaptureCatalogStrings {
    let afterCapture: String
    let magnifier: String
    let files: String
    let videoAndGIF: String
    let lidClosed: String
    let lidSleep: String
    let lidKeepRunning: String
    let lidDimDisplay: String
    let lidSleepDisplays: String
}

extension FeatureStrings {
    static func captureCatalog(_ language: AppLanguage) -> CaptureCatalogStrings {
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

extension CaptureCatalogStrings {
    static let enUS = CaptureCatalogStrings(
        afterCapture: "After a capture",
        magnifier: "Magnifier",
        files: "Files",
        videoAndGIF: "Video and GIF",
        lidClosed: "When the lid closes",
        lidSleep: "Sleep normally",
        lidKeepRunning: "Keep running",
        lidDimDisplay: "Dim display",
        lidSleepDisplays: "Sleep displays"
    )

    static let nl = CaptureCatalogStrings(
        afterCapture: "Na een opname",
        magnifier: "Vergrootglas",
        files: "Bestanden",
        videoAndGIF: "Video en GIF",
        lidClosed: "Als het scherm dichtgaat",
        lidSleep: "Gewoon sluimeren",
        lidKeepRunning: "Blijf actief",
        lidDimDisplay: "Scherm dimmen",
        lidSleepDisplays: "Schermen laten sluimeren"
    )

    static let ptBR = CaptureCatalogStrings(
        afterCapture: "Após uma captura",
        magnifier: "Lupa",
        files: "Arquivos",
        videoAndGIF: "Vídeo e GIF",
        lidClosed: "Ao fechar a tampa",
        lidSleep: "Repousar normalmente",
        lidKeepRunning: "Continuar ativo",
        lidDimDisplay: "Escurecer a tela",
        lidSleepDisplays: "Repousar telas"
    )

    static let tr = CaptureCatalogStrings(
        afterCapture: "Yakalama sonrası",
        magnifier: "Büyüteç",
        files: "Dosyalar",
        videoAndGIF: "Video ve GIF",
        lidClosed: "Kapak kapandığında",
        lidSleep: "Normal uyku",
        lidKeepRunning: "Çalışmayı sürdür",
        lidDimDisplay: "Ekranı karart",
        lidSleepDisplays: "Ekranları uyut"
    )

    static let ru = CaptureCatalogStrings(
        afterCapture: "После снимка",
        magnifier: "Лупа",
        files: "Файлы",
        videoAndGIF: "Видео и GIF",
        lidClosed: "При закрытии крышки",
        lidSleep: "Обычный сон",
        lidKeepRunning: "Продолжать работу",
        lidDimDisplay: "Затемнить экран",
        lidSleepDisplays: "Выключить экраны"
    )

    static let es = CaptureCatalogStrings(
        afterCapture: "Tras una captura",
        magnifier: "Lupa",
        files: "Archivos",
        videoAndGIF: "Vídeo y GIF",
        lidClosed: "Al cerrar la tapa",
        lidSleep: "Reposo normal",
        lidKeepRunning: "Seguir activo",
        lidDimDisplay: "Atenuar pantalla",
        lidSleepDisplays: "Apagar pantallas"
    )

    static let ca = CaptureCatalogStrings(
        afterCapture: "Després d’una captura",
        magnifier: "Lupa",
        files: "Fitxers",
        videoAndGIF: "Vídeo i GIF",
        lidClosed: "En tancar la tapa",
        lidSleep: "Repòs normal",
        lidKeepRunning: "Continua actiu",
        lidDimDisplay: "Atenua la pantalla",
        lidSleepDisplays: "Posa les pantalles en repòs"
    )

    static let sk = CaptureCatalogStrings(
        afterCapture: "Po zachytení",
        magnifier: "Lupa",
        files: "Súbory",
        videoAndGIF: "Video a GIF",
        lidClosed: "Po zatvorení veka",
        lidSleep: "Bežný spánok",
        lidKeepRunning: "Nechať spustené",
        lidDimDisplay: "Stmaviť displej",
        lidSleepDisplays: "Uspať displeje"
    )

    static let cs = CaptureCatalogStrings(
        afterCapture: "Po zachycení",
        magnifier: "Lupa",
        files: "Soubory",
        videoAndGIF: "Video a GIF",
        lidClosed: "Po zavření víka",
        lidSleep: "Běžný spánek",
        lidKeepRunning: "Nechat běžet",
        lidDimDisplay: "Ztmavit displej",
        lidSleepDisplays: "Uspat displeje"
    )

    static let de = CaptureCatalogStrings(
        afterCapture: "Nach einer Aufnahme",
        magnifier: "Lupe",
        files: "Dateien",
        videoAndGIF: "Video und GIF",
        lidClosed: "Beim Schließen des Deckels",
        lidSleep: "Normaler Ruhezustand",
        lidKeepRunning: "Weiterlaufen",
        lidDimDisplay: "Display abdunkeln",
        lidSleepDisplays: "Displays ausschalten"
    )

    static let fr = CaptureCatalogStrings(
        afterCapture: "Après une capture",
        magnifier: "Loupe",
        files: "Fichiers",
        videoAndGIF: "Vidéo et GIF",
        lidClosed: "À la fermeture de l’écran",
        lidSleep: "Veille normale",
        lidKeepRunning: "Rester actif",
        lidDimDisplay: "Assombrir l’écran",
        lidSleepDisplays: "Mettre les écrans en veille"
    )

    static let it = CaptureCatalogStrings(
        afterCapture: "Dopo uno scatto",
        magnifier: "Lente",
        files: "File",
        videoAndGIF: "Video e GIF",
        lidClosed: "Alla chiusura del coperchio",
        lidSleep: "Stop normale",
        lidKeepRunning: "Resta attivo",
        lidDimDisplay: "Abbassa lo schermo",
        lidSleepDisplays: "Metti gli schermi in stop"
    )

    static let ja = CaptureCatalogStrings(
        afterCapture: "キャプチャ後",
        magnifier: "拡大鏡",
        files: "ファイル",
        videoAndGIF: "ビデオとGIF",
        lidClosed: "ふたを閉じたとき",
        lidSleep: "通常どおりスリープ",
        lidKeepRunning: "動作を続ける",
        lidDimDisplay: "画面を暗くする",
        lidSleepDisplays: "ディスプレイをスリープ"
    )

    static let ko = CaptureCatalogStrings(
        afterCapture: "캡처 후",
        magnifier: "돋보기",
        files: "파일",
        videoAndGIF: "동영상 및 GIF",
        lidClosed: "덮개를 닫았을 때",
        lidSleep: "일반 잠자기",
        lidKeepRunning: "계속 실행",
        lidDimDisplay: "화면 어둡게",
        lidSleepDisplays: "디스플레이 잠자기"
    )

    static let zhHans = CaptureCatalogStrings(
        afterCapture: "截屏后",
        magnifier: "放大镜",
        files: "文件",
        videoAndGIF: "视频和 GIF",
        lidClosed: "合上屏幕时",
        lidSleep: "正常睡眠",
        lidKeepRunning: "保持运行",
        lidDimDisplay: "调暗屏幕",
        lidSleepDisplays: "使显示器睡眠"
    )

    static let zhTW = CaptureCatalogStrings(
        afterCapture: "截圖後",
        magnifier: "放大鏡",
        files: "檔案",
        videoAndGIF: "影片與 GIF",
        lidClosed: "闔上螢幕時",
        lidSleep: "正常睡眠",
        lidKeepRunning: "保持運作",
        lidDimDisplay: "調暗螢幕",
        lidSleepDisplays: "讓顯示器睡眠"
    )

    static let zhHK = CaptureCatalogStrings(
        afterCapture: "截圖後",
        magnifier: "放大鏡",
        files: "檔案",
        videoAndGIF: "影片與 GIF",
        lidClosed: "闔上螢幕時",
        lidSleep: "正常睡眠",
        lidKeepRunning: "保持運作",
        lidDimDisplay: "調暗螢幕",
        lidSleepDisplays: "讓顯示器睡眠"
    )

    static let uk = CaptureCatalogStrings(
        afterCapture: "Після знімка",
        magnifier: "Лупа",
        files: "Файли",
        videoAndGIF: "Відео та GIF",
        lidClosed: "Коли кришка закрита",
        lidSleep: "Звичайний сон",
        lidKeepRunning: "Продовжувати роботу",
        lidDimDisplay: "Затемнити екран",
        lidSleepDisplays: "Вимкнути екрани"
    )
}
