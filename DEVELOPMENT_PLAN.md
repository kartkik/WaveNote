# VoicePad development plan

The current implementation covers the native local library and its note, audio, transcription, review, and reminder workflows. See [PROGRESS.md](PROGRESS.md) for current verification and the remaining production scope.

1. Validate microphone capture, model setup and airplane-mode reload, notification delivery, and the privacy overlay on signed devices.
2. Extend the processing queue with job persistence, cancellation, lifecycle recovery, and validated offline fallbacks.
3. Add structured summaries and action items, full folder management, indexed search, and editing for timestamped transcripts.
4. Complete audio trimming, full backup and restore, additional exports, and remaining system integrations such as Live Activities.
5. Run device, accessibility, migration, long-recording, and low-storage tests before preparing App Store assets.
