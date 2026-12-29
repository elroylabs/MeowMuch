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
- **Claude Code:** a progress bar while a task runs, and a notice when it finishes or needs you
- **A cat:** it naps beside the notch, dances to music, runs with the stopwatch, and throws confetti when Claude finishes. Click it in the open island to pet it, or turn it off in Settings

Needs macOS 14 or later, an Apple Silicon Mac, and Xcode to build. On screens without a notch it draws a small pill instead.

## Install

```bash
./install.sh
```

This builds MeowMuch, puts it in your Applications folder, and opens it. If you're running MeowMuch from Xcode, stop it there first. Run the script again after changing the code.

To work on it, open `MeowMuch.xcodeproj` and press ⌘R.

## Using it

Swipe sideways with two fingers to switch tabs, or on the album art to skip songs. The gear opens Settings, where you can also change the color of the icons.

These shortcuts work in any app and can be changed in Settings:

| Shortcut | Action |
|---|---|
| ⌃⌥S | Start / pause the stopwatch |
| ⌃⌥L | Lap |
| ⌃⌥P | Play / pause music |
| ⌃⌥N | Next song |
| ⌃⌥B | Previous song |

The calendar, camera and clipboard need your permission, and MeowMuch asks the first time you use each one. Clipboard history stays in memory and is gone when MeowMuch quits, and nothing from the camera is recorded. The file tray only remembers where files are, so clearing it never deletes them.

To see Claude Code tasks, turn on **Show task progress** in Settings. It adds hooks to `~/.claude/settings.json` that send events to MeowMuch on this Mac only. Turning it off removes them.

## Credits

Now-playing info comes from [mediaremote-adapter](https://github.com/ungive/mediaremote-adapter) (BSD 3-Clause), included in `Vendor/MediaRemoteAdapter`. It relies on a private macOS framework, so a macOS update could break the Music tab.

## License

MeowMuch is under the [MIT License](LICENSE). The code in `Vendor/MediaRemoteAdapter` has its own [BSD 3-Clause license](Vendor/MediaRemoteAdapter/LICENSE.txt).
