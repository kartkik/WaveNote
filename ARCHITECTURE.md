# VoicePad architecture

SwiftUI views render observable view-model state. `RecorderViewModel` owns the library and coordinates recording, transcription, reminders, and summary writes. `PlayerViewModel` mediates playback, rate, and seeking. AVFoundation objects stay in the audio services.

`Recording` represents both an audio recording and a written note. A written note has no audio URL. Each record has a stable UUID, and decoding supplies defaults for fields that did not exist in earlier versions. `FileStorageService` retains the existing library location, resolves saved audio paths against the current app container, and atomically writes metadata. Audio remains in separate files.

`LocalTranscribing` and `NoteSummarizing` define the AI service boundaries. WhisperKit uses a local model and Foundation Models provides generative summaries and grounded answers on supported devices. Basic extraction and retrieval use Swift string matching. The current library search scans local metadata in memory.

The interface defines its accent, spacing, and card radius in `VoicePadStyle`. The library lock uses LocalAuthentication and a privacy overlay on the main interface and in-app editors.

Live capture uses one AVAudioEngine input tap for file recording and Apple's on-device speech recognizer. VoicePad saves the audio and latest transcript when the user stops. Standalone dictation uses the same recognizer without an audio file. The keyboard extension receives only an explicitly published text draft through a protected, expiring App Group file. WidgetKit shortcuts route through VoicePad's existing lock and require confirmation before recording.
