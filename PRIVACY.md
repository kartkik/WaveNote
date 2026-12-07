# VoicePad privacy

VoicePad stores audio and note metadata in its local app container. The library directory is excluded from automatic backups and uses iOS file protection until first device unlock. Optional Face ID or device passcode authentication controls access to the app interface.

Transcription setup downloads model and tokenizer files. Audio transcription and supported Apple Intelligence requests use on-device inference. VoicePad defines no account, analytics service, or cloud data backend. iOS keyboard dictation follows Apple’s settings and processing behavior for the selected keyboard and language.

Reminder notifications use generic wording. When you share or export a note, the destination you choose receives the selected content. Delete a note from its menu or use Delete All Notes in Settings to remove saved library items and associated reminders.

Live transcription and standalone dictation require iOS Speech Recognition permission. VoicePad requires on-device speech recognition and leaves live transcription unavailable if the device or language cannot support it locally. The keyboard extension cannot access the microphone. Full Access allows it to read the most recent draft you explicitly shared in the app's App Group and clear it after insertion. Shared drafts become unavailable after 15 minutes and can also be cleared manually. The keyboard keeps recent emoji choices on device. It does not log typed text or send keyboard input to a server. Widgets expose only shortcuts and display no note content.


The keyboard clipboard history stores text, links, and images you explicitly save using the system Paste control. History stays in the keyboard's local storage, is excluded from backups, and can be deleted item by item or cleared. It does not collect background copy events or send clipboard items to a server.

Apple processes subscription purchases. VoicePad checks verified StoreKit entitlements locally and stores a device-only Keychain flag when the free transcription preview is used. This does not include audio, transcripts, or note content.
