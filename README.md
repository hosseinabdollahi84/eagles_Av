<p align="center">
  <img src="docs/hero.png" width="100%" alt="Eagles AV on three phones: checked messages, a phone scan and the problems of a risky app" />
</p>

<h1 align="center">Eagles AV</h1>

<p align="center">
  Finds dangerous apps, fake payment pages and scam messages on Android.<br />
  Works offline. Opens nothing. Explains everything.
</p>

Fake court notices, fake benefit payments and fake Shaparak pages all work the same way: an SMS with a link, then a page that asks for your card or an app that reads your bank codes. Eagles AV checks each of those steps.

## What it does

| Tool | What you get |
|---|---|
| **Scan this phone** | Checks every installed app and lists the ones that need your attention |
| **Links and messages** | Checks payment links and every SMS with a link, old and new |
| **One app** | A full report on a single app |
| **APK file** | Checks a file before you install it. You can also share the file to Eagles AV |
| **App access** | Shows which apps can read your SMS, control the screen or use the microphone right now, and takes you to the switch |
| **Phone checkup** | Looks at the screen lock, security updates, USB debugging and root |
| **New apps** | Notices what you installed or updated since the last scan and checks only that |

## Links and messages

<p align="center">
  <img src="docs/messages.png" width="250" alt="Checked messages: two dangerous, one to review, the rest fine" />
  &nbsp;&nbsp;
  <img src="docs/link.png" width="250" alt="Report of a fake Shaparak link with the real owner of the address" />
</p>

Turn it on once under **Links and messages**, and Eagles AV checks:

- **the messages you already have**, up to the newest 1,000 with a link,
- **each new message as it arrives**, even while the app is closed. You get a warning if the link looks dangerous, and silence if it looks fine,
- **any link you paste or share** from Telegram, WhatsApp, a browser or another app.

### Why checking a link can't infect the phone

Eagles AV reads the address and never visits it. No page is loaded, no file is downloaded and no code from the link runs. The check happens on the phone, without internet, so the sender can't even see that you received the message.

Two buttons go online, and only when you tap them:

- **Show where it goes** asks a shortening service such as bit.ly for the full address, then stops. It never contacts the site behind it.
- **Ask VirusTotal** looks up what antivirus engines already know about the link. This sends the address to VirusTotal, so skip it for links that carry something private.

### What makes a link suspicious

| Sign | Example |
|---|---|
| Imitates Shaparak | `shaparak.pay-sample.top` or `shapark.sample.com`. The real gateway always ends in `shaparak.ir` |
| Borrows the name of a payment service | "zarinpal" or a misspelling of it, on another domain |
| Poses as a court, benefit or bank service | `sana-eblagh.sample.xyz` instead of an `.ir` address |
| Downloads an app | The link ends in `.apk` |
| Hides the real address | `bank.ir@sample.net`, or `bank.ir.sample.net` |
| Uses look-alike letters | A Cyrillic "а" in place of a Latin "a" |
| Has no name or lives on a throwaway server | Raw IP addresses, free tunnels, very cheap domain endings |
| Hides where it goes | Short links |
| Comes with a bait | The text talks about a complaint, a prize or a blocked card, and came from a private mobile number |

### About the SMS permission

It is optional, and everything else works without it. Android asks to let the app "send and view" messages because it treats both as one group. Eagles AV only asks to read and receive, so it can't send any.

If you installed the app from an APK on Android 15 or newer, Android may block this permission. Open **App info**, tap the three dots, choose **Allow restricted settings** and try again.

## How an app scan works

<p align="center">
  <img src="docs/home.png" width="250" alt="Home screen: one risky app, and one dot for each checked app" />
  &nbsp;&nbsp;
  <img src="docs/report.png" width="250" alt="Report of a risky app: safety score 8 of 100 and what to do" />
  &nbsp;&nbsp;
  <img src="docs/problems.png" width="250" alt="The problems of that app, the worst first, each with its reason" />
</p>

| Step | What happens | Where |
|---|---|---|
| Package | Reads the version, the signer and the store it came from, and computes the SHA-256 | On the phone |
| Permissions | Looks at each permission, and at combinations that banking trojans need | On the phone |
| Links | Searches the code, resources and manifest for web addresses | On the phone |
| Code | Looks for packers, encrypted code and apps hidden inside the app | On the phone |
| VirusTotal | Looks up the file's hash and reads the engine and sandbox results | Online, optional |
| Gemini | Reads the evidence and sums it up in plain words | Online, optional |

The report starts with a safety score, then lists the problems from worst to least. Each one says what was found, where, and why it matters.

| Score | Result |
|---|---|
| 71 to 100 | Looks OK |
| 41 to 70 | To review |
| 0 to 40 | Risky |

Some rules worth knowing:

- An app from outside a store that reads your SMS and carries a Telegram bot to send them to is risky, even if everything else looks clean.
- A fake payment page is always risky, whatever the other checks say.
- A long list of permissions alone can't make an app risky, because chat apps need many of them. Combinations that malware needs can.
- An app with an official name, such as Sana or a mobile bank, gets a note if it didn't come from a store.
- Gemini can move the score by 12 points at most.

### How the offline check works

This part always runs, needs no key and sends nothing. The app being checked is never started. Eagles AV opens its APK file like a zip archive and reads what is inside.

