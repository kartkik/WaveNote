# WaveNote feature roadmap

| Priority | Feature | First release |
| --- | --- | --- |
| 1 | Keyboard dictation inside WaveNote | Add a text note composer with a native text editor. Let users type or dictate with the iOS keyboard, edit the text, and save it without an audio file. Keyboard dictation depends on the active keyboard and device settings. |
| 2 | Transcript editing and export | Let users correct a recording's transcript, copy it, and share it as plain text. |
| 3 | Organize notes | Add user-defined tags and search across recording titles, transcripts, and text notes. |
| 4 | Audio bookmarks | Let users mark a timestamp while recording or listening and tap a bookmark to jump to that moment. |
| 5 | Agenda and reminders | Let users set a reminder from a note and see upcoming reminders in one place. |

## Keyboard dictation scope

Start with dictation inside WaveNote. Keep audio recordings and text notes independently saveable. Verify typing, dictation where available, editing, and reopening saved notes.

Treat dictation into other apps as a separate project. Apple's custom keyboard extensions cannot access the microphone. Evaluate supported iOS workflows before committing to cross-app dictation. [Apple’s Custom Keyboard guide](https://developer.apple.com/library/archive/documentation/General/Conceptual/ExtensibilityPG/CustomKeyboard.html)



# VoicePad — Production-Ready Offline AI Voice Notes

## Project objective

Build a complete, production-ready iOS application named **VoicePad**, inspired by VoiceNote, Apple Voice Memos and modern AI note-taking applications.

VoicePad allows users to record conversations, meetings, lectures, personal thoughts and ideas, automatically transcribe audio, generate intelligent summaries and organize their knowledge.

The main selling point is complete privacy. All recording, transcription, AI inference, storage and search must happen locally on the device.

## 1. Existing project instructions

- Inspect the entire existing project before making changes.
- Understand the current architecture, dependencies and implemented features.
- Preserve existing working functionality.
- Rename the application to VoicePad.
- Do not unnecessarily rewrite existing business logic.
- Do not delete existing user recordings or data.
- Use the provided UI reference as the design direction.
- Establish a reusable design system before implementing individual screens.
- Do not randomly change approved UI designs during subsequent development.
- Implement real functionality rather than placeholder buttons or mock responses.
- Build and test the application after completing each module.

## 2. Technology stack

Use native iOS technologies wherever possible.

- Swift
- SwiftUI
- UIKit integration where necessary
- MVVM with Clean Architecture principles
- Swift Concurrency and async/await
- AVFoundation
- AVAudioEngine
- AVAudioRecorder
- AVAudioPlayer
- Speech framework
- WhisperKit or another suitable local transcription engine
- Apple Foundation Models framework on supported devices
- Core ML or another compatible local inference engine for fallback summarization
- SwiftData or SQLite/GRDB
- Keychain
- LocalAuthentication
- App Intents
- WidgetKit
- ActivityKit
- XCTest

Target iOS 17 and above where practical. Use availability checks for newer APIs.

Choose dependencies based on performance, licensing, device compatibility and offline capabilities.

## 3. Strict privacy requirements

Privacy is a core product requirement, not an optional setting.

- No cloud backend.
- No mandatory internet connection.
- No user registration.
- No login screen.
- No external AI APIs.
- No OpenAI, Gemini or Claude API integration.
- No Firebase Analytics.
- No third-party tracking.
- No advertising SDKs.
- No uploading recordings or transcripts.
- No remote logging containing user information.
- No automatic cloud synchronization.
- Store recordings, transcripts and summaries locally.
- Apply appropriate iOS file protection.
- Support Face ID and passcode protection.
- Exclude sensitive application data from automatic cloud backups.
- Allow users to permanently delete their data.
- Allow manual export only through explicit user actions.

Bundle necessary offline models where technically and legally practical.

If a model requires downloading or system provisioning, clearly communicate this limitation. Never silently use an online service.

The application must work in airplane mode after all required local models are available.

## 4. Modern UI and design system

Create a premium, consistent visual identity.

Design direction:

- Minimal Apple-inspired interface.
- Beautiful dark and light themes.
- Purple or indigo accent color.
- SF Pro typography.
- SF Symbols.
- Consistent corner radius and spacing.
- Subtle haptic feedback.
- Smooth transitions.
- Interactive audio waveforms.
- Skeleton loading states.
- Accessible contrast.
- Dynamic Type.
- VoiceOver support.
- Reduced Motion support.

