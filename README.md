# Word Steps

Word Steps is an offline Swedish, Ukrainian and Indonesian flashcard app for iPhone and Android. Each local calendar day offers up to five unseen words at the selected level.

Open Today and tap **Start studying**. The first side shows the Swedish headword. Tap the card for the English gloss, Swedish example and noun article where applicable. Tap it again to return to the Swedish side. **Already knew it**, **Still learning**, and **Skip** record different outcomes and advance to the next word. An open card stays available until the end of its local day. Words you never opened remain available for future sessions.

Tap **Lesson history** on Today to reread the words you’ve already seen, grouped by lesson date. Rereading leaves your daily progress and earlier answers as they were.

Tap **Blitz mode** on Today to practise every card at the selected level and restart the deck as often as you want. Blitz keeps the five-word lesson, history and spaced reviews as they were.

Open **Settings → Vocabulary level** to switch between **Beginner** and **Advanced**. Each level keeps its own lesson progress and history. Beginner has 135 everyday cards. Advanced has 50 cards for Swedish and Swedish as a second language at gymnasial nivå 3. **Browse exam vocabulary** opens all advanced cards right away without spending the daily cards. The cards are original general practice based on topics from the [Skolverket curriculum](https://www.skolverket.se/undervisning/gymnasieskolan/program-och-amnen-i-gymnasieskolan/gymnasieprogrammen-gy25/nationella-program/programs/FR25/SVEA).

**Review words** serves up to three due cards each time you open it. Marking a word **Still learning** schedules a review for tomorrow. Two successful reviews space the next ones by three and seven days. A miss returns the word to tomorrow’s queue. Review keeps the five-new-word session separate.

**Learned words** shows cards that completed the spaced reviews and words you marked **Already knew it**. Each level keeps its own lists.

**Settings → Appearance** offers System, Light and Dark. System follows the phone’s appearance by default. Settings also shows the installed version and build number. The app also shows the new version once when you first open it after installing an update.

## Study languages

Choose **Study language** in Settings. Each language saves its own lessons, history and reviews. Ukrainian starts with alphabet practice and opens vocabulary only after **I’m ready for words**. Indonesian opens its first vocabulary card on first entry. The app installs separately from Svenska dagligen and begins with fresh progress.

## Reminders

Reminders start off. In Settings, enable **Daily reminder**, allow notifications when iOS asks, and choose a time. The default is 08:00 local time. A reminder opens the first card or resumes the current card directly. No reminder is scheduled for a day with fewer than five new words or after that day's session has started.

The app queues up to 60 calendar days of dated reminders while five unseen words remain. Reopen the app to replenish that window or refresh the reminder time after changing time zones.

## Try it on your iPhone

You need a Mac with Flutter and Xcode, an Apple ID, and an iPhone with iOS 15 or later paired with the Mac.

1. From this project folder, run `flutter pub get` and `flutter build ios --config-only`.
2. Open `ios/Runner.xcworkspace` in Xcode. Select the **Runner** target and open **Signing & Capabilities**.
3. Enable automatic signing. Choose your **Personal Team** and give the app a unique bundle identifier if Xcode asks.
4. Select your iPhone as the run destination and click **Run**. The Runner scheme uses **Release** so you can reopen the app from the Home Screen and test notification taps with Xcode disconnected. If prompted on the iPhone, follow the device prompts to enable Developer Mode or trust the developer profile.

To install from the terminal instead, use `flutter run --release -d <iphone-id>` with your configured signing team.

## Try it on Android

Open the signed APK on the Android phone. If Android asks for permission, allow that source to install the file. For exam practice, select **Advanced** in Settings and open **Browse exam vocabulary** on Today.

To build a signed APK from source, set `SVENSKA_ANDROID_KEYSTORE` and `SVENSKA_ANDROID_PASSWORD_FILE` to the local signing files, then run `flutter build apk --release`. Keep the signing key private and reuse it for upgrades.

### Hardware smoke test

- Start a card, turn on Airplane Mode, close and reopen the app, and verify that the same Swedish front appears. Flip it and choose an answer. The next front and the new progress should appear without a connection.
- On a fresh local day with five unseen words, enable a reminder and set its time a few minutes ahead. Leave the app in the background. Tap the resulting alert and confirm that the first card opens directly.
- Repeat on another eligible day after fully closing the app. A cold launch should open directly on the Swedish front. On an eligible day when the app is already open, tap the banner and check the same behavior.
- Before a reminder is due, move its time again. Confirm the old time produces no alert and the new time produces one. After the alert fires, a second edit should produce no further alert that day.

## Deck source and authorship

The headword selection uses the Swedish [Kelly list](https://sprakbanken.se/resurser/kelly) from Språkbanken Text at the University of Gothenburg, [DOI 10.23695/6act-rs25](https://doi.org/10.23695/6act-rs25). The [downloaded LMF XML](https://svn.spraakbanken.gu.se/sb-arkiv/pub/lmf/kelly/kelly.xml) is listed under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).

The first everyday batch draws on common Kelly headwords. Later beginner additions are grouped by everyday situations. The original appointment and errand cards stay available in lesson history once seen. The glosses and Swedish examples were written for this app and checked for meaning and natural usage. The Kelly source file is separate from the bundled flashcards.

Run `python3 tool/validate_deck.py` to check the deck, or add `--append reviewed.json --output merged.json` to validate and export a reviewed expansion without changing existing card IDs.

## Automated checks

Run `flutter analyze` and `flutter test`. The tests cover the bundled deck, SQLite progress across relaunch, daily boundaries, card UI, reminder eligibility, time edits, changes of time zone, and cold and warm reminder routing. The hardware steps above verify delivery and permissions on your iPhone.

For a simulator smoke test, boot an iPhone simulator, run `flutter devices`, and use `flutter run -d <simulator-id>`. On Xcode 27.1, targeting a specific simulator also avoids a Flutter framework thinning error seen with a generic simulator build.
