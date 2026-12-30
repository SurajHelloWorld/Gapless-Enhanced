# Lyrics and privacy

For local lyrics, place a matching file beside the song, such as `Song.lrc` next to `Song.flac`. The player also reads embedded lyrics and caches matches in `~/.cache/g4music/lyrics/`.

## Timing and language

- The panel shows the provider and timing level. Word highlighting requires word timestamps. Line timing and plain text are fallbacks.
- With word highlighting enabled, cached lines stay visible while the player looks for a word-timed version.
- Enable **Prefer native script** to check LRCLIB for timed Indic or Urdu lyrics first. This can favor native text with line timing over romanized text with word timing.
- Choose Onest, an installed font, or a local TTF or OTF in **Preferences → Lyrics appearance**. Keep imported files in place.

## Online lookup

The Linux player blocks direct internet sockets with seccomp. A separate worker can query LRC.RED, Better Lyrics, QQ Music, NetEase, KuGou, LRCLIB and lyrics.ovh over HTTPS. Queries can include title, artist, album, duration or recording ID. Audio and artwork stay local.

Closing the panel prevents new lookups. A request already in progress may finish. Restoring an open panel can start a lookup even when paused.

No credentials are required to get started. Under **Preferences → Lyrics providers**, you can add a contact email for LRC.RED or a Better Lyrics key for uncached results. Each goes only to its provider. Click **Save**, then refresh the panel.

Credentials are stored unencrypted in owner-only files under `~/.config/g4music/providers/` by default. Choose **Clear → Save** to remove them.