Create reusable components:

- VoicePadButton
- RecordingCard
- WaveformView
- AudioPlayerView
- RecordingTimer
- TranscriptSegmentView
- SummaryCard
- ActionItemCard
- FolderCard
- TagView
- EmptyStateView
- SearchBar
- MiniAudioPlayer
- ProcessingProgressView
- ErrorStateView

Avoid hardcoding colors, spacing and typography across screens.

## 5. Application screens

Implement all the following screens with complete navigation and functionality.

### Onboarding

- Welcome to VoicePad.
- Explain offline AI capabilities.
- Explain privacy and local storage.
- Request microphone permission when appropriate.
- Configure local transcription and AI model availability.
- Allow users to skip optional setup.

### Home

- Personalized greeting.
- Quick recording button.
- Recent recordings.
- Pinned notes.
- Favorite recordings.
- Today and previous date sections.
- Search.
- Sorting and filtering.
- Recording duration.
- Transcript processing status.
- Summary availability.
- Mini audio player.
- Context menus.
- Swipe actions.

### Recording screen

- Real-time audio waveform.
- Recording timer.
- Pause and resume.
- Stop and save.
- Cancel recording with confirmation.
- Add bookmarks during recording.
- Add text notes while recording.
- Select folder and tags.
- Audio input level.
- Audio quality settings.
- Background recording.
- Screen-lock recording.
- Audio interruption handling.
- Recording recovery after unexpected termination where possible.
- Live Activity support where appropriate.

### Recording details

Provide a segmented interface containing:

1. Audio
2. Transcript
3. AI Summary
4. Notes

Display recording title, date, duration, size, folder, tags and processing status.

Support rename, favorite, pin, duplicate, move, share and delete.

### Audio player

- Play and pause.
- Interactive waveform seeking.
- Playback progress.
- Skip forward and backward.
- Playback speed from 0.5x to 2x.
- Background playback.
- Lock-screen media controls.
- Bookmark navigation.
- Trim audio.
- Save edited audio as a separate copy.
- Maintain playback position.

### Transcript screen

- Automatic offline transcription.
- Optional live transcription.
- Timestamped transcript segments.
- Tap a segment to seek audio.
- Highlight the currently playing segment.
- Edit transcript text.
- Search within transcript.
- Copy selected text.
- Copy complete transcript.
- Export transcript.
- Language selection.
- Automatic language detection when supported.
- Retranscribe recording.
- Display transcription progress.
- Cancel and retry transcription.

Support speaker diarization only if a reliable compatible offline model is available. Otherwise, support manual speaker labels without pretending automatic identification works.

### AI summary screen

Generate summaries from the transcript using a local AI model.

Provide:

- Automatically generated title.
- Short summary.
- Detailed summary.
- Key points.
- Action items.
- Decisions.
- Important dates.
- Follow-up questions.
- Important quotations grounded in the transcript.
- Topic extraction.
- Suggested tags.
- Editable generated content.
- Copy and export.
- Regenerate summary.
- Custom summary instructions.

Summary templates:

- General notes
- Meeting minutes
- Lecture notes
- Interview
- Personal journal
- Brainstorming
- To-do list
- Business discussion
- Study guide

Action items should be interactive checkboxes with locally persisted completion status.

Do not invent facts that are absent from the transcript.

### Ask VoicePad

Implement a fully offline AI assistant that answers questions about recordings and transcripts.

Example questions:

- What were the important decisions?
- What tasks were assigned?
- What did we discuss about the release?
- Create a study guide from this lecture.
- Convert this recording into meeting minutes.
- Find the important deadlines.

Use local retrieval and local model inference.

Provide references to relevant transcript segments where possible.

Allow users to ask questions about a single recording or multiple selected recordings.

### Folders

- Create folders.
- Rename folders.
- Custom folder colors and icons.
- Move recordings.
- Folder recording count.
- Folder search.
- Delete folders with confirmation.
- Smart collections.
- Favorites.
- Recently recorded.
- Unprocessed recordings.
- Archived recordings.

### Search

