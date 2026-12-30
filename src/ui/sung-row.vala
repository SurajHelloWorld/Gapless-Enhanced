// SPDX-License-Identifier: GPL-3.0-or-later
// GTK port of LyricGlass WordToken, LyricRow and word_sweep.
namespace G4 {
    class Ink : Object {
        public SungToken token;
        public Pango.Layout layout;
        public int x; public int y; public int w; public int h; public int gap;
        public Ink (SungToken token, Pango.Layout layout) {
            this.token = token;
            this.layout = layout;
        }
    }

    class SungRow : Gtk.Widget {
        private GenericArray<Ink> ink = new GenericArray<Ink> ();
        private int flow_width = -1;
        private int height_px;
        private int size_px;
        private bool rtl;
        private bool complex_line;
        private bool word_mode;
        private int distance = -1;
        private int64 time;
        private int64 click_time = -1;
        private LyricLine line;

        public SungRow (LyricLine line, bool word_mode, string family, bool extra_bold = false) {
            this.line = line;
            this.word_mode = word_mode;
            hexpand = true;
            rtl = Pango.find_base_dir (line.text,-1) == Pango.Direction.RTL;
            var tokens = line.tokens ();
            if (tokens.length == 0) tokens.add (new SungToken ("♪",0,3));
            var font = get_pango_context ().get_font_description ().copy () ?? new Pango.FontDescription ();
            size_px = (int)Math.round (font.get_size () / (double)Pango.SCALE *
                (font.get_size_is_absolute () ? 1 : 96.0/72) * 1.62);
            size_px = size_px.clamp (16,60);
            font.set_absolute_size (size_px * Pango.SCALE);
            font.set_weight (extra_bold ? Pango.Weight.ULTRABOLD : Pango.Weight.BOLD);
            int prev = 0;
            foreach (var t in tokens) {
                complex_line |= t.complex_script;
                var layout = create_pango_layout (t.text);
                font.set_family ((t.fallback == "" ? "" : t.fallback + ",") + family + ",sans-serif");
                layout.set_font_description (font);
                layout.set_wrap (Pango.WrapMode.WORD_CHAR);
                var glyph = new Ink (t,layout);
                if (t.start > prev) glyph.gap = (int)Math.round (size_px * 0.27 *
                    line.text.substring (prev,t.start-prev).char_count ().clamp (1,8));
                ink.add (glyph);
                prev = t.end;
            }
            var tap = new Gtk.GestureClick ();
            tap.set_button (1);
            tap.propagation_phase = Gtk.PropagationPhase.CAPTURE;
            tap.pressed.connect ((n,x,y) => {
                click_time = -1;
                if (!word_mode) return;
                foreach (var g in ink)
                    if (x >= g.x && x < g.x+g.w && y >= g.y && y < g.y+g.h && g.token.parts.length>0)
                        click_time = g.token.parts[0].begin_ms;
            });
            tap.stopped.connect (() => { click_time = -1; });
            add_controller (tap);
        }

