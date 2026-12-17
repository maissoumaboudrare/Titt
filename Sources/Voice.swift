import AVFoundation
import Combine
import Speech

final class Voice: ObservableObject {
  private var engine: AVAudioEngine?
  private var request: SFSpeechAudioBufferRecognitionRequest?
  private var recognizer: SFSpeechRecognizer?
  private var task: SFSpeechRecognitionTask?
  @Published var listening = false
  @Published var error = ""
  @Published var following = false
  @Published var fraction = 0.0
  private var cursor = ScriptCursor("")
  private var lastSound = Date.distantPast
  private var generation = 0
  var moving: Bool { !listening || Date().timeIntervalSince(lastSound) < 0.42 }

  func start(script: String? = nil, from: Double = 0) {
    stop()
    error = ""
    let g = generation
    guard let script else {
      microphone(g)
      return
    }
    guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "fr_FR")),
      recognizer.supportsOnDeviceRecognition
    else {
      error = "Reconnaissance locale du français indisponible. Utilise le mode Niveau sonore."
      return
    }
    cursor = ScriptCursor(script, from: from)
    fraction = cursor.fraction
    self.recognizer = recognizer
    SFSpeechRecognizer.requestAuthorization { [weak self] status in
      DispatchQueue.main.async { [weak self] in
        guard let self, self.generation == g else { return }
        guard status == .authorized else {
          self.error = "Reconnaissance vocale refusée."
          return
        }
        self.microphone(g)
      }
    }
  }
  private func microphone(_ g: Int) {
    AVCaptureDevice.requestAccess(for: .audio) { [weak self] ok in
      DispatchQueue.main.async { [weak self] in
        guard let self, g == self.generation else { return }
        guard ok else {
          self.error = "Micro refusé"
          return
        }
        let engine = AVAudioEngine()
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else {
          self.error = "Micro indisponible"
          return
        }
        if let recognizer = self.recognizer {
          guard recognizer.supportsOnDeviceRecognition else {
            self.error = "Modèle local indisponible"
            return
          }
          let request = SFSpeechAudioBufferRecognitionRequest()
          request.requiresOnDeviceRecognition = true
          request.shouldReportPartialResults = true
          self.request = request
          self.following = true
          self.task = recognizer.recognitionTask(with: request) { [weak self] result, error in
            let text = result?.bestTranscription.formattedString
            let done = result?.isFinal == true || error != nil
            DispatchQueue.main.async { [weak self] in
              guard let self, g == self.generation else { return }
              if let text {
                self.cursor.follow(text)
                self.fraction = self.cursor.fraction
              }
              if done {
                self.stop()
                self.error = "Suivi local terminé. Relance Voix pour continuer."
              }
            }
          }
        }
        let request = self.request
        input.installTap(onBus: 0, bufferSize: 2048, format: format) { [weak self] buffer, _ in
          if let request {
            request.append(buffer)
            return
          }
          guard let p = buffer.floatChannelData?[0] else { return }
          let count = Int(buffer.frameLength)
          var sum: Float = 0
          for i in 0..<count { sum += p[i] * p[i] }
          if sum > Float(count) * 0.00012 {
            DispatchQueue.main.async { [weak self] in self?.lastSound = Date() }
          }
        }
        self.engine = engine
        do {
          try engine.start()
          self.listening = true
        } catch {
          self.stop()
          self.error = "Micro indisponible"
        }
      }
    }
  }
  func stop() {
    generation += 1
    engine?.stop()
    engine?.inputNode.removeTap(onBus: 0)
    engine = nil
    request?.endAudio()
    task?.cancel()
    task = nil
    request = nil
    recognizer = nil
    following = false
    listening = false
  }
}
