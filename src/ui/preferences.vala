namespace G4 {
    namespace BlurMode {
        public const uint NEVER = 0;
        public const uint ALWAYS = 1;
        public const uint ART_ONLY = 2;
    }

    [GtkTemplate (ui = "/com/github/neithern/g4music/gtk/preferences.ui")]
    public class PreferencesWindow : Adw.PreferencesWindow {
        [GtkChild]
        unowned Adw.PreferencesPage preferences_page;
        [GtkChild]
        unowned Adw.ComboRow blur_row;
        [GtkChild]
        unowned Gtk.Switch compact_btn;
        [GtkChild]
        unowned Gtk.Switch grid_btn;
        [GtkChild]
        unowned Gtk.Switch single_btn;
        [GtkChild]
        unowned Gtk.Button music_dir_btn;
        [GtkChild]
        unowned Gtk.Switch monitor_btn;
        [GtkChild]
        unowned Gtk.Switch playbkgnd_btn;
        [GtkChild]
        unowned Gtk.Switch rotate_btn;
        [GtkChild]
        unowned Gtk.Switch gapless_btn;
        [GtkChild]
        unowned Adw.ComboRow replaygain_row;
        [GtkChild]
        unowned Adw.ComboRow audiosink_row;
        [GtkChild]
        unowned Adw.ExpanderRow peak_row;
        [GtkChild]
        unowned Gtk.Entry peak_entry;

        private GenericArray<Gst.ElementFactory> _audio_sinks = new GenericArray<Gst.ElementFactory> (8);

        public PreferencesWindow (Application app) {
            var settings = app.settings;
            add_lyrics_settings (settings);

            blur_row.model = new Gtk.StringList ({_("Never"), _("Always"), _("Art Only")});
            settings.bind ("blur-mode", blur_row, "selected", SettingsBindFlags.DEFAULT);

            settings.bind ("compact-playlist", compact_btn, "active", SettingsBindFlags.DEFAULT);
            settings.bind ("grid-mode", grid_btn, "active", SettingsBindFlags.DEFAULT);
            settings.bind ("single-click-activate", single_btn, "active", SettingsBindFlags.DEFAULT);

            music_dir_btn.label = get_display_name (app.music_folder);
            music_dir_btn.clicked.connect (() => {
                pick_music_folder (app, this, (dir) => {
                    music_dir_btn.label = get_display_name (app.music_folder);
                });
            });

            settings.bind ("monitor-changes", monitor_btn, "active", SettingsBindFlags.DEFAULT);


            settings.bind ("play-background", playbkgnd_btn, "active", SettingsBindFlags.DEFAULT);

            settings.bind ("rotate-cover", rotate_btn, "active", SettingsBindFlags.DEFAULT);

            replaygain_row.model = new Gtk.StringList ({_("Never"), _("Track"), _("Album")});
            settings.bind ("replay-gain", replaygain_row, "selected", SettingsBindFlags.DEFAULT);

            settings.bind ("gapless-playback", gapless_btn, "active", SettingsBindFlags.DEFAULT);

            settings.bind ("show-peak", peak_row, "enable_expansion", SettingsBindFlags.DEFAULT);
            settings.bind ("peak-characters", peak_entry, "text", SettingsBindFlags.DEFAULT);

            GstPlayer.get_audio_sinks (_audio_sinks);
            var sink_names = new string[_audio_sinks.length];
            for (var i = 0; i < _audio_sinks.length; i++)
                sink_names[i] = get_audio_sink_name (_audio_sinks[i]);
            audiosink_row.model = new Gtk.StringList (sink_names);
            this.bind_property ("audio_sink", audiosink_row, "selected", BindingFlags.SYNC_CREATE | BindingFlags.BIDIRECTIONAL);
        }

        private void add_lyrics_settings (GLib.Settings settings) {
            var group = new Adw.PreferencesGroup ();
            group.title = _("Lyrics providers");
            group.description = _("Free access is enabled for Better Lyrics cached results, QQ Music, NetEase, KuGou, LRCLIB and lyrics.ovh. Optional details are saved in private, unencrypted files on this device.");
            preferences_page.add (group);
            var words = new Adw.SwitchRow ();
            words.title = _("Word-by-word highlighting");
            settings.bind ("lyric-words",words,"active",SettingsBindFlags.DEFAULT);
            group.add (words);
            var native_row = new Adw.SwitchRow ();
            native_row.title = _("Prefer native script");
            native_row.subtitle = _("Check LRCLIB for timed Indic or Urdu lyrics before romanized word timing.");
            settings.bind ("lyric-native",native_row,"active",SettingsBindFlags.DEFAULT);
            group.add (native_row);
            var typography = new Adw.PreferencesGroup ();
            typography.title = _("Lyrics appearance");
            typography.description = _("Automatic font order is Onest, Switzer, Inter, then Manrope. Onest is included.");
            preferences_page.add (typography);
            var weight = new Adw.ComboRow ();
            weight.title = _("Lyrics weight");
            weight.model = new Gtk.StringList ({ _("Bold (700)"), _("ExtraBold (800)") });
            settings.bind ("lyric-weight", weight, "selected", SettingsBindFlags.DEFAULT);
            typography.add (weight);
            var fontrow = new Adw.ActionRow ();
            fontrow.title = _("Lyrics font");
            var automatic = ((!)settings.get_default_value ("lyric-font")).dup_string ();
            var initial = settings.get_string ("lyric-font");
            fontrow.subtitle = initial == automatic ? _("Automatic") : initial;
            var picker = new Gtk.FontDialogButton (new Gtk.FontDialog ());
            picker.level = Gtk.FontLevel.FAMILY;
            picker.valign = Gtk.Align.CENTER;
            picker.font_desc = Pango.FontDescription.from_string (initial.split (",")[0]);
            bool resetting = false;
            picker.notify["font-desc"].connect (() => {
                if (resetting) return;
                var name = picker.font_desc?.get_family ();
                if (name == null) return;
                settings.set_string ("lyric-font-path","");
                settings.set_string ("lyric-font", (!)name);
                fontrow.subtitle = (!)name;
            });
            fontrow.add_suffix (picker);
            var loadfont = new Gtk.Button.from_icon_name ("document-open-symbolic");
            loadfont.valign = Gtk.Align.CENTER;
            loadfont.tooltip_text = _("Use a local TTF or OTF font");
            loadfont.clicked.connect (() => {
                var file = new Gtk.FileDialog ();
                file.open.begin (this,null,(o,r) => {
                    try {
                        var path = file.open.end (r).get_path ();
                        var name = register_lyric_font (path ?? "");
                        if (name == null) { fontrow.subtitle = _("Choose a valid local TTF or OTF file."); return; }
                        get_pango_context ().get_font_map ()?.changed ();
                        settings.set_string ("lyric-font", (!)name);
                        settings.set_string ("lyric-font-path", (!)path);
                        resetting = true;
                        var desc = new Pango.FontDescription ();
                        desc.set_family ((!)name);
                        picker.font_desc = desc;
                        resetting = false;
                        fontrow.subtitle = (!)name;
                    } catch (Error e) {}
                });
            });
            fontrow.add_suffix (loadfont);
            var font_reset = new Gtk.Button.from_icon_name ("edit-undo-symbolic");
            font_reset.valign = Gtk.Align.CENTER;
            font_reset.tooltip_text = _("Restore automatic lyrics font");
            font_reset.clicked.connect (() => {
                resetting = true;
                settings.reset ("lyric-font-path");
                settings.reset ("lyric-font");
                picker.font_desc = Pango.FontDescription.from_string (automatic.split (",")[0]);
                fontrow.subtitle = _("Automatic");
                resetting = false;
            });
            fontrow.add_suffix (font_reset);
            typography.add (fontrow);
            var key = new Adw.PasswordEntryRow ();
            key.title = _("Better Lyrics API key");
            key.text = provider_read (false) ?? "";
            group.add (key);
            var email = new Adw.EntryRow ();
            email.title = _("LRC.RED contact email (optional)");
            email.text = provider_read (true) ?? "";
            group.add (email);
            var note = new Adw.ActionRow ();
            note.title = _("Provider access");
            note.subtitle = _("LRC.RED is checked first. An optional contact email is sent only to LRC.RED.");
            group.add (note);
            var buttons = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 8);
            buttons.margin_top = 10;
            buttons.margin_bottom = 10;
            buttons.margin_start = 12;
            buttons.margin_end = 12;
            var load = new Gtk.Button.with_label (_("Import key…"));
            var reset = new Gtk.Button.with_label (_("Clear"));
            var save = new Gtk.Button.with_label (_("Save"));
            save.add_css_class ("suggested-action");
            buttons.append (load);
            buttons.append (reset);
            var space = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 0);
            space.hexpand = true;
            buttons.append (space);
            buttons.append (save);
            group.add (buttons);
            load.clicked.connect (() => {
                var chooser = new Gtk.FileChooserNative (_("Choose a single-line API key file"), this, Gtk.FileChooserAction.OPEN, _("Import"), _("Cancel"));
                chooser.response.connect ((id) => {
                    if (id == Gtk.ResponseType.ACCEPT) {
                        var path = chooser.get_file ()?.get_path ();
                        string? value = path == null ? null : provider_import ((!)path);
                        if (value != null) {
                            key.text = (!)value;
                            note.subtitle = _("Key imported. Select Save to apply it.");
                        } else note.subtitle = _("Select a local text file containing only one API key.");
                    }
                    chooser.destroy ();
                });
                chooser.show ();
            });
            reset.clicked.connect (() => {
                key.text = "";
                email.text = "";
                note.subtitle = _("Select Save to remove both saved values.");
            });
            save.clicked.connect (() => {
                var token = key.text.strip ();
                var address = email.text.strip ();
                if (!provider_save (true, address)) {
                    note.subtitle = _("Check the email address and configuration folder permissions.");
                    return;
                }
                if (!provider_save (false, token)) {
                    note.subtitle = _("Email setting saved. Check the key for spaces or invalid characters.");
                    return;
                }
                note.subtitle = _("Saved. Refresh the current lyrics or play another track to use these settings.");
            });
        }

        public uint audio_sink {
            get {
                var app = (Application) GLib.Application.get_default ();
                var sink_name = app.player.audio_sink;
                for (int i = 0; i < _audio_sinks.length; i++) {
                    if (sink_name == _audio_sinks[i].name)
                        return i;
                }
                return _audio_sinks.length > 0 ? 0 : -1;
            }
            set {
                if (value < _audio_sinks.length) {
                    var app = (Application) GLib.Application.get_default ();
                    app.player.audio_sink = _audio_sinks[value].name;
                }
            }
        }
    }

    public string get_audio_sink_name (Gst.ElementFactory factory) {
        var name = factory.get_metadata ("long-name") ?? factory.name;
        name = name.replace ("Audio sink", "")
                    .replace ("Audio Sink", "")
                    .replace ("sink", "")
                    .replace ("(", "").replace (")", "");
        return name.strip ();
    }

    public delegate void FolderPicked (File dir);

    public void pick_music_folder (Application app, Gtk.Window? parent, FolderPicked picked) {
        var music_dir = File.new_for_uri (app.music_folder);
        show_select_folder_dialog.begin (parent, music_dir, (obj, res) => {
            var dir = show_select_folder_dialog.end (res);
            if (dir != null && is_local_music_file ((!)dir)) {
                var uri = ((!)dir).get_uri ();
                if (app.music_folder != uri)
                    app.music_folder = uri;
                picked ((!)dir);
            }
        });
    }
}
