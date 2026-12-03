import AVFoundation
import MediaPlayer
import Observation
import ActivityKit

/// Плеер чтецов Корана (по мотивам Tarteel).
/// • Только настоящие записи чтецов (cdn.islamic.network), синтез для аятов не используется.
/// • По аятам: подсветка, повтор аята N раз, повтор диапазона, скорость, автопереход к следующей суре,
///   следующий аят загружается заранее — паузы почти нет.
/// • По сурам: один файл на суру.
/// • Перед аятом 1 (кроме сур 1 и 9) звучит басмала — аят 1:1 того же чтеца.
/// • Экран блокировки, наушники, Dynamic Island.
@Observable
final class Recitation: NSObject {
    static let shared = Recitation()

    enum Status: Equatable { case idle, loading, playing, paused, error }

    private(set) var status: Status = .idle
    private(set) var reciterId: String?
    private(set) var sura: Int?
    /// Текущий аят; 0 — басмала; nil — запись целой суры.
    private(set) var ayah: Int?
    private(set) var from = 1
    private(set) var to = 1
    private(set) var rep = 0
    private(set) var lap = 0
    private(set) var error: String?
    private(set) var rate: Double = 1

    struct Options { var from = 1; var to: Int? = nil; var single = false; var repeatAyah = 1; var rangeRepeat = 1; var rate = 1.0; var autoNext = false
        /// Остановиться на этом аяте (для джуза: сура, аят).
        var stopAt: (s: Int, a: Int)? = nil }
    /// Какой джуз звучит (для подписи).
    private(set) var juz: Int?

    @ObservationIgnored private let player = AVQueuePlayer()
    @ObservationIgnored private var items: [(url: URL, ayah: Int?)] = []
    @ObservationIgnored private var index = 0
    @ObservationIgnored private var opts = Options()
    @ObservationIgnored private var next: (index: Int, rep: Int, lap: Int)?
    @ObservationIgnored private var observers: [NSKeyValueObservation] = []
    @ObservationIgnored private var itemObserver: NSKeyValueObservation?
    @ObservationIgnored private var pausedBySpeech = false
    @ObservationIgnored private var activity: Any?

    private static let cdn = "https://cdn.islamic.network/quran"

