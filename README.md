# Gapless-Enhanced

A GTK4 music player for local libraries, based on [G4Music](https://gitlab.gnome.org/neithern/g4music). Play albums gaplessly, see the bitrate and audio format under the cover, and follow synchronized lyrics as you listen.

**[Download for Fedora 45 · x86_64 · R15](https://github.com/SurajHelloWorld/Gapless-Enhanced/raw/main/pkgs/fedora/45/gapless-enhanced-4.6.2-15.fc45.x86_64.rpm)** · [Checksums](pkgs/fedora/45/SHA256SUMS) · [Source RPM](pkgs/fedora/45/gapless-enhanced-4.6.2-15.fc45.src.rpm)

## Install or upgrade

Quit the player with **Ctrl+Q**, then run this from your downloads folder.

```sh
sudo dnf install ./gapless-enhanced-4.6.2-15.fc45.x86_64.rpm
```

The RPM is unsigned. It shares the original player's settings and cannot be installed alongside G4Music or Gapless.

## Lyrics

Open **Lyrics** to follow the current word or line. Click a timed word or line to jump to it. Choose a font and weight in **Preferences → Lyrics appearance**.

Playback and artwork stay local. Opening the lyrics panel can send track metadata to lyrics providers. Keep it closed to avoid new lookups.

[Lyrics and privacy](docs/lyrics.md) · [Build from source](docs/build.md) · [Windows edition](platforms/windows/) · [Credits](NOTICE.md) · [GPL-3.0-or-later](COPYING)
