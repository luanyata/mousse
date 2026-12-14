//
//  PCMPlaybackRingBuffer.swift
//  mousse Watch App
//
//  Created by Luan Lima on 14/12/26.
//

import Foundation
import os

/// Lock-protected 24 kHz mono Float32 ring buffer fed by WebSocket PCM16LE chunks
/// and drained from the CoreAudio render callback.
nonisolated final class PCMPlaybackRingBuffer: @unchecked Sendable {
    private struct Storage {
        var samples: [Float]
        var readIndex = 0
        var writeIndex = 0
        var count = 0
        var hasUnreportedDrain = false
    }

    private let capacity: Int
    private let state: OSAllocatedUnfairLock<Storage>

    init(capacity: Int = 24_000 * 25) {
        self.capacity = capacity
        self.state = OSAllocatedUnfairLock(initialState: Storage(samples: [Float](repeating: 0, count: capacity)))
    }

    var isEmpty: Bool {
        state.withLock { $0.count == 0 }
    }

    func append(pcm16LEData: Data) {
        let incomingCount = pcm16LEData.count / MemoryLayout<Int16>.size
        guard incomingCount > 0 else { return }

        pcm16LEData.withUnsafeBytes { rawBuffer in
            let src = rawBuffer.bindMemory(to: Int16.self)
            let scale: Float = 1.0 / 32768.0
            state.withLockUnchecked { storage in
                let writable = min(incomingCount, capacity - storage.count)
                for index in 0..<writable {
                    storage.samples[storage.writeIndex] = Float(Int16(littleEndian: src[index])) * scale
                    storage.writeIndex = (storage.writeIndex + 1) % capacity
                }
                storage.count += writable
                if writable > 0 {
                    storage.hasUnreportedDrain = true
                }
            }
        }
    }

    func clear() {
        state.withLock { storage in
            storage.readIndex = 0
            storage.writeIndex = 0
            storage.count = 0
            storage.hasUnreportedDrain = false
        }
    }

    /// Fills `dst` with buffered voice samples or silence. Returns `true` when buffered voice just drained.
    func render(into dst: UnsafeMutablePointer<Float>, frameCount: Int) -> Bool {
        state.withLockUnchecked { storage in
            let available = min(storage.count, frameCount)
            for index in 0..<available {
                dst[index] = storage.samples[storage.readIndex]
                storage.readIndex = (storage.readIndex + 1) % capacity
            }
            if available < frameCount {
                dst.advanced(by: available).initialize(repeating: 0, count: frameCount - available)
            }
            storage.count -= available

            if storage.count == 0 && storage.hasUnreportedDrain {
                storage.hasUnreportedDrain = false
                return true
            }
            return false
        }
    }
}
