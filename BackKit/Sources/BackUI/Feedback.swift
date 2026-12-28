import AppKit

/// Use one player per controller on the main thread. Resolve assets in the calling app.
public final class BackFeedbackPlayer {
    private var sounds = [URL: NSSound]()
    private var active: NSSound?
    public init() {}

    public func play(_ name: String, volume: Double, bundle: Bundle = .main) {
        guard volume.isFinite, volume > 0,
              let url = bundle.url(forResource: name, withExtension: "wav", subdirectory: "Sounds") else { return }
        if sounds[url] == nil { sounds[url] = NSSound(contentsOf: url, byReference: false) }
        guard let sound = sounds[url] else { return }
        active?.stop()
        sound.volume = Float(min(1, volume))
        sound.currentTime = 0
        sound.play()
        active = sound
    }
}
