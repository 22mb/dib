<p align="right">
  <a href="README.md">English</a> | <strong>日本語</strong>
</p>

<p align="center">
  <img src="icon/icon.png" width="128" alt="">
</p>

# dib

手前にあるアプリに合わせて、macOS の入力マイクを自動で切り替えるメニューバーのアプリです。たとえば AirPods をつないだまま、ターミナルでの音声入力にだけ内蔵マイクを使えます。

<p align="center">
  <img src="images/menu.ja.png" width="760" alt="dib のメニュー。ターミナルには MacBook Pro のマイク、FaceTime には AirPods Pro、ボイスメモには USB マイクが割り当てられている">
</p>

## インストール

Apple シリコンの Mac の macOS 15 以降で動きます。次のコマンドでインストールして起動でき、以後はログイン時に自動で起動します。

```sh
brew install 22mb/tap/dib
brew services start dib
```

## 使い方

メニューバーの顔のアイコンを押し、「アプリを追加」から起動中のアプリと使うマイクを選びます。

一方、マイクを決めていないアプリでは、Bluetooth のマイクがつながっていればそれを、なければ内蔵マイクを使います。メニューの「デフォルト」で変えられます。

設定は `~/.config/dib/apps.json` に保存されます。

## ライセンス

[MIT](LICENSE)
