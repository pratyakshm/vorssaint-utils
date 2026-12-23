// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

extension AppPermission {
    enum Access { case granted, missing, unknown }

    /// What macOS says without asking anyone. Several grants have no public
    /// check, and those stay unknown.
    var access: Access {
        let permissions = Permissions.shared
        switch self {
        case .accessibility: return permissions.accessibility ? .granted : .missing
        case .screenRecording: return permissions.screenRecording ? .granted : .missing
        case .fullDiskAccess: return permissions.fullDiskAccess ? .granted : .missing
        case .notifications:
            switch permissions.notifications {
            case .granted: return .granted
            case .denied, .undetermined: return .missing
            case .unknown: return .unknown
            }
        case .microphone:
            switch permissions.microphone {
            case .granted: return .granted
            case .denied, .undetermined: return .missing
            case .unknown: return .unknown
            }
        case .camera:
            switch permissions.camera {
            case .granted: return .granted
            case .denied, .undetermined: return .missing
            case .unknown: return .unknown
            }
        case .calendar:
            guard let access = permissions.calendarAccess else { return .unknown }
            return access == .fullAccess ? .granted : .missing
        case .audioCapture:
            // The mixer's failed tap is the one readable signal.
            return AppFeature.mixer.isAvailable && AppVolumeMixer.shared.needsPermission ? .missing : .unknown
        case .filesAndFolders:
            guard AppFeature.cleaner.isAvailable, WhatsAppDownloadSupport.isEnabled else { return .unknown }
            switch WhatsAppDownloadManager.shared.accessStatus {
            case .available: return .granted
            case .denied: return .missing
            case .unknown: return .unknown
            }
        case .automationFinder, .automationPlayback, .appManagement: return .unknown
        }
    }

    /// Asks where macOS still lets an app ask, else opens the right pane.
    func ask() {
        let permissions = Permissions.shared
        switch self {
        case .accessibility: permissions.requestAccessibility()
        case .screenRecording: permissions.requestScreenRecording()
        case .fullDiskAccess: permissions.requestFullDiskAccess()
        case .notifications where permissions.notifications == .undetermined:
            Notifier.requestPermission()
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { permissions.refresh() }
        case .calendar where permissions.calendarAccess == .notDetermined || permissions.calendarAccess == .writeOnly:
            permissions.requestCalendar()
        case .camera where permissions.camera == .undetermined: permissions.requestCamera()
        case .microphone where permissions.microphone == .undetermined: permissions.requestMicrophone()
        default: openSystemSettings()
        }
    }

    func openSystemSettings() {
        let permissions = Permissions.shared
        switch self {
        case .accessibility: permissions.openAccessibilitySettings()
        case .screenRecording: permissions.openScreenRecordingSettings()
        case .fullDiskAccess: permissions.openFullDiskAccessSettings()
        case .filesAndFolders: permissions.openFilesAndFoldersSettings()
        case .notifications: permissions.openNotificationSettings()
        case .automationFinder, .automationPlayback: permissions.openAutomationSettings()
        case .audioCapture: permissions.openAudioCaptureSettings()
        case .microphone: permissions.openMicrophoneSettings()
        case .calendar: permissions.openCalendarSettings()
        case .camera: permissions.openCameraSettings()
        case .appManagement: permissions.openAppManagementSettings()
        }
    }
}
