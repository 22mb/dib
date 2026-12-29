<p align="right">
  <strong>English</strong> | <a href="README.ja.md">日本語</a>
</p>

<p align="center">
  <img src="icon/icon.png" width="128" alt="">
</p>

# dib

`dib` is a menu bar app that automatically switches the macOS input microphone to match the frontmost app.

When you connect AirPods, macOS switches the input microphone to the AirPods mic. With `dib`, you can assign a specific microphone to each app, such as using the built-in mic for voice input in Terminal and the AirPods mic for everything else. Because `dib` does not record audio itself, it does not ask for microphone permission.

<p align="center">
  <img src="images/menu.png" width="760" alt="dib menu showing MacBook Pro Microphone assigned to Terminal, AirPods Pro to FaceTime, and a USB mic to Voice Memos">
</p>

## Requirements

- Apple silicon Mac, macOS 15 or later (tested only on macOS 27)
- Supports Japanese and English, using whichever appears first in your Mac's preferred languages list (defaults to English if neither is present)
- Not signed or notarized with an Apple Developer ID

## Installation

Run the following commands. Running `brew services start` starts `dib` immediately and configures it to launch automatically at login.

```sh
brew install 22mb/tap/dib
brew services start dib
```

## Usage

When `dib` starts, a face icon appears in the menu bar. There is no settings window; all configuration is done through this icon's menu.

### Reading the Menu

- The top line shows the current microphone and the app determining it. Selecting this line opens the Input tab of Sound in System Settings.
- If the microphone could not be switched or the config file could not be loaded, the top line shows the reason.
- A checkmark appears next to whichever entry under "Default" or "Microphone by App" is determining the current microphone.

### Configuring Microphones

- **Default**: Choose the microphone to use for apps without a specific setting. If unchanged, it uses a connected Bluetooth microphone if available, or the built-in microphone otherwise. If neither is available, it uses one of the other connected microphones.
- **Add App**: Choose a running app and the microphone to use with it. The app does not need to be in the foreground.
- **Microphone by App**: Lists apps with assigned microphones, allowing you to change their microphone. Selecting "Reset to Default" removes that app's setting.

If the selected microphone is disconnected, `dib` falls back to the most recently selected connected microphone for that app, or to the "Default" microphone if none is available. In this case, the menu indicates that the selected microphone is not connected.

## How Switching Works

`dib` switches the microphone when an app becomes the frontmost app, before recording starts. This is because switching to another microphone after recording starts on the AirPods microphone delays the start of voice input.

### Which App's Settings Are Used

Depending on the situation, `dib` uses the settings of the following app.

| Situation | Whose settings are used |
| --- | --- |
| When not recording | The frontmost app |
| When a background app starts recording | The app that started recording (not the frontmost app) |
| When what is recording does not appear in the Dock, such as a menu bar app or a background process with no window | The app that was frontmost when recording started |
| After recording starts (until it ends) | The app that started recording (even if the frontmost app changes or another app starts recording) |
| FaceTime and phone calls | FaceTime (switching during an actual call has not been tested yet) |

While an app that keeps using the microphone (such as a noise-cancellation app) is running, `dib` considers it to be continuously recording, so changing the frontmost app will not switch the microphone. The name of the app considered to be recording appears on the first line of the menu followed by "(Recording)".

### When the Microphone Is Changed by Other Actions or Apps

Even if you change the input microphone in System Settings or elsewhere while `dib` is running, `dib` switches it back to the configured microphone. If you want to choose it yourself instead of letting `dib` handle it, quit `dib`.

If you use `dib` at the same time as another app that locks the input microphone, they will switch the microphone back and forth against each other. If this happens 5 times in a row, `dib` stops switching it back and indicates this on the first line of the menu.

## Limitations and Notes

- macOS has a single system-wide input microphone, so two apps cannot use different microphones at the same time.
- `dib` does not change the audio output device, such as speakers or headphones.
- To identify apps where a helper process records audio, such as Chrome or Safari, `dib` uses the undocumented macOS function `responsibility_get_pid_responsible_for_pid`. If this function is removed in the future, recordings from such apps will be treated as recordings from the frontmost app.

## Configuration File and Logs

Settings are saved in `~/.config/dib/apps.json`. It is a JSON file mapping each app's bundle ID to an array of microphone UIDs in priority order. The `default` key represents the "Default" setting in the menu. Below is an example configuration that uses the built-in microphone in Terminal.

```json
{
  "com.apple.Terminal": ["BuiltInMicrophoneDevice"]
}
```

- Running `dib` in a terminal prints the list of connected microphones (`*` marks the current microphone) and the per-app settings.
- Microphone switch history is logged to `$(brew --prefix)/var/log/dib.log`. The log also includes the name of the app at each switch.

## Quitting, Restarting, Updating, and Uninstalling

- **Quit**: Select "Quit dib" from the menu, or hold ⌘ and drag the icon out of the menu bar.
- **Restart after quitting**: Run `brew services restart dib` (`brew services start dib` will not start it).

To update, run the following commands:

```sh
brew upgrade dib
brew services restart dib
```

To uninstall, run the following commands. The configuration file `~/.config/dib/apps.json` will remain.

```sh
brew services stop dib
brew uninstall dib
```

## Development

Requires Swift 6.2 or later (Xcode or Command Line Tools). `scripts/test.sh` runs the tests, and `scripts/bundle.sh` builds `dist/dib.app`.

```sh
sh scripts/test.sh
sh scripts/bundle.sh
```

## Name Origin and License

The name `dib` comes from the English word "dibs", used to claim something first, like a seat.

Licensed under the MIT License. See [LICENSE](LICENSE) for the full text.
