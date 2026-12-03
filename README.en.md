# Captura: free screenshot app for Mac, with annotation editor and library

[🇧🇷 Português](README.md) · 🇺🇸 English

**Captura** is a free, **open-source screenshot app for macOS** (MIT license) for people who take screenshots all day and need to explain something with them. With one shortcut you capture a region, a window or the whole screen, mark what matters with **arrows, callouts, rectangles, step numbers, highlighter and blur**, and paste it anywhere: Slack, email, Teams, Jira, Zendesk, Notion, Google Docs. Everything is kept in a searchable **screenshot library**.

A **free Snagit alternative** built for the Mac: no subscription, no paid license, just the features people actually use every day.

## See Captura in action

[![Watch the Captura promo video in English](docs/captura-en.jpg)](https://cdn.jsdelivr.net/gh/athossouza/Captura@2af099747924ee060c4a4efcdf3804c8223296e1/docs/captura-en.mp4)

[Watch in your browser (32 s)](https://cdn.jsdelivr.net/gh/athossouza/Captura@2af099747924ee060c4a4efcdf3804c8223296e1/docs/captura-en.mp4) · [Download MP4](https://raw.githubusercontent.com/athossouza/Captura/main/docs/captura-en.mp4)

![Captura editor: screenshot annotated with a rectangle, a callout and step numbers](docs/editor-en.png)

## Why Captura exists

For years I used **TechSmith Snagit** to take screenshots at work: documenting bugs, explaining a screen to a customer, writing step-by-step guides, showing where to click. It’s an excellent tool, but it’s paid, with a license to renew.

One day I realized I always used the same small part of it: capture, draw an arrow or a callout, hide some sensitive data and paste it somewhere else. And, now and then, find an old screenshot in the library. I almost never opened the rest.

So I decided to build my own version, with only the essentials and the way I work: fast, native to macOS and free. That’s how Captura was born.

And if it solved my problem, it can solve other people’s too. That’s why it’s **free and open source**: anyone can download it, use it, study it and improve it, without paying anything.

## Features

- **Screenshot with one shortcut:** region (⌃⇧C), window (⌃⇧2), full screen (⌃⇧3) or full screen after 5 seconds, to catch open menus.
- **Mouse pointer in the screenshot:** if the pointer is inside the captured area, it shows up in the image, just like on screen (you can turn it off in the menu).
- **Copy and paste right away:** the capture goes straight to the clipboard. Just press ⌘V.
- **Annotation editor:** arrow, rectangle, ellipse, text, speech callout, step numbers (1, 2, 3…), highlighter, blur to hide passwords and personal data, and crop.
- **Everything stays editable:** click an arrow or a callout at any time to move it, stretch it, or change its color or line width. Unlimited undo and redo.
- **Screenshot library:** each capture is automatically named after the window it came from (the website title or the app), and you can search by name, app or date.
- **Drag and drop:** drag a thumbnail from the library straight into Slack, email or Finder, with a readable file name.
- **Export to PNG** at full Retina resolution.
- **English and Portuguese:** follows your Mac’s language, or pick one in the **Language** menu.
- **Lightweight and native:** written in Swift, lives in the menu bar, no account, no cloud, nothing sent to the internet. Your screenshots stay on your Mac.

![Captura library: captures named after the source window, with app and date](docs/library-en.png)

## Download and install

1. Download `Captura-x.y.z-macOS.zip` from the latest version in **[Releases](https://github.com/athossouza/Captura/releases/latest)**.
2. Unzip it (double-click the .zip) and drag **Captura.app** to your **Applications** folder.
3. Open Captura. The first time, macOS shows a security warning. See below how to allow it.

### Requirements

- **macOS 14 (Sonoma) or later.**
- Any Mac: with **Apple silicon** (M1, M2, M3, M4…) or an **Intel** processor. The app is universal.

### Security warning on first launch (this is normal)

Captura is distributed for free, outside the App Store, and **is not signed with Apple’s paid certificate** (the developer program costs US$ 99 per year). Because of that, the first time you open it, macOS shows a message such as *“Captura can’t be opened because Apple cannot check it for malicious software”* or *“Apple could not verify Captura is free of malware”*. It doesn’t mean the app has a virus, only that it didn’t go through Apple’s paid process. All the source code is right here, open for anyone to check.

To allow it, do this once:

1. Try to open Captura and click **OK** (or **Done**) in the message.
2. Open **System Settings › Privacy & Security**.
3. Scroll down to the **Security** section. You’ll see *“Captura was blocked…”*. Click **Open Anyway** and confirm with your password or Touch ID.
4. Open Captura again and click **Open**.

On macOS 14 (Sonoma) you can also **right-click** Captura.app › **Open** › **Open**.

If you prefer the Terminal, this command removes the “downloaded from the internet” flag and allows the app:

```bash
xattr -dr com.apple.quarantine /Applications/Captura.app
```

### Screen Recording permission

macOS only lets an app capture the screen if you allow it:

1. On the first capture (⌃⇧C), macOS asks for permission. If it doesn’t, open **System Settings › Privacy & Security › Screen & System Audio Recording** (or **Screen Recording**).
2. Turn on **Captura** in the list.
3. **Quit and reopen Captura.** The permission only takes effect after that.

To update to a new version, just replace the app in Applications. The permission usually keeps working; if captures stop working, turn Captura off and on again in the same list.

## FAQ

**Is Captura free?** Yes. It’s free and open source (MIT license), with no subscription and no license to renew.

**Why isn’t it on the App Store?** To stay free. Publishing on the App Store or officially signing the app requires paying Apple every year. In exchange, you allow the app once, as explained in [Security warning](#security-warning-on-first-launch-this-is-normal).

**Is it safe?** All the source code is in this repository. The app doesn’t connect to the internet, doesn’t collect data and doesn’t need an account.

**Does it replace Snagit?** For the most common use (capturing, annotating with arrows and callouts, blurring, copying and organizing screenshots), yes. It doesn’t record video, doesn’t do scrolling capture and has no templates.

**Does it work offline?** Yes. Nothing leaves your computer.

**Where are my screenshots stored?** In `~/Library/Application Support/Captura/Biblioteca/`, one folder per capture, with the original image preserved.

---

## Build from source

```bash
./build.sh --install
```

Builds (universal binary, Apple silicon and Intel), signs, installs to `/Applications/Captura.app` and opens it. To only build into `build/`, run `./build.sh`. To create a release .zip, run `./build.sh --release`.

The app is signed with the local certificate “Captura Local Signing” (in Keychain), so the Screen Recording permission survives rebuilds. Without that certificate the build uses ad-hoc signing, and the permission is lost on every build.

## Global shortcuts

| Shortcut | Action |
|---|---|
| ⌃⇧C | Capture region (Space switches to window) |
| ⌃⇧2 | Capture window |
| ⌃⇧3 | Capture full screen |
| ⌃⇧L | Open the library |

The menu bar icon also has **Capture Full Screen in 5 s** (for open menus; crop it in the editor afterwards), **Show Mouse Pointer in Captures** (on by default: the pointer appears where it was when you pressed the shortcut, if it’s inside the area), **Copy Automatically After Capture** (on by default: the capture goes straight to the clipboard; after annotating, use Copy to take the edited version) and **Open at Login**.

**Language:** Captura uses your macOS language (English or Portuguese; other languages fall back to English). To change it, use the menu bar icon › **Language** › Automatic, Português or English. The app asks to restart and reopens in the new language. You can also pick it in System Settings › General › Language & Region › Applications.

## Editor

| Key | Tool |
|---|---|
| V | Select and move (double-click a text or callout to edit it) |
| C | Crop: drag the area, Enter applies, a single click goes back to the full image |
| A | Arrow (Shift: 45° angles) |
| R / E | Rectangle / Ellipse (Shift: proportional) |
| T | Text (Enter confirms, ⌥Enter adds a line, Esc cancels) |
| B | Callout: drag from the target to where the bubble goes |
| N | Step numbers 1, 2, 3… |
| H | Highlighter |
| X | Blur (pixelates sensitive data) |

With **any tool**, click an object to select it and drag to move it. Drag the **handles** to edit: the arrow ends (length and direction; Shift snaps to 45°), the corners of rectangles, ellipses, highlights and blurs, and the callout tip. Rectangles and ellipses are picked by their border, so you can draw on top of them. Arrow keys nudge the object (Shift = 10 pt).

Delete removes the selected annotation. Color and line width are in the toolbar and also apply to the selected annotation. The editor remembers the last color and width you used (Thick the first time).

⌘C copies the final image · ⌘S saves · ⇧⌘S exports PNG · ⌘Z / ⇧⌘Z undo and redo · ⌘0 zoom to fit · ⌘1 actual size · ⌘= / ⌘− zoom (or pinch on the trackpad).

## Library

Captures are stored in `~/Library/Application Support/Captura/Biblioteca/`, one folder per capture:

- `original.png`: the capture, never modified
- `annotations.json`: editable annotations
- `meta.json`: name, source app and window, and crop
- `rendered.png`: final result

In the library: search by name, app or date, double-click to reopen in the editor, drag a thumbnail to another app, or right-click to copy, rename, show in Finder or move to Trash.

## Automation

The app accepts commands through the distributed notification `app.captura.command`, with the object `region`, `window`, `full`, `library` or `open:/path/image.png`. The diagnostic log is at `~/Library/Application Support/Captura/captura.log`. To open with a different library folder (for demos, for example): `open -a Captura --args -libraryPath /path/to/folder`.

## Translations

Strings live in `Resources/<language>.lproj/Localizable.strings`. The keys are the Portuguese text; `en.lproj` holds the English translation. To add a language, copy `en.lproj`, translate the values and add the language code to `CFBundleLocalizations` in `build.sh`.

## Icon

`swift tools/make-icon.swift .` regenerates `Resources/AppIcon.icns`.

## Contributing

Suggestions and fixes are welcome: open an [issue](https://github.com/athossouza/Captura/issues) or send a pull request.

## License

[MIT](LICENSE). Use, copy, modify and distribute freely, including commercially, keeping the copyright notice.

---

*Captura is an independent project, not affiliated with TechSmith. Snagit is a registered trademark of TechSmith Corporation.*
