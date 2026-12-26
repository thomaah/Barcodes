// Created by thomaah under the Apache License, Version 2.0.

import Foundation

/// Runs `body` while holding an exclusive lock on a file, across processes and threads.
/// The system releases the lock if the process dies, so a crash can't leave it stuck.
func withExclusiveLock<Result>(at url: URL, _ body: () throws -> Result) throws -> Result {
    let descriptor = open(url.path(percentEncoded: false), O_CREAT | O_RDWR | O_CLOEXEC, 0o600)
    guard descriptor >= 0 else { throw currentPOSIXError() }
    defer { close(descriptor) }

    while flock(descriptor, LOCK_EX) != 0 {
        guard errno == EINTR else { throw currentPOSIXError() }
    }
    defer { flock(descriptor, LOCK_UN) }
    return try body()
}

private func currentPOSIXError() -> POSIXError {
    POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
}
