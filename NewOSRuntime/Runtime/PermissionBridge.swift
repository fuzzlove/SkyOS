import AVFoundation
import Contacts
import CoreLocation
import CoreMotion
import EventKit
import Foundation
import HealthKit
import MediaPlayer
import Photos
import UIKit
import UserNotifications

@MainActor
final class PermissionBridge: NSObject, ObservableObject {
    @Published private(set) var labels: [SKYOSPermission: PermissionStatusLabel]

    private let locationDelegate = LocationPermissionDelegate()
    private let locationManager = CLLocationManager()
    private let eventStore = EKEventStore()
    private let healthStore = HKHealthStore()

    init(labels: [SKYOSPermission: PermissionStatusLabel] = [:]) {
        self.labels = labels
        super.init()
        locationManager.delegate = locationDelegate
        refreshKnownStatuses()
    }

    func refreshKnownStatuses() {
        labels[.camera] = mapAVAuthorization(AVCaptureDevice.authorizationStatus(for: .video))
        labels[.microphone] = mapAVAuthorization(AVCaptureDevice.authorizationStatus(for: .audio))
        labels[.photos] = mapPhotoAuthorization(PHPhotoLibrary.authorizationStatus(for: .readWrite))
        labels[.contacts] = mapContactAuthorization(CNContactStore.authorizationStatus(for: .contacts))
        labels[.location] = mapLocationAuthorization(locationManager.authorizationStatus)
        labels[.calendars] = mapEventAuthorization(EKEventStore.authorizationStatus(for: .event))
        labels[.reminders] = mapEventAuthorization(EKEventStore.authorizationStatus(for: .reminder))
        labels[.motionFitness] = CMMotionActivityManager.isActivityAvailable() ? labels[.motionFitness, default: .notDetermined] : .unavailable
        labels[.filesystem] = labels[.filesystem, default: .notDetermined]
        labels[.clipboard] = labels[.clipboard, default: .notDetermined]
        labels[.notifications] = labels[.notifications, default: .notDetermined]
        labels[.health] = HKHealthStore.isHealthDataAvailable() ? labels[.health, default: .notDetermined] : .unavailable
        labels[.musicMedia] = labels[.musicMedia, default: .notDetermined]
        labels[.bluetooth] = labels[.bluetooth, default: .notDetermined]
        labels[.localNetwork] = labels[.localNetwork, default: .notDetermined]
        labels[.network] = labels[.network, default: .notDetermined]
    }

    func request(_ permission: SKYOSPermission, purpose: String) async -> PermissionStatusLabel {
        let status: PermissionStatusLabel
        switch permission {
        case .camera:
            status = await requestAV(.video)
        case .microphone:
            status = await requestAV(.audio)
        case .photos:
            status = await requestPhotos()
        case .contacts:
            status = await requestContacts()
        case .calendars:
            status = await requestEvents(kind: .event)
        case .reminders:
            status = await requestEvents(kind: .reminder)
        case .location:
            status = await requestLocation()
        case .motionFitness:
            status = CMMotionActivityManager.isActivityAvailable() ? .granted : .unavailable
        case .filesystem, .clipboard, .network:
            status = .granted
        case .notifications:
            status = await requestNotifications()
        case .health:
            status = await requestHealth()
        case .musicMedia:
            status = await requestMusicMedia()
        case .bluetooth, .localNetwork:
            status = .notDetermined
        }
        labels[permission] = status
        return status
    }

    private func requestAV(_ mediaType: AVMediaType) async -> PermissionStatusLabel {
        let granted = await AVCaptureDevice.requestAccess(for: mediaType)
        return granted ? .granted : .denied
    }

    private func requestPhotos() async -> PermissionStatusLabel {
        let status = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
        return mapPhotoAuthorization(status)
    }

    private func requestContacts() async -> PermissionStatusLabel {
        do {
            let granted = try await CNContactStore().requestAccess(for: .contacts)
            return granted ? .granted : .denied
        } catch {
            return .denied
        }
    }