1. **Origin.** It asks Android which store installed the app, who signed it and whether it has an icon. No icon, a test signature or an unknown source each add suspicion.
2. **Permissions.** It reads every permission the app asks for, including screen control and device admin, which don't show up in the usual list. Then it looks for combinations. Reading SMS is normal for an SMS app. Reading SMS with a hidden icon is not.
3. **Addresses.** It searches the compiled code, resources and text files for web addresses, up to 3,000 per app. It flags fake Shaparak pages, Telegram bots, Discord webhooks, temporary servers and raw IP addresses.
4. **Hidden code.** It measures how random the code looks. Normal code scores about 6 of 8, and encrypted code comes close to 8. It also recognizes known packers, apps packed inside the app, and code disguised as another file type.
5. **Score.** Every finding has points, and they add up to the suspicion. The safety score is 100 minus that. Permissions count half for apps from a known store, and all permissions together are capped.

An example, an app sent as a file in a chat:

| Finding | Points |
|---|---|
| Can read your messages, and sees new ones as they arrive | 24 |
| Reads messages, came from outside a store | 15 |
| Sends data to a Telegram bot | 22 |
| Can forward your messages, because it has both | 20 |
| Not from a store | 4 |
| **Suspicion** | **85** |
| **Safety score** | **15 of 100, Risky** |

The offline check has no list of known viruses. It judges what an app is able to do, so it can notice new malware that no list has yet, and it can miss malware that hides well. That is what VirusTotal adds.

Links and SMS are checked offline too, with the signs listed under [What makes a link suspicious](#what-makes-a-link-suspicious).

### How the VirusTotal check works

[VirusTotal](https://www.virustotal.com) runs a file past about 70 antivirus engines. Eagles AV asks it when you check a single app or an APK file, and only after you add a key. A scan of the whole phone stays offline.

1. **Fingerprint.** The phone computes the SHA-256 of the file. The same file always gives the same fingerprint, and nobody can rebuild the app from it.
2. **Lookup.** Only the fingerprint is sent. If anyone submitted this exact file before, the answer is already there.
3. **Unknown file.** If VirusTotal has never seen the file, the check stops here. With **Upload unknown apps** turned on, the file is uploaded instead, and the app waits up to 6 minutes for the engines. VirusTotal shares uploads with security companies, so leave this off for private or work apps.
4. **Behavior.** If VirusTotal has run the file in a sandbox, the report also shows what the app did there and which servers it contacted.
5. **Score.** The answer changes the safety score:

| Engines that flag the file | Effect |
|---|---|
| None, out of 30 or more | Suspicion found on the phone counts less than half. A fake payment page stays risky |
| 1 or 2 | At least **To review**, because so few can be a false alarm |
| 3 or more | Always **Risky** |

If there is no key or no internet, the checks on the phone still give you a full report.

### How well it works

| Checked | Looks OK | To review | Risky |
|---|---|---|---|
| 28 popular open-source apps, all installed from outside a store | 24 | 4 | 0 |
| 40 ordinary messages with a link | 40 | 0 | 0 |
| 17 made-up scam messages | 0 | 5 | 12 |

The four apps to review are a remote control tool, a browser, a chat app and an SMS app. All of them ask for access that would be alarming in a simpler app. These samples are small and helped to tune the rules, so expect a mistake now and then.

## Get started

You need [Flutter](https://docs.flutter.dev/get-started/install) 3.35 or newer and a phone with Android 7 or newer.

```bash
git clone https://github.com/hosseinabdollahi84/eagles_Av.git
cd eagles_Av
flutter pub get
flutter run --release
```

The app starts in dark mode. You can switch to light under **Settings**.

The online checks are off until you add a key there:

- VirusTotal: create a free account and copy the key from your profile on [virustotal.com](https://www.virustotal.com).
- Gemini: create a key in [Google AI Studio](https://aistudio.google.com).

The free VirusTotal key allows 4 requests a minute and is for personal use only.

## Privacy

- There are no accounts, ads or trackers, and no server of our own.
- Your messages never leave the phone, and the app keeps no copy of them.
- API keys are stored encrypted on the phone and are left out of backups.
- VirusTotal gets the file's hash. The file itself is only sent if you turn on **Upload unknown apps**.
- Gemini gets the app's name, permissions, hosts and findings, never the file or your messages.
- Eagles AV lists itself under **App access**, like any other app.

## Project layout

```
lib/
├── analysis/      Rules for links, permissions, code and the risk score
├── app/           Colors, theme, texts and navigation
├── controllers/   State of each screen
├── models/        Reports and findings
├── pages/         Screens
├── services/      Native bridge, SMS, VirusTotal, Gemini, history and settings
└── widgets/       Shared interface parts
android/           Native scanner and SMS receiver in Kotlin
docs/              Screenshots, made with sample data
test/              Tests for rules, services and screens
```

Run the checks with:

```bash
flutter analyze
flutter test
cd android && ./gradlew :app:testDebugUnitTest
```

## Good to know

Apps are checked when you ask for it, and new SMS as they arrive if you turned that on. No scanner catches everything. A good score means that nothing was found, not that nothing is there.

Use it on apps you are allowed to analyze. It is made for education and personal security research.

The interface uses [Gabarito](https://github.com/naipefoundry/gabarito), [Figtree](https://github.com/erikdkennedy/figtree) and [Vazirmatn](https://github.com/rastikerdar/vazirmatn), all under the SIL Open Font License.