Implement fast offline search across:

- Recording titles.
- Transcripts.
- Summaries.
- Tags.
- Folders.
- Personal notes.
- Action items.

Provide highlighted search results and navigation to matching transcript timestamps.

Use SQLite FTS5 or another suitable local full-text search implementation.

Optional semantic search must use local embeddings.

### Settings

- Appearance.
- Accent color.
- Recording quality.
- Default transcription language.
- Automatic transcription.
- Automatic summarization.
- Local model management.
- Storage management.
- Face ID protection.
- Automatic app locking.
- Export settings.
- Privacy policy.
- Offline capability status.
- Delete all data.
- Application information.

## 6. Offline transcription architecture

Create a protocol-based transcription engine.

Support interchangeable implementations:

- Apple on-device speech recognition.
- WhisperKit or a compatible bundled local model.

When using Apple's Speech framework, explicitly require on-device recognition and verify device and language support.

Never fall back to server-based recognition.

Implement:

- Audio preprocessing.
- Audio chunking.
- Timestamp generation.
- Language detection when supported.
- Long recording support.
- Progress reporting.
- Cancellation.
- Error recovery.
- Model availability checking.
- Memory management.
- Processing queue.
- Retry mechanism.

Persist transcription progress where practical so interrupted jobs can resume.

## 7. Offline AI summarization architecture

Create a protocol-based AI inference layer.

Preferred implementation:

Use Apple Foundation Models when the framework and on-device model are available.

Fallback implementation:

Evaluate a compatible quantized local language model using Core ML, llama.cpp, MLX or another suitable inference runtime.

Select the fallback based on actual device memory, performance, licensing and application size constraints.

For unsupported devices, provide a basic extractive summarization engine that operates entirely offline.

Implement:

- Transcript chunking.
- Context window management.
- Hierarchical summarization for long transcripts.
- Structured output.
- Output validation.
- Prompt templates.
- Streaming output where supported.
- Cancellation.
- Progress reporting.
- Memory pressure handling.
- Model capability detection.

Never silently replace local inference with a cloud API.

Distinguish basic extractive summaries from full generative AI summaries.

## 8. Audio import and export

Support importing recordings from:

- Files application.
- Share sheet.
- Other applications through supported document import mechanisms.

Support common audio formats where supported by AVFoundation:

- M4A
- MP3
- WAV
- AAC
- CAF

Export options:

- Original audio.
- Plain text transcript.
- Markdown.
- PDF.
- JSON.
- SRT subtitles.
- VTT subtitles.
- AI summary.
- Meeting minutes.
- Complete recording package.

Support manual local backup and restore with versioned data formats.

Offer encrypted backup export.

## 9. Data models

Create production-ready models with stable UUIDs and appropriate relationships.

Required models:

- Recording
- Transcript
- TranscriptSegment
- RecordingSummary
- ActionItem
- Folder
- Tag
- Bookmark
- PersonalNote
- ProcessingJob
- ModelConfiguration
- UserPreferences

Recording should include:

- ID
- Title
- Created date
- Updated date
- Audio file path
- Duration
- File size
- Audio format
- Sample rate
- Folder ID
- Tags
- Favorite status
- Pinned status
- Archived status
- Transcription status
- Summarization status
- Playback position

Store audio files in the application file system rather than storing large audio blobs directly in the database.

Implement database migrations and safe file deletion.

## 10. Project architecture

Organize the project into feature-based modules.

```text
VoicePad/
├── App/
│   ├── VoicePadApp.swift
│   ├── AppRouter.swift
│   └── DependencyContainer.swift
├── Core/
│   ├── DesignSystem/
│   ├── Extensions/
│   ├── Utilities/
│   ├── Errors/
│   └── Protocols/
├── Domain/
│   ├── Entities/
│   ├── Repositories/
│   └── UseCases/
├── Data/
│   ├── Persistence/
│   ├── Repositories/
│   ├── FileStorage/
│   └── Migrations/
├── Services/
│   ├── Audio/
│   ├── Transcription/
│   ├── LocalAI/
│   ├── Search/
│   ├── Security/
│   ├── Export/
│   └── BackgroundProcessing/
├── Features/
│   ├── Onboarding/
│   ├── Home/
│   ├── Recorder/
│   ├── Player/
│   ├── RecordingDetails/
│   ├── Transcript/
│   ├── Summary/
│   ├── Assistant/
│   ├── Folders/
│   ├── Search/
│   └── Settings/
├── Resources/
├── Widgets/
└── Tests/
```

