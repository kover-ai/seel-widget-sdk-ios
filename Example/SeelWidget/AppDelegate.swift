//
//  AppDelegate.swift
//  SeelWidget_Example
//
//  Created by Developer on 10/11/2025.
//  Copyright (c) 2025 Developer. All rights reserved.
//

import UIKit
import SeelWidget

// Set to false to use the key configure below and in ViewController. The last configure wins, so both must be skipped to keep the fake.
let useFakeProvider = true

// Lives in this file because a new file would need an Example target edit in project.pbxproj.
@MainActor
final class FakeHostProvider: SeelHostProvider {
    func send(_ request: SeelHostRequest, completion: @escaping @Sendable (Result<SeelHostResponse, Error>) -> Void) {
        switch request.operation {
        case .quote:
            let sent = (try? JSONSerialization.jsonObject(with: request.body)) as? [String: Any]
            let quote: [String: Any] = [
                "quote_id": "fake-quote-1",
                "session_id": sent?["session_id"] as? String ?? "fake-session",
                "status": "accepted",
                "type": sent?["type"] as? String ?? "checkout",
                "is_default_on": false,
                "currency": "USD",
                "price": 4.99,
                "extra_info": [
                    "widget_title": "Worry-Free Purchase",
                    "display_widget_text": ["Covers lost, damaged or stolen packages."],
                    "coverage_details_text": ["Free returns", "Fast refunds"],
                    "terms_url": "https://example.com/terms",
                    "privacy_policy_url": "https://example.com/privacy"
                ]
            ]
            let body = (try? JSONSerialization.data(withJSONObject: quote)) ?? Data("{}".utf8)
            completion(.success(SeelHostResponse(statusCode: 200, body: body)))
        case .event:
            // EventsResponse needs the session, customer and event fields, which the request body already carries.
            completion(.success(SeelHostResponse(statusCode: 200, body: request.body)))
        default:
            completion(.success(SeelHostResponse(statusCode: 200, body: Data("{}".utf8))))
        }
    }
}

@UIApplicationMain
class AppDelegate: UIResponder, UIApplicationDelegate {

    var window: UIWindow?


    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        // Override point for customization after application launch.
        if useFakeProvider {
            SeelWidgetSDK.shared.configure(provider: FakeHostProvider(), environment: .development)
            return true
        }
#if DEBUG
        SeelWidgetSDK.shared.configure(apiKey: "_your_test_api_key_", environment: .development)
#else
        SeelWidgetSDK.shared.configure(apiKey: "_your_api_key_", environment: .production)
#endif
        
        return true
    }

    func applicationWillResignActive(_ application: UIApplication) {
        // Sent when the application is about to move from active to inactive state. This can occur for certain types of temporary interruptions (such as an incoming phone call or SMS message) or when the user quits the application and it begins the transition to the background state.
        // Use this method to pause ongoing tasks, disable timers, and throttle down OpenGL ES frame rates. Games should use this method to pause the game.
    }

    func applicationDidEnterBackground(_ application: UIApplication) {
        // Use this method to release shared resources, save user data, invalidate timers, and store enough application state information to restore your application to its current state in case it is terminated later.
        // If your application supports background execution, this method is called instead of applicationWillTerminate: when the user quits.
    }

    func applicationWillEnterForeground(_ application: UIApplication) {
        // Called as part of the transition from the background to the inactive state; here you can undo many of the changes made on entering the background.
    }

    func applicationDidBecomeActive(_ application: UIApplication) {
        // Restart any tasks that were paused (or not yet started) while the application was inactive. If the application was previously in the background, optionally refresh the user interface.
    }

    func applicationWillTerminate(_ application: UIApplication) {
        // Called when the application is about to terminate. Save data if appropriate. See also applicationDidEnterBackground:.
    }


}

