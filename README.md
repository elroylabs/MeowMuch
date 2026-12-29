# Island

A Dynamic Island for the MacBook notch. Hover over the notch to open it.

- **Music:** album art, controls and seeking for whatever is playing, including YouTube Music in a browser
- **Stopwatch:** laps, and it keeps its time if the app restarts
- **Claude Code:** a progress bar while a task runs, and a notice when it finishes or needs you
- **A cat:** it naps beside the notch, dances to music, runs with the stopwatch, and throws confetti when Claude finishes. Click it in the open island to pet it, or turn it off in Settings

Needs macOS 14 or later, an Apple Silicon Mac, and Xcode to build. On screens without a notch it draws a small pill instead.

## Install

```bash
./install.sh
```

This builds Island, puts it in your Applications folder, and opens it. If you're running Island from Xcode, stop it there first. Run the script again after changing the code.

To work on it, open `Island.xcodeproj` and press ⌘R.

## Using it

Swipe sideways with two fingers to switch tabs, or on the album art to skip songs. The gear opens Settings.

These shortcuts work in any app and can be changed in Settings:

| Shortcut | Action |
|---|---|
| ⌃⌥S | Start / pause the stopwatch |
| ⌃⌥L | Lap |
| ⌃⌥P | Play / pause music |
| ⌃⌥N | Next song |
| ⌃⌥B | Previous song |

To see Claude Code tasks, turn on **Show task progress** in Settings. It adds hooks to `~/.claude/settings.json` that send events to Island on this Mac only. Turning it off removes them.

## Credits

Now-playing info comes from [mediaremote-adapter](https://github.com/ungive/mediaremote-adapter) (BSD 3-Clause), included in `Vendor/MediaRemoteAdapter`. It relies on a private macOS framework, so a macOS update could break the Music tab.

## License

Island is under the [MIT License](LICENSE). The code in `Vendor/MediaRemoteAdapter` has its own [BSD 3-Clause license](Vendor/MediaRemoteAdapter/LICENSE.txt).