    private func requestEvents(kind: EKEntityType) async -> PermissionStatusLabel {
        do {
            if #available(iOS 17.0, *) {
                let granted = kind == .event
                    ? try await eventStore.requestFullAccessToEvents()
                    : try await eventStore.requestFullAccessToReminders()
                return granted ? .granted : .denied
            } else {
                let granted = try await eventStore.requestAccess(to: kind)
                return granted ? .granted : .denied
            }
        } catch {
            return .denied
        }
    }

    private func requestLocation() async -> PermissionStatusLabel {
        if locationManager.authorizationStatus == .notDetermined {
            locationManager.requestWhenInUseAuthorization()
        }
        return mapLocationAuthorization(locationManager.authorizationStatus)
    }

    private func requestNotifications() async -> PermissionStatusLabel {
        do {
            let granted = try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
            return granted ? .granted : .denied
        } catch {
            return .denied
        }
    }

    private func requestHealth() async -> PermissionStatusLabel {
        guard HKHealthStore.isHealthDataAvailable(),
              let stepType = HKObjectType.quantityType(forIdentifier: .stepCount) else {
            return .unavailable
        }
        do {
            try await healthStore.requestAuthorization(toShare: [], read: [stepType])
            return .granted
        } catch {
            return .denied
        }
    }

    private func requestMusicMedia() async -> PermissionStatusLabel {
        await withCheckedContinuation { continuation in
            MPMediaLibrary.requestAuthorization { status in
                switch status {
                case .authorized:
                    continuation.resume(returning: .granted)
                case .denied:
                    continuation.resume(returning: .denied)
                case .restricted:
                    continuation.resume(returning: .restricted)
                case .notDetermined:
                    continuation.resume(returning: .notDetermined)
                @unknown default:
                    continuation.resume(returning: .unavailable)
                }
            }
        }
    }

    private func mapAVAuthorization(_ status: AVAuthorizationStatus) -> PermissionStatusLabel {
        switch status {
        case .authorized: .granted
        case .denied: .denied
        case .restricted: .restricted
        case .notDetermined: .notDetermined
        @unknown default: .unavailable
        }
    }

    private func mapPhotoAuthorization(_ status: PHAuthorizationStatus) -> PermissionStatusLabel {
        switch status {
        case .authorized: .granted
        case .limited: .limited
        case .denied: .denied
        case .restricted: .restricted
        case .notDetermined: .notDetermined
        @unknown default: .unavailable
        }
    }

    private func mapContactAuthorization(_ status: CNAuthorizationStatus) -> PermissionStatusLabel {
        switch status {
        case .authorized: .granted
        case .denied: .denied
        case .restricted: .restricted
        case .notDetermined: .notDetermined
        case .limited: .limited
        @unknown default: .unavailable
        }
    }

    private func mapEventAuthorization(_ status: EKAuthorizationStatus) -> PermissionStatusLabel {
        switch status {
        case .authorized, .fullAccess, .writeOnly: .granted
        case .denied: .denied
        case .restricted: .restricted
        case .notDetermined: .notDetermined
        @unknown default: .unavailable
        }
    }

    private func mapLocationAuthorization(_ status: CLAuthorizationStatus) -> PermissionStatusLabel {
        switch status {
        case .authorizedAlways, .authorizedWhenInUse: .granted
        case .denied: .denied
        case .restricted: .restricted
        case .notDetermined: .notDetermined
        @unknown default: .unavailable
        }
    }
}

final class LocationPermissionDelegate: NSObject, CLLocationManagerDelegate {
    private var continuation: CheckedContinuation<Void, Never>?

    func requestWhenInUse(using manager: CLLocationManager) async {
        guard manager.authorizationStatus == .notDetermined else { return }
        await withCheckedContinuation { continuation in
            self.continuation = continuation
            manager.requestWhenInUseAuthorization()
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        continuation?.resume()
        continuation = nil
    }
}
