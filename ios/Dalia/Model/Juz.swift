import Foundation

/// 30 джузов (частей) Корана. Границы — стандартная разметка Tanzil (как в мусхафе Медины).
struct Juz: Identifiable, Hashable {
    let n: Int
    let start: (s: Int, a: Int)
    let end: (s: Int, a: Int)
    var id: Int { n }
    static func == (l: Juz, r: Juz) -> Bool { l.n == r.n }
    func hash(into h: inout Hasher) { h.combine(n) }

    /// Части сур внутри джуза: сура, с какого аята, по какой.
    var segments: [(s: Int, from: Int, to: Int)] {
        (start.s...end.s).map { s in
            (s, s == start.s ? start.a : 1, s == end.s ? end.a : Catalog.shared.ayahCount(s))
        }
    }
    var ayahCount: Int { segments.reduce(0) { $0 + $1.to - $1.from + 1 } }

    static let starts: [(Int, Int)] = [
        (1, 1), (2, 142), (2, 253), (3, 93), (4, 24), (4, 148), (5, 82), (6, 111), (7, 88), (8, 41),
        (9, 93), (11, 6), (12, 53), (15, 1), (17, 1), (18, 75), (21, 1), (23, 1), (25, 21), (27, 56),
        (29, 46), (33, 31), (36, 28), (39, 32), (41, 47), (46, 1), (51, 31), (58, 1), (67, 1), (78, 1),
    ]
    static let all: [Juz] = (0..<30).map { i in
        let st = starts[i]
        let en: (Int, Int)
        if i == 29 { en = (114, Catalog.shared.ayahCount(114)) }
        else {
            let nx = starts[i + 1]
            en = nx.1 > 1 ? (nx.0, nx.1 - 1) : (nx.0 - 1, Catalog.shared.ayahCount(nx.0 - 1))
        }
        return Juz(n: i + 1, start: (st.0, st.1), end: (en.0, en.1))
    }

    /// Номер джуза для аята.
    static func of(_ s: Int, _ a: Int) -> Int {
        var r = 1
        for (i, st) in starts.enumerated() where (s, a) >= (st.0, st.1) { r = i + 1 }
        return r
    }
    /// Если в этом аяте начинается джуз — его номер.
    static func startsAt(_ s: Int, _ a: Int) -> Int? {
        starts.firstIndex { $0.0 == s && $0.1 == a }.map { $0 + 1 }
    }
}
