# VoicePad progress

## Implemented

- VoicePad display name and native SwiftUI notebook with animated, replayable onboarding and Notes, Favorites, Agenda, Folders, and Settings.
- The app icon keeps the six-bar waveform with consistent spacing, flat ivory on charcoal, and matching dark and tinted variants.
- Written notes with native keyboard dictation where available, an editable composer, and local storage.
- Tags, local folders with rename and delete controls, pinned and archived notes, search, and audio import from Files.
- Home includes an Upgrade toolbar button and a grouped capture bar. Unsubscribed users see the upgrade sheet when choosing live recording, with an available free preview and audio-only recording as options.
- The shared VoicePad Local StoreKit scheme loads the annual test product and offers Debug simulator arguments for previewing paid and free screens independently of test transactions.
- Notes, Favorites, Agenda, and folder lists use compact cards with timestamps, note previews, inline audio playback, and quick actions for summaries, favorites, sharing, and organization.
- Round red live recording control, the custom fluid waveform with captions, pause and resume, bookmarks during capture and playback, playback speed, seek, saved-audio waveform previews, non-destructive audio trimming, and recording notes.
- Timestamped Whisper transcripts, full-text transcript editing, transcript copying and sharing, Low/Medium/High/Ultra model setup with progress, and a queue that persists pending jobs across launches and supports cancellation.
- Local reminders with generic notifications and an upcoming Agenda. Export to plain text, Markdown, JSON, PDF, SRT, and WebVTT.
- Apple Intelligence summaries where available, excerpt summaries as a fallback, Ask VoicePad with matching source passages, and editable action-item checklists.
- On-device live transcription during recording, standalone dictation, and optional local draft transfer to the VoicePad keyboard. The redesigned keyboard includes emoji categories, recents, capitalization, and protected local history for user-initiated Paste and Save actions. The dictation editor displays live speech in the draft field.
- Live Recording, New Note, and Agenda widgets for Home Screen and Lock Screen.
- LocalAuthentication lock, library backup exclusion, file protection, and library deletion.

## Remaining production work

- Signed device verification for microphone capture, offline model setup and reload, Apple Intelligence, dictation, reminder delivery, and authentication.
- Folder colors and icons, background processing, partial recording recovery, and physical-device validation for live transcription and keyboard draft insertion.
- AI-generated structured action items and templates, transcript segment editing and highlighting, longer-context AI processing and complete backups.
- App Intents, Live Activities, lock-screen media controls, larger device and accessibility test coverage, and App Store packaging.

## Verified

- Unsigned Xcode build for generic iOS hardware.
- Five automated simulator tests covering legacy decoding, written-note metadata, source retrieval, PDF and subtitle output, and non-destructive audio trimming.
- Two UI tests for Notes and Favorites navigation and written-note persistence across relaunch.
- The app and both extensions build unsigned for iOS. Simulator checks passed for all three widget routes and the keyboard draft's expiration. Live microphone recognition, signed App Group access, keyboard insertion, and installed widget presentation still require device verification.
- Verified the Whisper model picker and a fresh Tiny download through Core ML preparation on an isolated iPhone simulator. The path regression test covers spaces and reserved characters in local model and recording URLs.
- The warm palette, grouped Notes feed, and keyboard clipboard build for both the simulator and the connected iPhone 13. Simulator tests covered note navigation, dictation draft review and copy, protected history persistence, and expiring keyboard handoff storage. Physical microphone and cross-app keyboard interaction require an on-device run.
- Installed and launched the signed update in place on the connected iPhone 13 running iOS 26.2.1. The app and keyboard use the same signed App Group.
- Installed the emoji, one-tap Paste and Save, and live draft update on the approved iPhone 13. Simulator checks passed for draft composition, clipboard persistence, and dictation editor review and copy. Live microphone recognition and system keyboard-extension paste behavior still require hands-on confirmation.
- Built and installed the animated welcome screen, contrast fixes, and fluid-waveform live recorder on the iPhone 13. Static contrast checks passed in light and dark palettes. CoreSimulator stalled before the UI tests ran, and the locked iPhone blocked the physical launch check.
- Added StoreKit annual transcription subscription UI, verified entitlement handling, regional price display, and restore and manage controls. The device-local free preview is shared across the three transcription paths and caps audio at 60 seconds. The iOS build and standalone preview-policy test passed. The $20.00 local StoreKit fixture is ready for sandbox testing. Production pricing and availability still require App Store Connect setup.
- Reminder setup now shows access status, keeps the editor open while requesting permission and scheduling, and links to iOS notification settings for denied or quiet delivery.

- Initial onboarding automatically downloads the Medium transcription model. Settings shows branded model levels and download progress. Existing saved selections and cache paths are compatible with the new labels.

- Live captions use the downloaded transcription model when system speech is unavailable or fails to return text after audible input. The offline preview processes short chunks, preserves recent audio when switching engines, and keeps recording past the free-preview limit. Failed attempts that produce no text leave the preview available.

- The redesigned cards build for iOS hardware. The iPhone simulator verified that the Summary shortcut opens Summary and that a written note opens from its card after relaunch.
- The refreshed icon variants passed Xcode asset compilation. The default waveform was visually checked at 60 × 60 pixels.
- The upgrade and capture updates passed the iOS build and three simulator UI tests covering Home and widget entry points, the sheet shown when the free preview is unavailable, and opening dictation and copying a draft. App Store purchase and restore remain pending sandbox verification.
- The standard iOS build passed after adding the local StoreKit scheme. The simulator switched from unsubscribed to subscribed and back using the preview arguments. A command-line StoreKit purchase test could not activate the local configuration, so the purchase transaction remains unverified.
