import Flutter
import UIKit
import AVFoundation
import UserNotifications
import GoogleMaps
import Security
import DeviceCheck
import FirebaseMessaging
import flutter_local_notifications

@main
@objc class AppDelegate: FlutterAppDelegate {
  private let channelName = "com.o2clinic.platform/device_identity"
  private let keychainService = "com.o2clinic.platform.welcome"
  private let keychainAccount = "persistent_device_id"

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // 1. Google Maps SDK initialization
    GMSServices.provideAPIKey("AIzaSyBNKXPbgmEG6gxOrdVHkqDo1pWQXsRH0Sc")

    // 2. Background local notification action registrant
    FlutterLocalNotificationsPlugin.setPluginRegistrantCallback { registry in
      GeneratedPluginRegistrant.register(with: registry)
    }

    // 3. Foreground notification presentation delegate
    if #available(iOS 10.0, *) {
      UNUserNotificationCenter.current().delegate = self
    }

    GeneratedPluginRegistrant.register(with: self)

    // 4. Register for APNs remote notifications (bridges APNs token to FCM)
    application.registerForRemoteNotifications()

    // 5. Device identity MethodChannel (Keychain persistent ID + Apple DeviceCheck)
    if let controller = window?.rootViewController as? FlutterViewController {
      let channel = FlutterMethodChannel(
        name: channelName,
        binaryMessenger: controller.binaryMessenger
      )
      channel.setMethodCallHandler { [weak self] call, result in
        guard let self = self else {
          result(nil)
          return
        }
        switch call.method {
        case "getPersistentDeviceId":
          result(self.getOrCreateKeychainDeviceId())
        case "getDeviceCheckToken":
          if #available(iOS 11.0, *), DCDevice.current.isSupported {
            DCDevice.current.generateToken { data, _ in
              DispatchQueue.main.async {
                if let data = data {
                  result(data.base64EncodedString())
                } else {
                  result(nil)
                }
              }
            }
          } else {
            result(nil)
          }
        case "restorePlaybackAudioSession":
          do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [.allowBluetoothA2DP])
            try session.setActive(true)
            result(true)
          } catch {
            result(false)
          }
        default:
          result(FlutterMethodNotImplemented)
        }
      }
    }

    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  override func application(
    _ application: UIApplication,
    didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
  ) {
    Messaging.messaging().apnsToken = deviceToken
    super.application(application, didRegisterForRemoteNotificationsWithDeviceToken: deviceToken)
  }

  private func getOrCreateKeychainDeviceId() -> String {
    let query: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: keychainService,
      kSecAttrAccount as String: keychainAccount,
      kSecReturnData as String: true,
      kSecMatchLimit as String: kSecMatchLimitOne
    ]

    var item: CFTypeRef?
    let status = SecItemCopyMatching(query as CFDictionary, &item)
    if status == errSecSuccess,
       let data = item as? Data,
       let existing = String(data: data, encoding: .utf8),
       !existing.isEmpty {
      return existing
    }

    let newId = UUID().uuidString
    if let data = newId.data(using: .utf8) {
      let addQuery: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: keychainService,
        kSecAttrAccount as String: keychainAccount,
        kSecValueData as String: data,
        kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
      ]
      SecItemDelete(addQuery as CFDictionary)
      SecItemAdd(addQuery as CFDictionary, nil)
    }
    return newId
  }
}
