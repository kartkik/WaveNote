# VoicePad

VoicePad is a native SwiftUI notebook for voice recordings and written notes. Record with live metering, mark moments with bookmarks, or write and dictate through the iOS keyboard. Search the local library by note, transcript, summary, folder, or tag.

## Run the project

1. Open `WaveNote.xcodeproj` in Xcode and select the `WaveNote` scheme.
2. Choose an iPhone or iPad running iOS 26 or later. Set a signing team for a physical device.
3. Record or write a note. The first welcome screen automatically sets up the Medium transcription model. Choose Set Up Later if you want to finish setup in Settings.

The project and bundle identifier retain their existing names for compatibility. The app displays as VoicePad.

## Local intelligence

VoicePad downloads its transcription model during setup and processes audio locally. Apple Intelligence supplies an on-device generative model when available. On unsupported devices, summaries use excerpts and Ask VoicePad shows matching source passages. Keyboard dictation availability depends on the system keyboard, language, and iOS settings.

See [FEATURES.md](FEATURES.md) for the specification, [PROGRESS.md](PROGRESS.md) for implementation status, and [PRIVACY.md](PRIVACY.md) for data handling.

## Live capture, keyboard, and widgets

- Use the round red record button in **Notes** for simultaneous recording and on-device captions. The live recognizer uses the selected transcription language, or the device locale when the setting is automatic. The recording and latest transcript are saved to the library. If Apple’s speech recognizer is unavailable, VoicePad uses the downloaded transcription model to show captions in short updates. If neither route is available, VoicePad records audio and explains why captions are unavailable. Use **More Capture Options → Record Audio Only** to skip live transcription.
- In **Notes → Keyboard Dictation**, dictate, review, and select **Send to Keyboard**. In iOS **Settings → General → Keyboard → Keyboards → Add New Keyboard**, add VoicePad and allow Full Access for local draft sharing. Switch to VoicePad in a text field and tap the **Insert VoicePad Dictation** waveform button. You can also copy and paste the draft without enabling the extension.
- Add **Live Recording**, **New Note**, or **Agenda** from the widget gallery. Each has a small Home Screen widget and circular and rectangular Lock Screen variants. These shortcuts display no note content.
- For a signed device build, register the App Group `group.ai.wavenote.app` with the Apple Developer team and grant it to the WaveNote and VoicePadKeyboard targets. Use the same signing team for the app and both extensions. No server setup is required.

### Choose a transcription model

Open **Settings → Transcription Model** to choose Low, Medium, High, or Ultra and see which model is active. Setup shows download progress separately from local preparation. Use **Redownload** if a model fails to open.


### Keyboard clipboard

Tap the clipboard icon, then **Paste** to insert and save the current text or links locally. Pasted images are saved for reuse. Tap a saved text or link to insert it. Tap an image to copy it back to the iOS clipboard for pasting into an app that accepts images. Use the delete buttons or **Clear History** to remove saved items. The clipboard panel works from user-initiated pastes and does not track other apps' copy events.


The VoicePad keyboard has emoji categories, recents, skin-tone choices for supported emoji, and a system keyboard switcher. For Apple’s full emoji picker or dictation directly into another app’s active field, use the iOS keyboard via the globe. In VoicePad’s dictation editor, words appear in the draft field as speech is recognized. For cross-app transfer, stop and send the draft, then insert it with the VoicePad keyboard.

Replay the animated introduction from **Settings → Show Welcome Screen**.

## Annual transcription subscription

VoicePad offers one free transcription preview of up to 60 seconds on a device. The preview is shared by saved-recording transcription, live captions, and VoicePad dictation. A preview that produces text uses the single preview even when the clip is shorter than a minute. A failed or silent attempt leaves the preview available. Audio recording and access to existing notes and transcripts remain available after the preview.

Create an **auto-renewable, one-year** subscription named **VoicePad Annual Transcription** in App Store Connect for the VoicePad app. Use product ID `ai.wavenote.app.annual`, select your desired U.S. price point around **US$20 per year**, and review Apple’s prices for the storefronts you enable. StoreKit supplies the current regional price. Future price changes can be made in App Store Connect while retaining the product ID.

For local purchase testing, select the **VoicePad Local StoreKit** scheme and run from Xcode on an iPhone simulator. The scheme already loads `VoicePad.storekit`, which has a US$20.00 test price. Open **Upgrade** to make a simulated purchase. To test the unsubscribed state again, delete the test transaction under **Debug → StoreKit → Manage Transactions** and relaunch. Select a different storefront in the StoreKit configuration to check currency display. For App Store Connect pricing, use the standard **WaveNote** scheme. Supply a hosted privacy-policy URL, complete the subscription metadata, and submit the subscription with the app for review.

To preview the subscription screens independently of StoreKit transactions, open **Edit Scheme → Run → Arguments** for **VoicePad Local StoreKit**. Enable either `-VoicePadPreviewSubscribed` or `-VoicePadPreviewUnsubscribed` and rerun on an iPhone simulator. Disable both arguments to test purchases. These arguments only affect Debug builds on the simulator.