    override init() {
        super.init()
        player.automaticallyWaitsToMinimizeStalling = true
        observers.append(player.observe(\.timeControlStatus, options: [.new]) { [weak self] p, _ in
            DispatchQueue.main.async { self?.syncStatus(p.timeControlStatus) }
        })
        NotificationCenter.default.addObserver(self, selector: #selector(itemEnded(_:)), name: .AVPlayerItemDidPlayToEndTime, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(itemFailed(_:)), name: .AVPlayerItemFailedToPlayToEndTime, object: nil)
        setupRemote()
        Task { @MainActor in
            RecitationBridge.toggle = { Recitation.shared.toggle() }
            RecitationBridge.stop = { Recitation.shared.stop() }
        }
    }

    // MARK: Адреса

    static func globalAyah(_ s: Int, _ a: Int) -> Int {
        var n = 0
        for i in 1..<s { n += Catalog.shared.ayahCount(i) }
        return n + a
    }
    static func ayahURL(_ r: Reciter, _ s: Int, _ a: Int) -> URL {
        URL(string: "\(cdn)/audio/\(r.kbps)/\(r.id)/\(globalAyah(s, a)).mp3")!
    }
    static func surahURL(_ r: Reciter, _ s: Int) -> URL {
        URL(string: "\(cdn)/audio-surah/\(r.kbps)/\(r.id)/\(s).mp3")!
    }
    static func needsBasmala(_ s: Int) -> Bool { s != 1 && s != 9 }

    // MARK: Управление

    /// Слушать джуз целиком: от первого до последнего аята, суры подряд.
    func playJuz(_ j: Juz, reciter id: String, rate: Double, repeatAyah: Int = 1) {
        play(reciter: id, sura: j.start.s, .init(from: j.start.a, to: nil, single: false, repeatAyah: repeatAyah, rangeRepeat: 1, rate: rate, autoNext: true, stopAt: (j.end.s, j.end.a)))
        juz = j.n
    }

    func play(reciter id: String, sura s: Int, _ o: Options) {
        let r = Catalog.shared.reciter(id)
        let total = Catalog.shared.ayahCount(s)
        guard total > 0 else { return }
        Speech.shared.stop()
        AudioSessionManager.activate()
        opts = o
        if o.stopAt == nil { juz = nil }
        let f = max(1, min(o.from, total))
        var t = o.single ? f : max(f, min(o.to ?? total, total))
        if let stop = o.stopAt, stop.s == s { t = min(t, stop.a) }
        if r.byAyah {
            items = []
            if f == 1 && Self.needsBasmala(s) && !o.single { items.append((Self.ayahURL(r, 1, 1), 0)) }
            for a in f...t { items.append((Self.ayahURL(r, s, a), a)) }
        } else {
            items = [(Self.surahURL(r, s), nil)]
        }
        reciterId = r.id; sura = s; from = f; to = t; rep = 0; lap = 0; error = nil; rate = o.rate
        index = 0
        status = .loading
        start(index: 0, rep: 0, lap: 0)
    }

    @ObservationIgnored private var current: AVPlayerItem?
    @ObservationIgnored private var queued: AVPlayerItem?

    private func start(index i: Int, rep rp: Int, lap lp: Int) {
        index = i; rep = rp; lap = lp
        ayah = items[i].ayah
        player.removeAllItems()
        let item = makeItem(items[i].url)
        current = item
        player.insert(item, after: nil)
        watch(item)
        queueNext()
        player.defaultRate = Float(rate)
        player.playImmediately(atRate: Float(rate))
        publish()
    }
    private func makeItem(_ url: URL) -> AVPlayerItem {
        let it = AVPlayerItem(url: url)
        it.audioTimePitchAlgorithm = .timeDomain
        return it
    }
    private func watch(_ item: AVPlayerItem) {
        itemObserver = item.observe(\.status, options: [.new]) { [weak self] it, _ in
            if it.status == .failed { DispatchQueue.main.async { if it === self?.current { self?.fail() } } }
        }
    }
    /// Что звучит после текущего (с учётом повторов).
    private func computeNext() -> (index: Int, rep: Int, lap: Int)? {
        if rep + 1 < max(1, opts.repeatAyah) && items[index].ayah != 0 { return (index, rep + 1, lap) }
        if index + 1 < items.count { return (index + 1, 0, lap) }
        if lap + 1 < max(1, opts.rangeRepeat) {
            let first = items.firstIndex { $0.ayah != 0 } ?? 0
            return (first, 0, lap + 1)
        }
        return nil
    }
    /// Следующую запись загружаем заранее — переход между аятами почти без паузы.
    private func queueNext() {
        if let q = queued, player.items().contains(where: { $0 === q }) { player.remove(q) }
        queued = nil
        next = computeNext()
        if let n = next, let cur = current {
            let it = makeItem(items[n.index].url)
            queued = it
            player.insert(it, after: cur)
        }
    }

    @objc private func itemEnded(_ n: Notification) {
        guard let item = n.object as? AVPlayerItem else { return }
        DispatchQueue.main.async { if item === self.current { self.advance() } }
    }
    @objc private func itemFailed(_ n: Notification) {
        guard let item = n.object as? AVPlayerItem else { return }
        DispatchQueue.main.async { if item === self.current { self.fail() } }
    }

    private func advance() {
        if let n = next, let q = queued {
            index = n.index; rep = n.rep; lap = n.lap
            ayah = items[index].ayah
            current = q
            queued = nil
            watch(q)
            if player.currentItem !== q {
                player.removeAllItems(); player.insert(q, after: nil)
                player.playImmediately(atRate: Float(rate))
            }
            queueNext()
            publish()
            return
        }
        // Диапазон закончился
        if opts.autoNext && !opts.single, let s = sura, s < 114, let r = reciterId, (opts.stopAt.map { s < $0.s } ?? true) {
            var o = opts; o.from = 1; o.to = nil
            play(reciter: r, sura: s + 1, o)
            return
        }
        stop()
    }

    private func fail() {
        guard status != .idle else { return }
        status = .error
        error = "Запись не загрузилась. Проверьте интернет и попробуйте ещё раз."
        player.pause()
        publish()
    }

    private func syncStatus(_ t: AVPlayer.TimeControlStatus) {
        guard status != .idle, status != .error else { return }
        switch t {
        case .playing: status = .playing
        case .waitingToPlayAtSpecifiedRate: status = .loading
        case .paused: if status == .playing || status == .loading { if player.currentItem != nil { status = .paused } }
        @unknown default: break
        }
        publish()
    }

    func pause() { player.pause(); if status != .idle { status = .paused }; publish() }
    func resume() {
        guard status != .idle else { return }
        if status == .error, let r = reciterId, let s = sura {
            var o = opts; o.from = ayah.map { max(1, $0) } ?? from
            play(reciter: r, sura: s, o); return
        }
        AudioSessionManager.activate()
        player.playImmediately(atRate: Float(rate))
        publish()
    }
    func toggle() { status == .playing || status == .loading ? pause() : resume() }
    func stop() {
        player.pause()
        player.removeAllItems()
        current = nil; queued = nil; next = nil
        status = .idle; ayah = nil; sura = nil; reciterId = nil; error = nil; juz = nil
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        endActivity()
    }
    func pauseForSpeech() {
        if status == .playing { pause(); pausedBySpeech = true }
    }
    /// Следующий/предыдущий аят.
    func step(_ d: Int) {
        guard let r = reciterId, let s = sura, Catalog.shared.reciter(r).byAyah else { return }
        let cur = max(1, ayah ?? from)
        let target = cur + d
        guard target >= 1, target <= Catalog.shared.ayahCount(s) else { return }
        var o = opts; o.from = target; o.to = opts.single ? target : to
        if o.to! < target { o.to = nil }
        play(reciter: r, sura: s, o)
    }
    func setRate(_ r: Double) {
        rate = r
        player.defaultRate = Float(r)
        if status == .playing { player.rate = Float(r) }
    }
    func setRepeat(_ n: Int) { opts.repeatAyah = n; refreshQueuedNext() }
    func setRangeRepeat(_ n: Int) { opts.rangeRepeat = n; refreshQueuedNext() }
    func setAutoNext(_ b: Bool) { opts.autoNext = b }
    private func refreshQueuedNext() {
        guard status != .idle, !items.isEmpty else { return }
        queueNext()
    }

    // MARK: Экран блокировки и наушники

    private func setupRemote() {
        let c = MPRemoteCommandCenter.shared()
        c.playCommand.addTarget { [weak self] _ in self?.resume(); return .success }
        c.pauseCommand.addTarget { [weak self] _ in self?.pause(); return .success }
        c.togglePlayPauseCommand.addTarget { [weak self] _ in self?.toggle(); return .success }
        c.nextTrackCommand.addTarget { [weak self] _ in self?.step(1); return .success }
        c.previousTrackCommand.addTarget { [weak self] _ in self?.step(-1); return .success }
        c.stopCommand.addTarget { [weak self] _ in self?.stop(); return .success }
    }

    var ayahLabel: String {
        guard let s = sura else { return "" }
        if ayah == nil { return "Сура целиком" }
        if ayah == 0 { return "Басмала" }
        return "Аят \(ayah!) из \(Catalog.shared.ayahCount(s))"
    }

    private func publish() {
        guard let s = sura, let r = reciterId else { return }
        let rec = Catalog.shared.reciter(r)
        MPNowPlayingInfoCenter.default().nowPlayingInfo = [
            MPMediaItemPropertyTitle: "\(Catalog.shared.suraTitle(s)) · \(ayahLabel)",
            MPMediaItemPropertyArtist: rec.ru,
            MPMediaItemPropertyAlbumTitle: "Dália — Коран",
            MPNowPlayingInfoPropertyPlaybackRate: status == .playing ? rate : 0,
        ]
        updateActivity()
    }

    // MARK: Dynamic Island

    private func updateActivity() {
        guard Prefs.liveActivities, ActivityAuthorizationInfo().areActivitiesEnabled,
              let s = sura, let r = reciterId else { return }
        let state = RecitationAttributes.ContentState(ayah: ayah ?? -1, total: Catalog.shared.ayahCount(s), playing: status == .playing || status == .loading)
        if let a = activity as? Activity<RecitationAttributes>, a.attributes.suraNumber == s, a.activityState == .active {
            Task { await a.update(ActivityContent(state: state, staleDate: nil)) }
            return
        }
        endActivity()
        let meta = Catalog.shared.suraMeta(s)
        let attrs = RecitationAttributes(suraNumber: s, suraTitle: Catalog.shared.suraTitle(s),
                                         suraArabic: (meta?.arabic ?? "").replacingOccurrences(of: "سُورَةُ ", with: ""),
                                         reciter: Catalog.shared.reciter(r).ru)
        activity = try? Activity.request(attributes: attrs, content: ActivityContent(state: state, staleDate: nil))
    }
    private func endActivity() {
        if let a = activity as? Activity<RecitationAttributes> {
            Task { await a.end(nil, dismissalPolicy: .immediate) }
        }
        activity = nil
    }
}
