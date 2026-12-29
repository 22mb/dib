<p align="right">
  <strong>English</strong> | <a href="README.ja.md">日本語</a>
</p>

<p align="center">
  <img src="icon/icon.png" width="128" alt="">
</p>

# dib

A menu bar app that automatically switches the macOS input microphone to match the app you are using. For example, you can keep your AirPods connected and use the built-in microphone only for voice input in Terminal.

<p align="center">
  <img src="images/menu.png" width="760" alt="dib menu showing MacBook Pro Microphone assigned to Terminal, AirPods Pro to FaceTime, and a USB mic to Voice Memos">
</p>

## Install

Runs on macOS 15 or later on an Apple silicon Mac. Install and start it with the following commands, after which it launches automatically at login.

```sh
brew install 22mb/tap/dib
brew services start dib
```

## Usage

Click the face icon in the menu bar, then select "Add App" to choose a running app and the microphone to use with it.

For apps without an assigned microphone, it uses a Bluetooth microphone if one is connected, or the built-in microphone otherwise. You can change this under "Default" in the menu.

Settings are saved to `~/.config/dib/apps.json`.

## License

[MIT](LICENSE)