        public int64 seek_time () {
            int64 t = click_time;
            click_time = -1;
            return t < 0 ? line.time_ms : t;
        }
        public double focus_y (int index) {
            foreach (var g in ink)
                if (index>=0 && g.token.end > line.words[index].start_byte) return g.y+g.h*0.5;
            return height_px*0.5;
        }
        public void update (int dist,int64 ms) {
            if (distance == dist && (dist != 0 || time == ms)) return;
            distance = dist;
            time = ms;
            opacity = dist == 0 ? 1 : dist == 1 ? 0.58 : dist == 2 ? 0.3944 : 0.261;
            queue_draw ();
        }
        public override Gtk.SizeRequestMode get_request_mode () { return Gtk.SizeRequestMode.HEIGHT_FOR_WIDTH; }
        private void flow (int width) {
            width = int.max (12,width);
            if (flow_width == width) return;
            flow_width = width;
            int x = 0, y = 4;
            int step = (int)Math.ceil (size_px * (rtl ? 1.72 : complex_line ? 1.44 : 1.18));
            int row = step;
            foreach (var g in ink) {
                g.layout.set_width (-1);
                g.layout.get_pixel_size (out g.w,out g.h);
                if (g.w > width) {
                    g.layout.set_width (width*Pango.SCALE);
                    g.layout.get_pixel_size (out g.w,out g.h);
                }
                if (x>0 && x + g.gap + g.w > width) { y += row; row = step; x = 0; }
                if (x>0) x += g.gap;
                row = int.max (row,g.h);
                g.x = rtl ? width-x-g.w : x;
                g.y = y + int.max (0,(step-g.h)/2);
                x += g.w;
            }
            height_px = y+row+4;
        }
        public override void measure (Gtk.Orientation o,int for_size,out int minimum,out int natural,out int mb,out int nb) {
            mb = nb = -1;
            if (o == Gtk.Orientation.HORIZONTAL) { minimum = 12; natural = 260; }
            else { flow (for_size < 0 ? 260 : for_size); minimum = natural = height_px; }
        }
        private void wipe (Gtk.Snapshot s, Ink g, double f, double dim) {
            double fw = (g.h*0.50/double.max (12,g.w)).clamp (0.20,0.60);
            // Keep the feather visible for the entire syllable, including short words.
            double head = -0.5*fw + f*(1+fw);
            Gsk.ColorStop[] stops = new Gsk.ColorStop[33];
            for (int i=0;i<=32;i++) {
                double u = i/32.0;
                double t = ((u-head)/fw+0.5).clamp (0,1);
                stops[i].offset = (float)u;
                stops[i].color = {1,1,1,(float)(1-(1-dim)*t*t*(3-2*t))};
            }
            var box = Graphene.Rect ();
            box.init (-8,-8,g.w+16,g.h+16);
            var a = Graphene.Point (); var b = Graphene.Point ();
            a.init (0,0); b.init (g.w,0);
            s.push_mask (Gsk.MaskMode.ALPHA);
            if (g.token.rtl) s.append_linear_gradient (box,b,a,stops);
            else s.append_linear_gradient (box,a,b,stops);
            s.pop ();
        }
        public override void snapshot (Gtk.Snapshot s) {
            flow (get_width ());
            var color = get_color (); color.alpha = 1;
            bool depth = !complex_line && distance>=2;
            if (depth) s.push_blur (distance == 2 ? 0.50 : 0.95);
            bool motion = get_settings ().gtk_enable_animations;
            int current = line.following_word (time);
            // Ease the upcoming line from its resting alpha into the karaoke mask.
            double enter = motion ? ((time-line.time_ms)/180.0).clamp (0,1) : 1;
            double dim = 0.58 - 0.22*enter*enter*(3-2*enter);
            bool glowing = false;
            for (int i=0;i<ink.length;i++) {
                var g = ink[i]; var parts = g.token.parts;
                bool timed = distance == 0 && word_mode && parts.length>0;
                double x = timed ? g.token.fill (time) : 1;
                double up = 0, scale = 1, emp = 0;
                if (timed && motion && x>0) {
                    double boost = ((parts[parts.length-1].end_ms-parts[0].begin_ms)/520.0).clamp (0.85,1.45)*(i==ink.length-1?1.15:1);
                    // Settle to the sung baseline continuously instead of dropping
                    // from full lift to 35% on a single frame at the word boundary.
                    double settle = ((x-0.62)/0.38).clamp (0,1);
                    double lift = (1-Math.pow (1-x,2.2))*(1-0.65*settle*settle*(3-2*settle));
                    double duration = parts[parts.length-1].end_ms-parts[0].begin_ms;
                    double strength = (duration/300.0).clamp (0.30,1);
                    up = double.max (1.5,size_px*0.064)*boost*lift*strength;
                    if (x<1) {
                        emp = x<0.42 ? 1-Math.pow (1-x/0.42,2.4) : Math.pow (1-(x-0.42)/0.58,1.8);
                        emp *= strength;
                        if (!g.token.complex_script) scale += 0.026*boost*emp;
                    }
                }
                s.save ();
                var p = Graphene.Point ();
                p.init ((float)(g.x+g.w*(1-scale)/2),(float)(g.y-up+g.h*(1-scale)/2));
                s.translate (p);
                if (scale!=1) s.scale ((float)scale,(float)scale);
                if (emp>0 && !glowing && current>=0 && line.words[current].start_byte < g.token.end &&
                    line.words[current].end_byte > g.token.start && time < line.words[current].end_ms) {
                    glowing = true;
                    s.push_opacity (0.23*emp); s.push_blur (size_px*0.16);
                    s.append_layout (g.layout,color); s.pop (); s.pop ();
                }
                if (x<=0) s.push_opacity (dim);
                else if (x<1) wipe (s,g,x,dim);
                s.append_layout (g.layout,color);
                if (x<1) s.pop ();
                s.restore ();
            }
            if (depth) s.pop ();
        }
    }
}
