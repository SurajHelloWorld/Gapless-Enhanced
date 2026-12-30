namespace G4 {
    public class LyricsPanel : Gtk.Box {
        private Application app;
        private Gtk.ScrolledWindow scroller;
        private Gtk.Box content;
        private Gtk.Label status;
        private Gtk.Label detail;
        private Gtk.Label source_label;
        private Gtk.DrawingArea wave;
        private uint wave_tick = 0;
        private string track_title = "";
        private string track_artist = "";
        private string track_album = "";
        private int64 track_modified = 0;
        private bool retried = false;
        private uint retry_timer = 0;
        private Gtk.Image state_icon;
        private Gtk.Button follow_button;
        private Gtk.Stack pages;
        private Gtk.Box message_box;
        private Gtk.Box footer;
        private bool drawer_open = false;
        private bool following = true;
        private int64 scroll_started = 0;
        private double velocity = 0;
        private double stiffness = 95;
        private double damping = 17.5;
        private bool seeking = false;
        private bool native_script;
        private bool word_mode = true;
        private string family;
        private string? last_text;
        private string last_source = "";
        public signal void close_requested ();
        private uint duration_retry = 0;
        private int duration_tries = 0;
        private Gtk.Button retry;
        private GenericArray<Gtk.Button> rows = new GenericArray<Gtk.Button> ();
        private LyricsDocument? doc;
        private Music? music;
        private string uri = "";
        private int duration_sec = 0;
        private uint generation = 0;
        private bool attempted = false;
        private bool busy = false;
        private bool force_refresh = false;
        private int active = -2;
        private uint karaoke_tick = 0;
        private int64 last_frame_ms = -1;
        private int64 anchor_ms = 0;
        private int64 anchor_clock = 0;
        private uint scroll_tick = 0;
        private uint scroll_idle = 0;
        private int follow_word = -1;
        private double scroll_target = 0;
        private string embedded = "";
        public LyricsPanel (Application app) {
            Object (orientation: Gtk.Orientation.VERTICAL, spacing: 8, vexpand: true, hexpand: true);
            this.app = app;
            native_script = app.settings.get_boolean ("lyric-native");
            word_mode = app.settings.get_boolean ("lyric-words");
            family = app.settings.get_string ("lyric-font");
            var bundled = register_lyric_font (LYRIC_ONEST_PATH);
            var custom = register_lyric_font (app.settings.get_string ("lyric-font-path"));
            if (bundled != null || custom != null)
                get_pango_context ().get_font_map ().changed ();
            app.settings.changed.connect ((key) => {
                if (key == "lyric-native") {
                    native_script = app.settings.get_boolean (key);
                    generation++; cancel_retry (); attempted = retried = false;
                    clear (); if (drawer_open) reload (); return;
                }
                if (key != "lyric-font" && key != "lyric-words" && key != "lyric-font-path" && key != "lyric-weight") return;
                word_mode = app.settings.get_boolean ("lyric-words");
                family = app.settings.get_string ("lyric-font");
                if (last_text != null) render ((!)last_text,last_source);
                if (key == "lyric-words" && word_mode && drawer_open && !busy && doc != null && ((!)doc).quality < 3) {
                    attempted = false;
                    reload ();
                }
            });
            add_css_class ("lyrics-panel");
            hexpand = false;
            var header = new Gtk.HeaderBar ();
            header.add_css_class ("flat");
            header.add_css_class ("lyrics-header");
            header.show_title_buttons = true;
            header.title_widget = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 0);
            // Center on the full drawer, independent of the title buttons and retry state.
            var bar = new Gtk.Overlay ();
            bar.child = header;
            var heading = new Gtk.Label (_("Lyrics"));
            heading.add_css_class ("lyrics-heading");
            heading.can_target = false;
            heading.xalign = 0.5f;
            heading.yalign = 0.5f;
            heading.ellipsize = Pango.EllipsizeMode.END;
            heading.halign = Gtk.Align.CENTER;
            heading.valign = Gtk.Align.CENTER;
            heading.max_width_chars = 10;
            bar.add_overlay (heading);
            var rule = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 0);
            rule.add_css_class ("lyrics-header-rule");
            rule.valign = Gtk.Align.END;
            rule.can_target = false;
            bar.add_overlay (rule);
            var close = new Gtk.Button.from_icon_name ("sidebar-show-right-symbolic");
            close.tooltip_text = _("Hide lyrics panel");
            close.clicked.connect (() => close_requested ());
            header.pack_start (close);
            retry = new Gtk.Button.from_icon_name ("view-refresh-symbolic");
            retry.tooltip_text = _("Retry lyrics lookup");
            retry.visible = false;
            retry.add_css_class ("flat");
            retry.clicked.connect (() => { if (busy) return; attempted = false; force_refresh = true; duration_tries = 0; reload (); });
            header.pack_start (retry);
            append (bar);
            pages = new Gtk.Stack ();
            pages.transition_type = Gtk.StackTransitionType.CROSSFADE;
            pages.transition_duration = 200;
            pages.vexpand = true;
            pages.hhomogeneous = false;
            pages.vhomogeneous = false;
            message_box = new Gtk.Box (Gtk.Orientation.VERTICAL, 12);
            message_box.valign = Gtk.Align.CENTER;
            message_box.halign = Gtk.Align.FILL;
            message_box.margin_start = 30;
            message_box.margin_end = 30;
            wave = new Gtk.DrawingArea ();
            wave.set_size_request (64, 36);
            wave.halign = Gtk.Align.CENTER;
            wave.visible = false;
            wave.set_draw_func ((area, cr, width, height) => {
                var color = area.get_color ();
                double phase = wave_tick == 0 ? 0 : get_monotonic_time () / 175000.0;
                cr.set_line_cap (Cairo.LineCap.ROUND);
                cr.set_line_width (4);
                for (int i = -3; i <= 3; i++) {
                    double pulse = 0.5 + 0.5 * Math.cos (phase - i * 0.82);
                    double radius = 2 + (12 - 2 * i.abs ()) * pulse;
                    cr.set_source_rgba (color.red, color.green, color.blue, 0.38 + pulse * 0.56);
                    cr.move_to (width / 2 + i * 8, height / 2 - radius);
                    cr.rel_line_to (0, radius * 2);
                    cr.stroke ();
                }
            });
            state_icon = new Gtk.Image.from_icon_name ("media-view-subtitles-symbolic");
            state_icon.pixel_size = 36;
            state_icon.add_css_class ("lyric-state-icon");
            state_icon.halign = Gtk.Align.CENTER;
            status = new Gtk.Label (_("No track playing"));
            status.wrap = true;
            status.max_width_chars = 26;
            status.justify = Gtk.Justification.CENTER;
            status.add_css_class ("lyric-state-title");
            detail = new Gtk.Label (_("Play a song to see its lyrics."));
            detail.wrap = true;
            detail.max_width_chars = 28;
            detail.justify = Gtk.Justification.CENTER;
            detail.add_css_class ("dim-label");
            detail.add_css_class ("lyric-state-detail");
            message_box.append (wave);
            message_box.append (state_icon);
            message_box.append (status);
            message_box.append (detail);
            pages.add_named (message_box, "message");

            scroller = new Gtk.ScrolledWindow ();
            scroller.vexpand = true;
            scroller.hscrollbar_policy = Gtk.PolicyType.NEVER;
            scroller.vscrollbar_policy = Gtk.PolicyType.AUTOMATIC;
            scroller.overlay_scrolling = true;
            scroller.set_min_content_height (170);
            scroller.set_max_content_width (360);
            scroller.propagate_natural_width = false;
            content = new Gtk.Box (Gtk.Orientation.VERTICAL, 4);
            content.margin_start = 19;
            content.margin_end = 19;
            content.margin_top = 12;
            content.margin_bottom = 20;
            scroller.child = content;
            pages.add_named (scroller, "lines");
            pages.visible_child_name = "message";
            append (pages);

            footer = new Gtk.Box (Gtk.Orientation.VERTICAL, 4);
            footer.margin_start = 24;
            footer.margin_end = 16;
            footer.margin_bottom = 12;
            source_label = new Gtk.Label ("");
            source_label.xalign = 0;
            source_label.hexpand = true;
            source_label.wrap = true;
            source_label.add_css_class ("caption");
            source_label.add_css_class ("lyric-source");
            follow_button = new Gtk.Button.with_label (_("Follow lyrics"));
            follow_button.add_css_class ("pill");
            follow_button.add_css_class ("flat");
            follow_button.tooltip_text = _("Return to the current lyric");
            follow_button.visible = false;
            follow_button.clicked.connect (() => {
                following = true;
                follow_button.visible = false;
                scroll_to_active ();
            });
            footer.append (source_label);
            footer.append (follow_button);
            footer.visible = false;
            append (footer);

            var scroll = new Gtk.EventControllerScroll (Gtk.EventControllerScrollFlags.VERTICAL | Gtk.EventControllerScrollFlags.KINETIC);
            scroll.propagation_phase = Gtk.PropagationPhase.CAPTURE;
            scroll.scroll.connect ((dx,dy) => {
                if (doc != null && ((!)doc).synced && dy != 0) {
                    following = false;
                    follow_button.visible = true;
                    stop_scroll ();
                }
                return false;
            });
            scroller.add_controller (scroll);
            var drag = new Gtk.GestureDrag ();
            drag.propagation_phase = Gtk.PropagationPhase.CAPTURE;
            drag.drag_update.connect ((dx,dy) => {
                if (Math.fabs (dy)>4 && doc != null && ((!)doc).synced) {
                    following = false;
                    follow_button.visible = true;
                    stop_scroll ();
                }
            });
            scroller.add_controller (drag);
            scroller.vadjustment.changed.connect (update_scroll_margins);
            app.player.position_updated.connect ((pos) => {
                if (drawer_open && pos != Gst.CLOCK_TIME_NONE && app.player.is_current_stream (uri))
                    update_position ((int64)(pos / Gst.MSECOND));
            });
            app.player.state_changed.connect (() => {
                if (app.player.playing) { start_karaoke_tick (); if (following) scroll_to_active (); }
                else { stop_karaoke_tick (); stop_scroll (); }
            });
            app.player.duration_changed.connect ((d) => {
                refresh_duration ();
                if (drawer_open && !attempted && duration_sec > 0)
                    reload ();
            });
            app.player.tag_parsed.connect ((u,tags) => {
                if (strcmp (u, uri) == 0 && app.player.is_current_stream (uri) && tags != null) {
                    string? value;
                    if (((!)tags).get_string (Gst.Tags.LYRICS, out value) && value != null && ((!)value).length <= 524288) {
                        embedded = (!)value;
                        if (drawer_open && doc == null) reload ();
                    }
                }
            });
        }

        public void set_track (Music? track) {
            string new_uri = track?.uri ?? "";
            // Startup supplies a placeholder and later mutates or replaces it.
            // Compare saved values, not references to the mutable Music object.
            bool same_file = new_uri == uri;
            music = track;
            if (same_file && track_title == (track?.title ?? "") &&
                track_artist == (track?.artist ?? "") && track_album == (track?.album ?? "") &&
                track_modified == (track?.modified_time ?? 0)) return;
            track_title = track?.title ?? "";
            track_artist = track?.artist ?? "";
            track_album = track?.album ?? "";
            track_modified = track?.modified_time ?? 0;
            cancel_retry ();
            retried = false;
            uri = new_uri;
            if (!same_file) duration_sec = 0;
            duration_tries = 0;
            cancel_duration_retry ();
            refresh_duration ();
            embedded = "";
            attempted = false;
            force_refresh = false;
            generation++;
            clear ();
            show_message (_("No track playing"), _("Play a song to see its lyrics."));
            if (drawer_open) reload ();
        }

        public void opened () {
            set_track (app.current_music);
            drawer_open = true;
            duration_tries = 0;
            if (!busy && doc == null) attempted = false;
            refresh_duration ();
            if (doc == null) reload ();
            var pos = app.player.position;
            if (pos != Gst.CLOCK_TIME_NONE && app.player.is_current_stream (uri))
                update_position ((int64)(pos / Gst.MSECOND));
            if (following) scroll_to_active ();
            start_karaoke_tick ();
        }

        public void closed () {
            drawer_open = false;
            cancel_retry ();
            set_loading (false);
            cancel_duration_retry ();
            stop_scroll ();
            stop_karaoke_tick ();
        }

        private void refresh_duration () {
            if (uri == "") return;
            var d = app.player.duration_for_uri (uri);
            if (d != Gst.CLOCK_TIME_NONE && d > 0 && d <= 86400 * Gst.SECOND)
                duration_sec = (int)((d + Gst.SECOND / 2) / Gst.SECOND);
        }

        // The existing NerdStats parser independently reads the duration
        // from each local audio file. It is a safe fallback when playback
        // preroll is late or the panel opens after the duration signal.
        public void offer_duration (string track_uri, double seconds) {
            if (strcmp (track_uri, uri) != 0 || !(seconds > 0 && seconds <= 86400)) return;
            refresh_duration ();
            if (duration_sec <= 0) duration_sec = (int)(seconds + 0.5);
            if (drawer_open && !attempted && duration_sec > 0)
                reload ();
        }

        private void cancel_duration_retry () {
            if (duration_retry != 0) {
                Source.remove (duration_retry);
                duration_retry = 0;
            }
        }

        private void wait_for_duration () {
            if (duration_retry != 0) return;
            if (duration_tries >= 6) {
                show_message (_("Track details unavailable"), _("Try again once the track has loaded."), false, true);
                return;
            }
            show_message (_("Loading lyrics"), _("Reading track details…"), true);
            duration_retry = Timeout.add (750, () => {
                duration_retry = 0;
                if (!drawer_open || doc != null) return Source.REMOVE;
                duration_tries++;
                reload ();
                return Source.REMOVE;
            });
        }

        private void cancel_retry () {
            if (retry_timer != 0) Source.remove (retry_timer);
            retry_timer = 0;
        }

        private void set_loading (bool loading) {
            wave.visible = loading;
            if (loading && wave_tick == 0 && wave.get_settings ().gtk_enable_animations) {
                wave_tick = wave.add_tick_callback ((widget, clock) => {
                    widget.queue_draw ();
                    return Source.CONTINUE;
                });
            } else if (!loading && wave_tick != 0) {
                wave.remove_tick_callback (wave_tick);
                wave_tick = 0;
            }
        }

        private void show_message (string title, string subtitle, bool loading = false, bool can_retry = false) {
            status.label = title;
            detail.label = subtitle;
            detail.visible = subtitle.length > 0;
            set_loading (loading);
            state_icon.visible = !loading;
            retry.visible = can_retry;
            footer.visible = false;
            pages.visible_child_name = "message";
        }

        private void clear () {
            stop_scroll ();
            stop_karaoke_tick ();
            following = true;
            follow_button.visible = false;
            last_text = null;
            doc = null;
            active = -2;
            follow_word = -1;
            while (content.get_first_child () != null)
                content.remove ((!)content.get_first_child ());
            rows = new GenericArray<Gtk.Button> ();
        }

        private string? read_text (string path) {
            try {
                var file = File.new_for_path (path);
                var info = file.query_info (FileAttribute.STANDARD_SIZE + "," + FileAttribute.STANDARD_TYPE, FileQueryInfoFlags.NONE);
                if (info.get_file_type () != FileType.REGULAR || info.get_size () > 524288) return null;
                uint8[] data;
                if (!file.load_contents (null, out data, null) || data.length > 524288) return null;
                string s = (string)data;
                if (s.validate ()) return s;
                return null;
            } catch (Error e) { return null; }
        }

        private string cache_path (string track_uri, int64 modified) {
            string key = Checksum.compute_for_string (ChecksumType.SHA256, (native_script ? "15-native:" : "14:") + track_uri + ":" + modified.to_string () + "\n" + track_title + "\n" + track_artist + "\n" + track_album);
            return Path.build_filename (Environment.get_user_cache_dir (), "g4music", "lyrics", key + ".lrc");
        }

        private bool has_synced (string? text) {
            return text != null && LyricsDocument.parse ((!)text).synced;
        }

        private string? get_embedded () {
            if (embedded != "") return embedded;
            if (app.player.tag_uri == uri && app.player.is_current_stream (uri) && app.player.tag_list != null) {
                string? value;
                if (((!)app.player.tag_list).get_string (Gst.Tags.LYRICS, out value)
                    && value != null && ((!)value).length <= 524288) return value;
            }
            return null;
        }

        private void reload () {
            if (!drawer_open) return;
            if (music == null || uri == "") { show_message (_("No track playing"), _("Play a song to see its lyrics.")); return; }
            var track = (!)music;
            string? path = File.new_for_uri (uri).get_path ();
            var cache = cache_path (uri, track.modified_time);
            string? local = null;
            if (path != null) {
                string p = (!)path;
                int dot = p.last_index_of_char ('.');
                if (dot > p.last_index_of_char ('/')) local = read_text (p.substring (0, dot) + ".lrc");
            }
            var tags = get_embedded ();
            var cached = read_text (cache);
            // Preserve explicitly supplied word-timed local files. Older cached
            // or local line lyrics remain visible while searching for better timing.
            if (quality (local) == 3 && render ((!)local, _("Local LRC"))) return;
            if (quality (tags) == 3 && render ((!)tags, _("Embedded lyrics"))) return;
            // Recheck older TTML provider caches even if they claim word timing.
            bool old_ttml = cached != null && !((!)cached).has_prefix ("[g4-revision:15]\n") &&
                (((!)cached).contains ("[g4-source:Better Lyrics]\n") ||
                (!((!)cached).has_prefix ("[g4-revision:11]\n") && ((!)cached).contains ("[g4-source:lrc.red]\n")));
            if (!force_refresh && !old_ttml && quality (cached) == 3 && render ((!)cached, _("Cached lyrics"))) return;
            string? fallback = null;
            string fallback_source = "";
            if (quality (local) > 0) { fallback = local; fallback_source = _("Local LRC"); }
            if (quality (tags) > quality (fallback)) { fallback = tags; fallback_source = _("Embedded lyrics"); }
            if (quality (cached) > quality (fallback)) { fallback = cached; fallback_source = _("Cached lyrics"); }
            if (fallback != null && doc == null) render ((!)fallback, fallback_source);
            if ((!word_mode || (native_script && cached != null && Regex.match_simple ("[ऀ-෿؀-ࣿ]",(!)cached))) && !force_refresh && quality (fallback) >= 2) return;
            if (busy) {
                if (doc == null) show_message (_("Loading lyrics"), _("Searching lyrics providers…"), true);
                return;
            }
            refresh_duration ();
            if (duration_sec <= 0 || track_title.strip () == "" || track_artist.strip () == "") {
                if (doc != null) return;
                if (duration_tries >= 6 && fallback != null && render ((!)fallback, fallback_source)) return;
                wait_for_duration ();
                return;
            }
            cancel_duration_retry ();
            if (attempted) return;
            attempted = true;
            bool refreshing = force_refresh || old_ttml;
            force_refresh = false;
            busy = true;
            if (doc == null) show_message (_("Loading lyrics"), _("Searching lyrics providers…"), true);
            string? isrc = null;
            if (app.player.tag_uri == uri && app.player.is_current_stream (uri) && app.player.tag_list != null)
                ((!)app.player.tag_list).get_string (Gst.Tags.ISRC, out isrc);
            lookup.begin (track_title, track_artist, track_album, isrc ?? "", duration_sec, cache, fallback, fallback_source, refreshing, ++generation, uri,native_script);
        }

        private async void lookup (string title, string artist, string album, string isrc, int duration, string cache, string? fallback, string fallback_source, bool refreshing, uint ticket, string requested_uri, bool prefer_native) {
            var lyrics = yield run_async<string?> (() => lyrics_lookup (title, artist, album, isrc, duration,prefer_native));
            busy = false;
            if (ticket != generation || requested_uri != uri) {
                if (drawer_open) reload ();
                return;
            }
            // Late embedded tags can be better than a returned plain result.
            var tags = get_embedded ();
            if (quality (tags) > quality (fallback)) { fallback = tags; fallback_source = _("Embedded lyrics"); }
            int incoming = quality (lyrics);
            if (incoming > 0 && incoming >= int.max (quality (fallback),quality (read_text (cache)))) {
                try {
                    DirUtils.create_with_parents (Path.get_dirname (cache), 0700);
                    FileUtils.set_contents (cache, "[g4-revision:15]\n" + (!)lyrics);
                    FileUtils.chmod (cache, 0600);
                } catch (Error e) { warning ("Lyrics cache: %s", e.message); }
                if (drawer_open && (doc == null || incoming > ((!)doc).quality || (refreshing && incoming >= ((!)doc).quality)))
                    render ((!)lyrics, "LRCLIB");
                return;
            }
            if (doc != null) return;
            if (fallback != null && render ((!)fallback, fallback_source)) return;
            // One bounded retry for startup races or a transient provider miss.
            if (!drawer_open) return;
            if (!retried && !refreshing) {
                retried = true;
                show_message (_("Loading lyrics"), _("Trying again…"), true);
                retry_timer = Timeout.add (1400, () => {
                    retry_timer = 0;
                    if (drawer_open && ticket == generation && doc == null) {
                        attempted = false;
                        reload ();
                    }
                    return Source.REMOVE;
                });
                return;
            }
            show_message (_("Lyrics unavailable"), _("No match found, or the lyrics providers could not be reached."), false, true);
        }

        private int quality (string? text) {
            return text == null ? 0 : LyricsDocument.parse ((!)text).quality;
        }

        private bool render (owned string lyrics, owned string source) {
            string original = lyrics;
            string origin = source;
            bool from_cache = source == _("Cached lyrics");
            if (source == "LRCLIB" || from_cache) {
                foreach (var rev in new string[] {"6", "7", "8", "10", "11", "12", "15"}) {
                    string revision = "[g4-revision:" + rev + "]\n";
                    if (lyrics.has_prefix (revision)) lyrics = lyrics.substring (revision.length);
                }
                source = "LRCLIB";
                foreach (var provider in new string[] {"LRCLIB", "lrc.red", "Better Lyrics", "QQ Music", "NetEase", "KuGou", "lyrics.ovh"}) {
                    string marker = "[g4-source:" + provider + "]\n";
                    if (lyrics.has_prefix (marker)) {
                        lyrics = lyrics.substring (marker.length);
                        source = provider;
                        break;
                    }
                }
                if (from_cache) source += " · " + _("Cached");
            }
            var parsed = LyricsDocument.parse (lyrics);
            if (parsed.lines.length == 0) return false;
            cancel_duration_retry ();
            clear ();
            cancel_retry ();
            doc = parsed;
            last_text = original;
            last_source = origin;
            string mode = parsed.word_synced && word_mode ? _("Word") : parsed.synced ? _("Line") : _("Plain");
            source_label.label = source.replace ("lrc.red","LRC.RED") + " · " + mode;
            if (source.has_prefix ("lrc.red"))
                source_label.set_markup ("<a href=\"https://lrc.red\">LRC.RED</a> · " + Markup.escape_text (mode) + (from_cache ? " · " + _("Cached") : ""));
            set_loading (false);
            retry.visible = true;
            source_label.tooltip_text = source_label.label;
            footer.visible = true;
            pages.visible_child_name = "lines";
            for (uint i = 0; i < parsed.lines.length; i++) {
                var line = parsed.lines[i];
                var button = new Gtk.Button ();
                var label = new SungRow (line,word_mode,family,app.settings.get_uint ("lyric-weight") == 1);
                label.update (parsed.synced ? int.min (3,(int)i+1) : 0,0);
                button.child = label;
                button.update_property (Gtk.AccessibleProperty.LABEL,line.text,-1);
                button.add_css_class ("flat");
                button.add_css_class ("lyric-line");
                if (!parsed.synced) { button.add_css_class ("lyric-plain"); button.can_target = false; button.focusable = false; }
                else {

                    button.clicked.connect (() => {
                        if (app.player.is_current_stream (uri)) {
                            following = true;
                            follow_button.visible = false;
                            int64 when_ms = label.seek_time ();
                            seeking = true;
                            app.player.seek ((Gst.ClockTime)(when_ms * Gst.MSECOND));
                            update_position (when_ms);
                        }
                    });
                }
                rows.add (button);
                content.append (button);
            }
            update_scroll_margins ();
            scroller.vadjustment.value = scroller.vadjustment.lower;
            var pos = app.player.position;
            if (pos != Gst.CLOCK_TIME_NONE && app.player.is_current_stream (uri))
                update_position ((int64)(pos / Gst.MSECOND));
            start_karaoke_tick ();
            return true;
        }

        private void update_position (int64 ms) {
            int64 now = get_monotonic_time ();
            bool animate = app.player.playing && word_mode && get_settings ().gtk_enable_animations;
            if (anchor_clock > 0 && animate && !seeking) {
                // Absorb small GStreamer poll jitter, never smear an actual seek.
                int64 estimate = anchor_ms + ((now-anchor_clock)/1000).clamp (0,180);
                int64 error = ms - estimate;
                if (error.abs () <= 45)
                    ms = int64.max (last_frame_ms,estimate + error / 3);
                else if (error.abs () > 180) seeking = true;
            }
            anchor_ms = last_frame_ms = ms;
            anchor_clock = now;
            update_highlight (ms);
            start_karaoke_tick ();
        }

        private void update_highlight (int64 ms) {
            if (doc == null || !((!)doc).synced) return;
            int next = ((!)doc).active_at (ms);
            if (next != active) {
                int old = active;
                active = next;
                follow_word = -1;
                // Only the two neighborhoods can change depth.
                foreach (int center in new int[] {old,next}) {
                    for (int k=int.max (0,center-3);k<rows.length && k<=center+3;k++)
                        ((SungRow)rows[k].child).update (int.min (3,(k-next).abs ()),ms);
                }
                if (following) scroll_to_active ();
            }
            if (active < 0 || active >= rows.length) return;
            var line = ((!)doc).lines[active];
            if (line.words.length == 0 || !word_mode) return;
            ((SungRow)rows[active].child).update (0,ms);
            int word = line.following_word (ms);
            if (word != follow_word) {
                follow_word = word;
                if (following && rows[active].get_height () > scroller.vadjustment.page_size * 0.34) scroll_to_active ();
            }
        }

        private void start_karaoke_tick () {
            if (!word_mode || !get_settings ().gtk_enable_animations || karaoke_tick != 0 || !drawer_open || doc == null || !((!)doc).word_synced || !app.player.playing) return;
            if (!app.player.is_current_stream (uri)) return;
            karaoke_tick = add_tick_callback ((widget, clock) => {
                if (!drawer_open || doc == null || !app.player.playing || !get_settings ().gtk_enable_animations) { karaoke_tick = 0; return Source.REMOVE; }
                // Interpolation is bounded by the 100 ms GStreamer position poll;
                // seek/stream-change events immediately re-anchor the clock.
                if (anchor_clock > 0) {
                    int64 frame = anchor_ms + ((clock.get_frame_time () - anchor_clock) / 1000).clamp (0, 180);
                    if (frame > last_frame_ms) {
                        last_frame_ms = frame;
                        update_highlight (frame);
                    }
                }
                return Source.CONTINUE;
            });
        }

        private void stop_karaoke_tick () {
            if (karaoke_tick != 0) { remove_tick_callback (karaoke_tick); karaoke_tick = 0; }
            anchor_clock = 0;
            last_frame_ms = -1;
        }

        private void update_scroll_margins () {
            if (doc == null) return;
            if (!((!)doc).synced) {
                content.margin_top = 12;
                content.margin_bottom = 20;
                return;
            }
            var page = scroller.vadjustment.page_size;
            if (page < 100) return;
            content.margin_top = 12;
            int bottom = 20;
            if (content.margin_bottom != bottom) content.margin_bottom = bottom;
            if (following && active >= 0) scroll_to_active ();
        }

        private void stop_scroll () {
            velocity = 0;
            if (scroll_idle != 0) { Source.remove (scroll_idle); scroll_idle = 0; }
            if (scroll_tick != 0) {
                remove_tick_callback (scroll_tick);
                scroll_tick = 0;
            }
        }

        private void scroll_to_active () {
            int idx = active;
            if (idx < 0 || idx >= rows.length || !drawer_open || !following) return;
            if (scroll_idle != 0) return;
            scroll_idle = Idle.add (() => {
                scroll_idle = 0;
                idx = active;
                if (idx < 0 || idx >= rows.length || !drawer_open || !following) return Source.REMOVE;
                Graphene.Rect bounds;
                if (!rows[idx].compute_bounds (content, out bounds)) return Source.REMOVE;
                var adj = scroller.vadjustment;
                if (adj.page_size <= 0 || bounds.size.height <= 0) return Source.REMOVE;
                double anchor = bounds.origin.y + bounds.size.height * 0.5;
                // Long TTML paragraphs can span several visual text rows.
                // Use the current timed word's actual Pango line position.
                if (bounds.size.height > adj.page_size * 0.34 && doc != null && follow_word >= 0 && follow_word < ((!)doc).lines[idx].words.length) {
                    var row = (SungRow)rows[idx].child;
                    Graphene.Rect child_bounds;
                    if (row.compute_bounds (content,out child_bounds))
                        anchor = child_bounds.origin.y + row.focus_y (follow_word);
                }
                double target = (anchor + content.margin_top - adj.page_size * 0.36).clamp (adj.lower, double.max (adj.lower, adj.upper-adj.page_size));
                bool jump = seeking;
                seeking = false;
                // Words on the same visual row must not restart the easing.
                if (scroll_tick != 0 && Math.fabs (scroll_target - target) < 2.0) return Source.REMOVE;
                if (scroll_tick == 0 && Math.fabs (adj.value - target) < 2.0) return Source.REMOVE;
                scroll_target = target;
                double gap = idx>0 && doc!=null ? ((!)doc).lines[idx].time_ms - ((!)doc).lines[idx-1].time_ms : 4000;
                if (gap>3200 || jump || Math.fabs (target-adj.value)>1.4*adj.page_size) {
                    stiffness = 95; damping = 17.5;
                } else {
                    stiffness = 170+50*Math.pow (1-(gap.clamp (100,800)-100)/700,0.2);
                    damping = Math.sqrt (stiffness)*2.2;
                }
                var settings = Gtk.Settings.get_default ();
                if (!app.player.playing || (settings != null && !((!)settings).gtk_enable_animations)) {
                    stop_scroll ();
                    adj.value = scroll_target;
                    return Source.REMOVE;
                }
                if (scroll_tick == 0) {
                    scroll_started = get_monotonic_time ();
                    scroll_tick = add_tick_callback ((widget, clock) => {
                        if (!drawer_open || !following) {
                            scroll_tick = 0;
                            return Source.REMOVE;
                        }
                        int64 now = clock.get_frame_time ();
                        double dt = ((now-scroll_started)/1000000.0).clamp (0.001,0.05)*0.5;
                        scroll_started = now;
                        double y = adj.value;
                        for (int n=0;n<2;n++) {
                            velocity += (stiffness*(scroll_target-y)-damping*velocity)*dt;
                            y += velocity*dt;
                        }
                        adj.value = y;
                        if ((Math.fabs (scroll_target-y)<0.4 && Math.fabs (velocity)<2) ||
                            !app.player.playing || !get_settings ().gtk_enable_animations) {
                            adj.value = scroll_target;
                            velocity = 0;
                            scroll_tick = 0;
                            return Source.REMOVE;
                        }
                        return Source.CONTINUE;
                    });
                }
                return Source.REMOVE;
            });
        }
    }
}