Use dependency injection and protocol-based services.

Keep ViewModels focused on presentation logic.

Use actors where appropriate to protect shared mutable state.

Avoid unnecessary architectural complexity.

## 11. Background processing

Implement safe background recording and playback using supported iOS audio capabilities.

For transcription and summarization:

- Use a persistent processing queue.
- Support cancellation and retry.
- Use background task scheduling when appropriate.
- Save intermediate processing state.
- Resume interrupted jobs.
- Handle application lifecycle changes.
- Handle thermal throttling and low-memory conditions.

Do not assume iOS allows unlimited background AI processing.

If processing cannot continue in the background, safely suspend it and resume when the application becomes active.

## 12. Production reliability

Handle the following scenarios:

- Microphone permission denied.
- Speech permission denied.
- Incoming phone calls.
- Bluetooth audio disconnection.
- Audio route changes.
- Application termination.
- Insufficient storage.
- Corrupted audio files.
- Missing local AI models.
- Unsupported devices.
- Unsupported languages.
- Long recordings.
- Low battery.
- Memory pressure.
- Thermal limitations.
- Failed transcription.
- Failed summarization.
- Database migration failures.

Never lose the original recording because transcription or summarization failed.

Use atomic file operations and recoverable processing states.

## 13. Native iOS integrations

Implement where supported:

- Siri Shortcuts.
- App Intents.
- Home-screen widgets.
- Lock-screen widgets.
- Live Activities.
- Control Center recording shortcut.
- Share sheet integration.
- Spotlight search, with an optional privacy setting.
- iPad adaptive layouts.
- Bluetooth microphone support.
- Headphone playback controls.

Ensure privacy-sensitive content is not exposed on the lock screen without user consent.

## 14. Testing

Create unit and integration tests for:

- Audio recording lifecycle.
- Audio playback.
- Recording persistence.
- Transcript generation.
- Transcript editing.
- Summary generation.
- Search indexing.
- Folder management.
- Data migration.
- Export and import.
- Processing queue.
- File deletion.
- Privacy settings.

Create UI tests for essential user journeys.

Test on real devices, including devices without Apple Intelligence support.

Test all core features in airplane mode.

Verify that no audio, transcript or personal information is transmitted externally.

## 15. App Store readiness

Prepare:

- Application icon.
- Launch screen.
- Permission descriptions.
- Privacy manifest where required.
- Privacy policy.
- Accessibility support.
- Third-party license notices.
- App Store screenshots.
- App Store description.
- Release build configuration.

Do not make unsupported privacy or AI capability claims.

## 16. Implementation order

Phase 1: Inspect the existing project and document its current state.

Phase 2: Rename the app to VoicePad and establish the design system.

Phase 3: Implement the complete modern UI and navigation.

Phase 4: Implement reliable audio recording and playback.

Phase 5: Implement persistence, folders, tags and search.

Phase 6: Implement offline transcription.

Phase 7: Implement offline AI summaries and action items.

Phase 8: Implement the offline AI assistant.

Phase 9: Implement security, import, export and backup.

Phase 10: Implement widgets, App Intents and native integrations.

Phase 11: Complete testing, optimization and App Store preparation.

## 17. Codex execution instructions

Do not stop after generating a development plan.

Proceed with actual implementation in the existing project.

Before making major architectural changes, explain the reason and preserve existing data compatibility.

For each phase:

1. Inspect relevant existing files.
2. Implement the required functionality.
3. Build the application.
4. Fix compilation errors.
5. Run relevant tests.
6. Verify the implemented functionality.
7. Update the development progress documentation.

Maintain the following files:

- README.md
- ARCHITECTURE.md
- DEVELOPMENT_PLAN.md
- PROGRESS.md
- PRIVACY.md
- AGENTS.md

Do not mark incomplete features as completed.

Do not use fake AI responses, simulated transcription or placeholder implementations in production code.

The final deliverable must be a functional, polished, privacy-first voice note application named VoicePad that can operate without an internet connection once its required local models are available.
