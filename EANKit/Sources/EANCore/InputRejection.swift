// Created by thomaah under the Apache License, Version 2.0.

/// Why a number was refused. Each case is something the screen can explain.
public enum InputRejection: Error, Hashable, Sendable {
    case empty
    case containsNonDigit(Character)
    case wrongLength(Int)
    case wrongCheckDigit(expected: Int, found: Int)
}
