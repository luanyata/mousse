//
//  MotionTiltObserver.swift
//  mousse Watch App
//
//  Created by Luan Lima on 11/12/26.
//

import CoreMotion
import Observation
import SwiftUI

/// Reads Apple Watch motion sensors to tilt the Mousse gently inside its glass
/// and detect playful shakes.
@Observable
final class MotionTiltObserver {
    private(set) var tilt: CGSize = .zero
    private(set) var shakeToken: Int = 0

    private let motionManager = CMMotionManager()
    private var lastShakeDate: Date = .distantPast
    private var isRunning = false

    func start() {
        guard !isRunning else { return }

        if motionManager.isDeviceMotionAvailable {
            isRunning = true
            motionManager.deviceMotionUpdateInterval = 1.0 / 30.0
            motionManager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
                guard let self, let motion else { return }
                self.process(
                    gravityX: motion.gravity.x,
                    gravityY: motion.gravity.y,
                    userAccelX: motion.userAcceleration.x,
                    userAccelY: motion.userAcceleration.y,
                    userAccelZ: motion.userAcceleration.z
                )
            }
        } else if motionManager.isAccelerometerAvailable {
            isRunning = true
            motionManager.accelerometerUpdateInterval = 1.0 / 30.0
            motionManager.startAccelerometerUpdates(to: .main) { [weak self] data, _ in
                guard let self, let data else { return }
                let accel = data.acceleration
                // Without separate userAcceleration, subtract approximate 1G baseline
                let totalMag = sqrt(accel.x * accel.x + accel.y * accel.y + accel.z * accel.z)
                let deltaFromGravity = max(0, totalMag - 1.0)
                self.process(
                    gravityX: accel.x,
                    gravityY: accel.y,
                    userAccelX: deltaFromGravity,
                    userAccelY: 0,
                    userAccelZ: 0
                )
            }
        }
    }

    func stop() {
        guard isRunning else { return }
        isRunning = false
        motionManager.stopDeviceMotionUpdates()
        motionManager.stopAccelerometerUpdates()
        tilt = .zero
    }

    private func process(
        gravityX: Double,
        gravityY: Double,
        userAccelX: Double,
        userAccelY: Double,
        userAccelZ: Double
    ) {
        // Clamp normalized tilt to [-1, 1] with gentle low-pass smoothing
        let targetX = max(-1.0, min(1.0, gravityX * 1.45))
        let targetY = max(-1.0, min(1.0, (gravityY + 0.55) * 1.25))
        let smoothing = 0.22

        tilt = CGSize(
            width: tilt.width + (targetX - tilt.width) * smoothing,
            height: tilt.height + (targetY - tilt.height) * smoothing
        )

        let shakeMagnitude = sqrt(
            userAccelX * userAccelX +
            userAccelY * userAccelY +
            userAccelZ * userAccelZ
        )

        let now = Date()
        if shakeMagnitude > 1.35 && now.timeIntervalSince(lastShakeDate) > 1.1 {
            lastShakeDate = now
            shakeToken += 1
        }
    }
}
