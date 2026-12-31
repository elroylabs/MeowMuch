# MeowMuch

A cat that lives in your MacBook's notch, and gets things done. Hover over the notch to open it.

- **Music:** album art, controls and seeking for whatever is playing, including YouTube Music in a browser
- **Stopwatch:** laps, and it keeps its time if the app restarts
- **Timer:** counts down beside the notch, then rings
- **Calendar:** today's and tomorrow's events from the Calendar app, with a button to join Zoom, Meet, Teams and Webex calls. An event appears beside the notch 5 minutes before it starts
- **To-dos:** a simple list, saved on this Mac
- **Files and AirDrop:** drag files onto the notch to keep them handy or to send them
- **Clipboard:** your last 20 copies. Off until you turn it on
- **Mirror:** a quick look at yourself before a call
- **AI assistant:** a progress bar while Claude, Gemini or ChatGPT works on a task, and a notice when it finishes or needs you
- **Charger:** plug in or unplug and the cat gets a little zap, while the notch shows the battery level
- **Low battery warning:** the notch lights up with a red outline every 5 seconds until you plug in. Off until you turn it on in Settings, where a slider sets the battery level it starts at
- **A cat:** it naps beside the notch, dances to music, runs with the stopwatch, and throws confetti when your assistant finishes. While a task runs it tells you how things are going, like "Meowch is cooking" and "Dinner is ready!". Click it in the open island to pet it, pick another in Settings (orange tabby, Siamese, calico, tuxedo, British Shorthair or Scottish Fold), or turn it off

Needs macOS 14 or later and an Apple Silicon Mac. On screens without a notch it draws a small pill instead.

## Install

1. Download [MeowMuch.dmg](https://github.com/elroylabs/MeowMuch/releases/latest/download/MeowMuch.dmg), open it, and drag MeowMuch to Applications.
2. Open MeowMuch. macOS will say it can't check the app, because it isn't registered with Apple. Click **Done**.
3. Open **System Settings → Privacy & Security**, scroll down, and click **Open Anyway** next to MeowMuch. You only need to do this once.

### Updates

Once a day MeowMuch asks GitHub whether there's a new version. If there is, a red dot appears on the gear, and Settings has a button that opens the download page. Drag the new version to Applications to replace the old one. macOS may ask about **Open Anyway**, the calendar and the camera again. That daily check is the only time MeowMuch goes online, and you can turn it off in Settings under **About**.

### Build it yourself

With Xcode installed:

```bash
./install.sh
```

This builds MeowMuch, puts it in your Applications folder, and opens it. If you're running MeowMuch from Xcode, stop it there first. Run the script again after changing the code.

To quit, open Settings with the gear in the island and click **Quit MeowMuch**, or use the menu bar icon.

To work on it, open `MeowMuch.xcodeproj` and press ⌘R.

## Using it

Swipe sideways with two fingers to switch tabs, or on the album art to skip songs. The gear opens Settings, where you can also change the color of the icons.

The notch disappears while a browser video is full screen, even if you pause it, and comes back when you leave full screen. Timers still ring, but you won't see the charger notice or low battery warning.

These shortcuts work in any app and can be changed in Settings:

| Shortcut | Action |
|---|---|
| ⌃⌥S | Start / pause the stopwatch |
| ⌃⌥L | Lap |
| ⌃⌥P | Play / pause music |
| ⌃⌥N | Next song |
| ⌃⌥B | Previous song |

The calendar, camera and clipboard need your permission, and MeowMuch asks the first time you use each one. Clipboard history stays in memory and is gone when MeowMuch quits, and nothing from the camera is recorded. The file tray only remembers where files are, so clearing it never deletes them.

### AI assistant

Pick Claude, Gemini or ChatGPT in Settings, then turn on **Show task progress**. It works with their coding tools, not with chats in a browser or chat app:

| Assistant | Works with | Hooks are added to |
|---|---|---|
| Claude | Claude Code | `~/.claude/settings.json` |
| Gemini | Antigravity and Gemini CLI | `~/.gemini/config/hooks.json` and `~/.gemini/settings.json` |
| ChatGPT | Codex | `~/.codex/hooks.json` |

The hooks send events to MeowMuch on this Mac only. Turning progress off, or switching assistant, removes them.

- **Codex** ignores new hooks until you approve them: type `/hooks` in Codex.
- **Antigravity** doesn't report when it's waiting for your permission, so MeowMuch can't show that.

## Making a release

Write what's new in `RELEASE_NOTES.md`, then run `./release.sh 1.1` with the new version number. It builds `dist/MeowMuch.dmg`. Commit and push, then run it again with `--publish` to put it on GitHub.

## Credits

Now-playing info comes from [mediaremote-adapter](https://github.com/ungive/mediaremote-adapter) (BSD 3-Clause), included in `Vendor/MediaRemoteAdapter`. It relies on a private macOS framework, so a macOS update could break the Music tab.

## License

MeowMuch is under the [MIT License](LICENSE). The code in `Vendor/MediaRemoteAdapter` has its own [BSD 3-Clause license](Vendor/MediaRemoteAdapter/LICENSE.txt).
