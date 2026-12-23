// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

struct IslandStrings {
    let tuning: String
    let changes: String
    let black: String

    init(_ language: AppLanguage) {
        switch language {
        case .enUS: (tuning, changes, black) = ("Fine tuning", "Show system changes", "Black")
        case .nl: (tuning, changes, black) = ("Fijnafstelling", "Systeemwijzigingen tonen", "Zwart")
        case .ptBR: (tuning, changes, black) = ("Ajustes finos", "Mostrar mudanças do sistema", "Preto")
        case .tr: (tuning, changes, black) = ("İnce ayar", "Sistem değişikliklerini göster", "Siyah")
        case .ru: (tuning, changes, black) = ("Точная настройка", "Показывать изменения системы", "Чёрный")
        case .es: (tuning, changes, black) = ("Ajustes precisos", "Mostrar cambios del sistema", "Negro")
        case .ca: (tuning, changes, black) = ("Ajustos precisos", "Mostra els canvis del sistema", "Negre")
        case .sk: (tuning, changes, black) = ("Jemné ladenie", "Zobraziť zmeny systému", "Čierna")
        case .cs: (tuning, changes, black) = ("Doladění", "Zobrazit změny systému", "Černá")
        case .de: (tuning, changes, black) = ("Feinabstimmung", "Systemänderungen anzeigen", "Schwarz")
        case .fr: (tuning, changes, black) = ("Réglages fins", "Afficher les changements du système", "Noir")
        case .it: (tuning, changes, black) = ("Regolazioni fini", "Mostra modifiche di sistema", "Nero")
        case .ja: (tuning, changes, black) = ("微調整", "システムの変更を表示", "黒")
        case .ko: (tuning, changes, black) = ("미세 조정", "시스템 변경 사항 표시", "검은색")
        case .zhHans: (tuning, changes, black) = ("微调", "显示系统变化", "黑色")
        case .zhTW: (tuning, changes, black) = ("微調", "顯示系統變更", "黑色")
        case .zhHK: (tuning, changes, black) = ("微調", "顯示系統變動", "黑色")
        case .uk: (tuning, changes, black) = ("Точне налаштування", "Показувати зміни системи", "Чорний")
        }
    }
}
