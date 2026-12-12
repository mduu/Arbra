/// Order keys that sort between two others (`specs/file_formats.md` §4: moving a task rewrites only its own file).
///
/// Keys are strings over a base-62 alphabet that compare like plain strings; `between(nil, nil)` is the first key.
public enum FractionalIndex {
    static let digits = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz")

    /// A key that sorts after `lower` and before `upper` (either may be nil). Requires `lower < upper` when both exist.
    public static func between(_ lower: String?, _ upper: String?) -> String {
        let low = Array(lower ?? "")
        let high = upper.map(Array.init)
        var result: [Character] = []
        var index = 0
        while true {
            let lowDigit = index < low.count ? value(low[index]) : 0
            let highDigit = high.map { index < $0.count ? value($0[index]) : digits.count } ?? digits.count
            if highDigit - lowDigit > 1 {
                result.append(digits[(lowDigit + highDigit) / 2])
                return String(result)
            }
            result.append(digits[lowDigit])
            index += 1
            if high != nil, highDigit - lowDigit == 1 {
                // The prefix now equals the lower bound's; continue below the upper bound without limit.
                return String(result) + between(String(low.dropFirst(index)), nil)
            }
        }
    }

    /// `count` keys in ascending order after `lower`.
    public static func sequence(after lower: String?, count: Int) -> [String] {
        var keys: [String] = []
        var previous = lower
        for _ in 0..<count {
            let key = between(previous, nil)
            keys.append(key)
            previous = key
        }
        return keys
    }

    private static func value(_ character: Character) -> Int {
        digits.firstIndex(of: character) ?? 0
    }
}
