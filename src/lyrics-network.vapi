[CCode (cheader_filename = "lyrics-network.h", cname = "g4_lyrics_helper_start")]
public extern bool lyrics_helper_start ();
[CCode (cheader_filename = "lyrics-network.h", cname = "g4_lyrics_lookup")]
public extern string? lyrics_lookup (string title, string artist, string album, string isrc, int duration, bool native_script);
[CCode (cheader_filename = "lyrics-network.h", cname = "g4_provider_read")]
public extern string? provider_read (bool contact);
[CCode (cheader_filename = "lyrics-network.h", cname = "g4_provider_import")]
public extern string? provider_import (string path);
[CCode (cheader_filename = "lyrics-network.h", cname = "g4_provider_save")]
public extern bool provider_save (bool contact, string value);
[CCode (cheader_filename = "lyric-font.h", cname = "register_lyric_font")]
public extern string? register_lyric_font (string path);
[CCode (cheader_filename = "lyric-font.h", cname = "LYRIC_ONEST_PATH")]
public extern const string LYRIC_ONEST_PATH;
