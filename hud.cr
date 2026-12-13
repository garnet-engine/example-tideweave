require "./game_files"
require "garnet-ui/plugin"
require "garnet-graphics-stb"
require "garnet-text-harfbuzz"
require "garnet-vector"
require "harfbuzz/testing"
require "./encounter"

module Garnet::Examples::Tideweave
  # Sleek, cohesive HD-2D JRPG Battle HUD powered by `Garnet::UI::Plugin` and
  # crisp `Garnet::Vector` canvas art.
  #
  # Layout philosophy: minimal chrome, zero scattered boxes, maximum unobstructed
  # viewport for the character-scale 3D battle arena and Spine fighters:
  # - Top-left: Diamond Portrait Turn Timeline on a tapered abyssal-ink ribbon.
  # - Top-right: Chamfered Boss Conviction Crest with Resistance bar & 4 Poise shields.
  # - Top-center: Slim single-line action callout ribbon with hairline gold trim.
  # - Bottom-left: Unified translucent Command Plaque with borderless clickable actions.
  # - Bottom-right: Single compact horizontal Party Crest Strip with portraits & gauges.
  module HUD
    alias U = Garnet::UI
    alias L = Garnet::Layout
    alias G = Garnet::Graphics
    alias VP = Garnet::Vector
    alias Color = Garnet::Color

    PARTY_IDS = %w[koa nerea bram]

    # Shared Tideweave maritime-brass & deep-abyssal palette.
    INK_BG      = Color.srgb(0.039_f32, 0.082_f32, 0.141_f32, 0.84_f32)
    INK_DEEP    = Color.srgb(0.024_f32, 0.055_f32, 0.102_f32, 0.90_f32)
    INK_ROW     = Color.srgb(0.075_f32, 0.155_f32, 0.245_f32, 0.42_f32)
    GOLD        = Color.srgb(0.929_f32, 0.776_f32, 0.392_f32, 0.96_f32)
    GOLD_DIM    = Color.srgb(0.840_f32, 0.690_f32, 0.340_f32, 0.48_f32)
    TEAL        = Color.srgb(0.294_f32, 0.890_f32, 0.839_f32, 1.0_f32)
    JADE        = Color.srgb(0.302_f32, 0.855_f32, 0.561_f32, 1.0_f32)
    CORAL       = Color.srgb(0.945_f32, 0.404_f32, 0.427_f32, 1.0_f32)
    AMBER       = Color.srgb(0.976_f32, 0.690_f32, 0.282_f32, 1.0_f32)
    IVORY       = Color.srgb(0.961_f32, 0.973_f32, 0.953_f32, 1.0_f32)
    MIST        = Color.srgb(0.678_f32, 0.784_f32, 0.855_f32, 0.95_f32)
    TRACK_DARK  = Color.srgb(0.018_f32, 0.042_f32, 0.078_f32, 0.88_f32)
    SHADOW_SOFT = Color.srgb(0.010_f32, 0.020_f32, 0.040_f32, 0.48_f32)

    record PartyStatus, id : String, name : String, role : String,
      hp : Int32, hp_max : Int32, cp : Int32, cp_max : Int32, active : Bool

    # Shows *text* on a label or button (through `LabelText`) if it differs.
    def self.show_text(entity : Garnet::Entity, text : String) : Nil
      entity << U::LabelText.new(text) unless entity[U::LabelText]?.try(&.value) == text
    end

    def self.load_portraits : Hash(String, G::Texture)
      assets = File.join(GameFiles::ROOT, "assets")
      decoder = G::STBDecoder.new
      res = {} of String => G::Texture
      %w[koa nerea bram reef_snapper].each do |id|
        path = File.join(assets, "portrait_#{id}.png")
        next unless File.file?(path)
        res[id] = G::Texture.load(Garnet::Content::FileSource.new(path), decoder)
      end
      res
    end

    def self.load_font_family : Garnet::Text::FontFamily
      candidates = [
        "/System/Library/Fonts/Avenir Next.ttc",
        "/System/Library/Fonts/SFNS.ttf",
        "/System/Library/Fonts/Supplemental/Trebuchet MS.ttf",
        "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
      ]
      path = candidates.find { |p| File.file?(p) } || HarfBuzz::Testing::SANS
      font = Garnet::Text::HarfBuzzFont.new(Garnet::Content::FileSource.new(path))
      Garnet::Text::FontFamily.new([font.as(Garnet::Text::Font)])
    end

    def self.draw_text(canvas, text : String, family : Garnet::Text::FontFamily,
                       size : Float32, x : Float32, y : Float32, color : Color,
                       max_width : Float32 = 300_f32, shadow : Bool = true) : Nil
      return if text.empty?
      para = Garnet::Text::Paragraph.layout(text, family, Garnet::Text::ParagraphStyle.new(size, max_width))
      if shadow
        canvas.save do
          canvas.translate(x + 1_f32, y + 1_f32)
          canvas.draw(para.drawing(SHADOW_SOFT))
        end
      end
      canvas.save do
        canvas.translate(x, y)
        canvas.draw(para.drawing(color))
      end
    end

    def self.chamfer_rect(x : Float32, y : Float32, w : Float32, h : Float32, c : Float32) : VP::Path
      VP::Path.build do |p|
        p.move_to(x + c, y)
        p.line_to(x + w - c, y)
        p.line_to(x + w, y + c)
        p.line_to(x + w, y + h - c)
        p.line_to(x + w - c, y + h)
        p.line_to(x + c, y + h)
        p.line_to(x, y + h - c)
        p.line_to(x, y + c)
        p.close
      end
    end

    def self.diamond_path(cx : Float32, cy : Float32, r : Float32) : VP::Path
      VP::Path.build do |p|
        p.move_to(cx, cy - r)
        p.line_to(cx + r, cy)
        p.line_to(cx, cy + r)
        p.line_to(cx - r, cy)
        p.close
      end
    end

    def self.capsule_bar(canvas, x : Float32, y : Float32, w : Float32, h : Float32,
                         ratio : Float32, fill : Color) : Nil
      r = h * 0.5_f32
      track = chamfer_rect(x, y, w, h, {r, 2_f32}.min)
      canvas.fill(track, paint: TRACK_DARK)
      clamped = ratio.clamp(0_f32, 1_f32)
      fw = w * clamped
      if fw > 1.5_f32
        bar = chamfer_rect(x, y, fw, h, {r, 2_f32}.min)
        canvas.fill(bar, paint: fill)
        # Subtle top specular glint
        glint = VP::Path.build do |p|
          p.move_to(x + 1_f32, y + 1_f32)
          p.line_to(x + fw - 1_f32, y + 1_f32)
        end
        canvas.stroke(glint, paint: Color.srgb(1_f32, 1_f32, 1_f32, 0.28_f32), style: VP::Stroke.new(1.0_f32))
      end
      canvas.stroke(track, paint: Color.srgb(0.65_f32, 0.80_f32, 0.90_f32, 0.24_f32), style: VP::Stroke.new(0.8_f32))
    end

    # Top-Left: Tapered Turn Timeline with Diamond Portraits & Turn Badge.
    def self.draw_diamond_timeline(slots : Array(Encounter::RibbonSlot),
                                   turn_number : Int32,
                                   portraits : Hash(String, G::Texture),
                                   family : Garnet::Text::FontFamily) : G::Drawing
      G::Drawing.record do |canvas|
        # Tapered dark ribbon backing behind the portrait diamonds
        ribbon = VP::Path.build do |p|
          p.move_to(6_f32, 14_f32)
          p.line_to(344_f32, 16_f32)
          p.line_to(332_f32, 44_f32)
          p.line_to(6_f32, 46_f32)
          p.line_to(0_f32, 30_f32)
          p.close
        end
        canvas.fill(ribbon, paint: INK_BG)

        # Delicate gold filament line connecting all turn slots
        rail = VP::Path.build do |p|
          p.move_to(14_f32, 30_f32)
          p.line_to(336_f32, 30_f32)
        end
        canvas.stroke(rail, paint: GOLD_DIM, style: VP::Stroke.new(1.2_f32))

        # Turn counter badge on far left
        draw_text(canvas, "T#{turn_number}", family, 11_f32, 10_f32, 23_f32, GOLD, max_width: 36_f32)

        # Joint-link teal bridge arc between slot 0 & slot 1 when linked
        if slots.size >= 2 && slots[0].linked && slots[1].linked
          bridge = VP::Path.build do |p|
            p.move_to(64_f32, 30_f32)
            p.line_to(122_f32, 30_f32)
          end
          canvas.stroke(bridge, paint: TEAL, style: VP::Stroke.new(3.0_f32))
        end

        slots.first(6).each_with_index do |slot, i|
          active = (i == 0)
          r = active ? 23_f32 : 16_f32
          cx = 64_f32 + i * 50_f32 + (i > 0 ? 8_f32 : 0_f32)
          cy = 30_f32
          diamond = diamond_path(cx, cy, r)
          bg = slot.party ? INK_DEEP : Color.srgb(0.24_f32, 0.06_f32, 0.10_f32, 0.95_f32)
          canvas.fill(diamond, paint: bg)
          if tex = portraits[slot.actor_id]?
            canvas.clip(diamond) do
              canvas.save do
                canvas.translate(cx - r, cy - r)
                canvas.draw_image(G::TextureRegion.new(tex), r * 2_f32, r * 2_f32)
              end
            end
          end
          border = if active
                     GOLD
                   elsif slot.linked
                     TEAL
                   elsif slot.party
                     Color.srgb(0.36_f32, 0.80_f32, 0.82_f32, 0.82_f32)
                   else
                     CORAL
                   end
          canvas.stroke(diamond, paint: border, style: VP::Stroke.new(active ? 2.5_f32 : 1.4_f32))
          if active
            outer = diamond_path(cx, cy, r + 3.5_f32)
            canvas.stroke(outer, paint: GOLD_DIM, style: VP::Stroke.new(1.0_f32))
          end
        end
      end
    end

    # Top-Right: Sleek Boss Conviction Crest with Resistance Gauge & 4 Poise Shields.
    def self.draw_boss_crest(name : String, conv : Encounter::Conviction,
                             family : Garnet::Text::FontFamily) : G::Drawing
      w = 312_f32
      h = 66_f32
      mood_col = case conv.mood
                 when .agitated?    then CORAL
                 when .wavering?    then AMBER
                 when .sympathetic? then TEAL
                 else                    GOLD
                 end
      mood_label = conv.mood.to_s.upcase

      G::Drawing.record do |canvas|
        plaque = chamfer_rect(1_f32, 1_f32, w - 2_f32, h - 2_f32, 9_f32)
        canvas.fill(plaque, paint: INK_BG)

        # Delicate top & bottom warm gold hairlines
        top_line = VP::Path.build do |p|
          p.move_to(14_f32, 1.5_f32)
          p.line_to(w - 14_f32, 1.5_f32)
        end
        canvas.stroke(top_line, paint: GOLD, style: VP::Stroke.new(1.4_f32))
        bot_line = VP::Path.build do |p|
          p.move_to(24_f32, h - 1.5_f32)
          p.line_to(w - 24_f32, h - 1.5_f32)
        end
        canvas.stroke(bot_line, paint: GOLD_DIM, style: VP::Stroke.new(1.0_f32))

        # Boss Name (left) + Compact Mood Pill (right)
        draw_text(canvas, name, family, 14_f32, 14_f32, 9_f32, IVORY, max_width: 195_f32)

        pill_w = 96_f32
        pill_x = w - pill_w - 12_f32
        pill = chamfer_rect(pill_x, 9_f32, pill_w, 18_f32, 4_f32)
        canvas.fill(pill, paint: Color.new(mood_col.red, mood_col.green, mood_col.blue, 0.20_f32))
        canvas.stroke(pill, paint: mood_col, style: VP::Stroke.new(1.1_f32))
        draw_text(canvas, mood_label, family, 10_f32, pill_x + 12_f32, 11.5_f32, mood_col, max_width: pill_w - 14_f32, shadow: false)

        # Resistance Bar
        bar_col = conv.sympathetic? ? GOLD : (conv.mood.wavering? ? TEAL : Color.srgb(0.34_f32, 0.78_f32, 0.88_f32, 1.0_f32))
        capsule_bar(canvas, 14_f32, 33_f32, w - 28_f32, 7_f32, conv.resistance_ratio, bar_col)

        # 4 Octopath-style Poise Shield Diamonds + subtle label
        draw_text(canvas, "POISE", family, 9.5_f32, 14_f32, 46_f32, MIST, max_width: 48_f32, shadow: false)
        intact = (conv.poise_ratio * 4_f32).ceil.to_i.clamp(0, 4)
        4.times do |i|
          sx = 62_f32 + i * 20_f32
          sy = 52_f32
          shield = diamond_path(sx, sy, 6.5_f32)
          if i < intact
            canvas.fill(shield, paint: GOLD)
            canvas.stroke(shield, paint: IVORY, style: VP::Stroke.new(0.9_f32))
          else
            canvas.fill(shield, paint: TRACK_DARK)
            canvas.stroke(shield, paint: GOLD_DIM, style: VP::Stroke.new(0.9_f32))
          end
        end

        if conv.staggered?
          draw_text(canvas, "STAGGERED", family, 10_f32, 152_f32, 46_f32, GOLD, max_width: 96_f32)
        else
          draw_text(canvas, "#{conv.resistance}/#{conv.max_resistance}", family, 10_f32, w - 58_f32, 46_f32, MIST, max_width: 50_f32, shadow: false)
        end
      end
    end

    # Bottom-Right: Single Unified Horizontal Party Crest Strip (3 compact hero slots).
    def self.draw_party_strip(party : Array(PartyStatus),
                              portraits : Hash(String, G::Texture),
                              family : Garnet::Text::FontFamily) : G::Drawing
      slot_w = 166_f32
      w = slot_w * party.size + 12_f32
      h = 74_f32

      G::Drawing.record do |canvas|
        # One cohesive translucent strip with warm gold top trim
        tray = chamfer_rect(1_f32, 4_f32, w - 2_f32, h - 5_f32, 9_f32)
        canvas.fill(tray, paint: INK_BG)
        top_trim = VP::Path.build do |p|
          p.move_to(14_f32, 4.5_f32)
          p.line_to(w - 14_f32, 4.5_f32)
        end
        canvas.stroke(top_trim, paint: GOLD, style: VP::Stroke.new(1.4_f32))

        party.each_with_index do |member, idx|
          sx = 6_f32 + idx * slot_w

          # Subtle vertical hairline divider between heroes
          if idx > 0
            div = VP::Path.build do |p|
              p.move_to(sx, 14_f32)
              p.line_to(sx, h - 10_f32)
            end
            canvas.stroke(div, paint: GOLD_DIM, style: VP::Stroke.new(0.9_f32))
          end

          # Subtle warm highlight behind the active hero's slot
          if member.active
            hi = chamfer_rect(sx + 3_f32, 7_f32, slot_w - 6_f32, h - 11_f32, 6_f32)
            canvas.fill(hi, paint: Color.srgb(0.92_f32, 0.78_f32, 0.39_f32, 0.12_f32))
            # Active gold chevron above portrait
            chev = VP::Path.build do |p|
              p.move_to(sx + 28_f32, 0_f32)
              p.line_to(sx + 34_f32, 6_f32)
              p.line_to(sx + 22_f32, 6_f32)
              p.close
            end
            canvas.fill(chev, paint: GOLD)
          end

          # Portrait diamond bezel (44x44)
          pcx = sx + 28_f32
          pcy = 39_f32
          pr = 21_f32
          frame = diamond_path(pcx, pcy, pr)
          canvas.fill(frame, paint: INK_DEEP)
          if tex = portraits[member.id]?
            canvas.clip(frame) do
              canvas.save do
                canvas.translate(pcx - pr, pcy - pr)
                canvas.draw_image(G::TextureRegion.new(tex), pr * 2_f32, pr * 2_f32)
              end
            end
          end
          canvas.stroke(frame, paint: member.active ? GOLD : GOLD_DIM, style: VP::Stroke.new(member.active ? 2.2_f32 : 1.2_f32))

          # Name + Compact HP & CP Gauges
          tx = sx + 55_f32
          bar_w = 100_f32
          draw_text(canvas, member.name, family, 13_f32, tx, 10_f32, member.active ? GOLD : IVORY, max_width: 96_f32)

          # HP row
          hp_ratio = member.hp_max > 0 ? (member.hp.to_f32 / member.hp_max.to_f32) : 0_f32
          draw_text(canvas, "HP", family, 9_f32, tx, 29_f32, MIST, max_width: 24_f32, shadow: false)
          draw_text(canvas, member.hp.to_s, family, 10_f32, tx + bar_w - 24_f32, 28_f32, IVORY, max_width: 30_f32, shadow: false)
          capsule_bar(canvas, tx, 41_f32, bar_w, 5_f32, hp_ratio, JADE)

          # CP row
          cp_ratio = member.cp_max > 0 ? (member.cp.to_f32 / member.cp_max.to_f32) : 0_f32
          draw_text(canvas, "CP", family, 9_f32, tx, 49_f32, MIST, max_width: 24_f32, shadow: false)
          draw_text(canvas, member.cp.to_s, family, 10_f32, tx + bar_w - 24_f32, 48_f32, TEAL, max_width: 30_f32, shadow: false)
          capsule_bar(canvas, tx, 61_f32, bar_w, 5_f32, cp_ratio, TEAL)
        end
      end
    end

    # Shortens verbose combat banners into crisp single-line callouts so the stage stays unobstructed.
    def self.concise_banner(raw : String) : String
      return "" if raw.empty?
      clean = raw.strip
      clean.size > 108 ? "#{clean[0, 105]}…" : clean
    end

    # Swappable ECS plugin installing the retained Battle HUD UI tree and its
    # reactive state sync system.
    class Plugin
      include Garnet::Plugin

      def build(world : Garnet::World) : Nil
        family = HUD.load_font_family
        portraits = HUD.load_portraits
        theme = U::Theme.palette(
          background: 0x0a1524,
          surface: 0x163150,
          foreground: 0xf5f8f3,
          muted: 0xadc8da,
          primary: 0x4be3d6,
          accent: 0xedc664,
          border: 0xd6b057,
          danger: 0xf05c64,
        )

        # Full-screen overlay root (hidden until TurnRibbon#active? is true).
        root_style = U::Style.new(
          layout: L::Style.new(
            direction: :column,
            justify: :space_between,
            padding: 18_f32,
            gap: 8_f32,
          ).with_display(false),
        )
        root_entity = U::Widgets.panel(root_style)

        # --- Top Section: Turn Timeline (Left) + Boss Conviction Crest (Right),
        #     with a single slim centered Action Callout Ribbon underneath ---
        top_group = U::Widgets.panel(U::Style.new(
          layout: L::Style.new(direction: :column, gap: 6_f32),
        ))

        top_row = U::Widgets.panel(U::Style.new(
          layout: L::Style.new(direction: :row, justify: :space_between, align: :start, gap: 12_f32),
        ))
        timeline_node = U::Widgets.panel(U::Style.new(
          layout: L::Style.new(width: L::Length.points(348_f32), height: L::Length.points(60_f32)),
        ))
        top_row << timeline_node

        boss_node = U::Widgets.panel(U::Style.new(
          layout: L::Style.new(width: L::Length.points(312_f32), height: L::Length.points(66_f32)),
        ))
        top_row << boss_node
        top_group << top_row

        # Slim centered single-line action callout ribbon (no side box walls!)
        banner_wrap = U::Widgets.panel(U::Style.new(
          layout: L::Style.new(direction: :row, justify: :center),
        ))
        banner_pill = U::Widgets.panel(U::Style.new(
          layout: L::Style.new(padding: 6_f32, max_width: L::Length.points(780_f32)),
        ))
        banner_pill << U::BoxStyle.new(
          fill: INK_BG,
          radius: 4_f32,
          top: U::Border.new(1_f32, GOLD_DIM),
          bottom: U::Border.new(1_f32, GOLD_DIM),
          left: nil,
          right: nil,
        )
        banner_text = U::Widgets.label(U::Label.new("", family, 12_f32))
        banner_text << U::LabelText.new("")
        banner_text << U::Foreground.new(:foreground)
        banner_pill << banner_text
        banner_wrap << banner_pill
        top_group << banner_wrap
        root_entity << top_group

        # --- Bottom Section: Unified Command Plaque (Left) + Unified Party Strip (Right) ---
        bottom_row = U::Widgets.panel(U::Style.new(
          layout: L::Style.new(direction: :row, justify: :space_between, align: :end, gap: 16_f32),
        ))

        # Sleek Command Plaque: single translucent dark-ink panel with gold left accent bar,
        # borderless interactive command rows (zero nested boxes!).
        cmd_panel = U::Widgets.panel(U::Style.new(
          layout: L::Style.new(direction: :column, width: L::Length.points(238_f32), padding: 10_f32, gap: 3_f32),
        ))
        cmd_panel << U::BoxStyle.new(
          fill: INK_BG,
          radius: 6_f32,
          top: U::Border.new(1_f32, GOLD_DIM),
          bottom: U::Border.new(1_f32, GOLD_DIM),
          left: U::Border.new(3_f32, GOLD),
          right: nil,
        )

        cmd_header = U::Widgets.label(U::Label.new("KOA  ·  TIDE-WEAVER", family, 11_f32))
        cmd_header << U::LabelText.new("KOA  ·  TIDE-WEAVER")
        cmd_header << U::Foreground.new(:accent)
        cmd_panel << cmd_header

        btn_style = U::Style.new(
          layout: L::Style.new(height: L::Length.points(26_f32), padding: 4_f32, justify: :center),
        )
        row_box_normal = U::BoxStyle.new(fill: INK_ROW, radius: 4_f32, border: nil)
        row_box_joint = U::BoxStyle.new(
          fill: Color.srgb(0.10_f32, 0.30_f32, 0.34_f32, 0.50_f32),
          radius: 4_f32,
          left: U::Border.new(2_f32, TEAL),
          top: nil,
          right: nil,
          bottom: nil,
        )
        row_box_peace_ready = U::BoxStyle.new(
          fill: Color.srgb(0.32_f32, 0.25_f32, 0.08_f32, 0.62_f32),
          radius: 4_f32,
          left: U::Border.new(2_f32, GOLD),
          top: nil,
          right: nil,
          bottom: nil,
        )

        btn_strike = U::Widgets.button(U::Label.new("1  Deflect & Loosen", family, 13_f32), btn_style)
        btn_strike << row_box_normal
        btn_strike << U::Foreground.new(:foreground)
        btn_strike[U::Interactive].state.on_click_emit(Encounter::BattleCommandEvent.new(Encounter::ActionKind::Strike))
        cmd_panel << btn_strike

        btn_persp = U::Widgets.button(U::Label.new("2  Shared Water", family, 13_f32), btn_style)
        btn_persp << row_box_normal
        btn_persp << U::Foreground.new(:foreground)
        btn_persp[U::Interactive].state.on_click_emit(Encounter::BattleCommandEvent.new(Encounter::ActionKind::Perspective))
        cmd_panel << btn_persp

        btn_joint = U::Widgets.button(U::Label.new("3  Joint Weave", family, 13_f32), btn_style)
        btn_joint << row_box_joint
        btn_joint << U::Foreground.new(:primary)
        btn_joint[U::Interactive].state.on_click_emit(Encounter::BattleCommandEvent.new(Encounter::ActionKind::JointLink))
        cmd_panel << btn_joint

        btn_peace = U::Widgets.button(U::Label.new("4  Calm Outreach", family, 13_f32), btn_style)
        btn_peace << row_box_normal
        btn_peace << U::Foreground.new(:foreground)
        btn_peace[U::Interactive].state.on_click_emit(Encounter::BattleCommandEvent.new(Encounter::ActionKind::OfferPeace))
        cmd_panel << btn_peace

        bottom_row << cmd_panel

        # Unified Compact Party Crest Strip (all 3 heroes in ONE sleek horizontal bar!)
        party_node = U::Widgets.panel(U::Style.new(
          layout: L::Style.new(width: L::Length.points(510_f32), height: L::Length.points(74_f32)),
        ))
        bottom_row << party_node
        root_entity << bottom_row

        # Install Garnet's native retained UI plugin (handles layout, input routing, and RenderQueue::UI!).
        world.add_plugin(U::Plugin.new(root_entity, theme, navigation: U::Plugin::Navigation::None))

        shown = false
        last_timeline_key = ""
        last_boss_key = ""
        last_party_key = ""
        last_peace_ready = false

        world.schedule.add(:update, order: 20, name: "tideweave.hud.sync") do |w, _|
          ribbon = w.resource?(Encounter::TurnRibbon)
          active = !!(ribbon && ribbon.active?)
          if active != shown
            shown = active
            root_entity << root_style.with_display(active)
          end
          next unless active && ribbon

          # 1. Update Diamond Portrait Turn Timeline
          slots = Encounter.ribbon_slots(w, ribbon)
          timeline_key = "#{ribbon.turn_number}:" + slots.first(6).map { |s| "#{s.actor_id}:#{s.linked}" }.join(",")
          if timeline_key != last_timeline_key
            last_timeline_key = timeline_key
            timeline_node << U::Picture.new(HUD.draw_diamond_timeline(slots, ribbon.turn_number, portraits, family))
          end

          # 2. Update Slim Single-Line Action Banner
          HUD.show_text(banner_text, HUD.concise_banner(ribbon.last_banner))

          # 3. Update Boss Conviction Crest & Offer Peace Highlight
          if opp = Encounter.find_opponent(w)
            _, info, conv = opp
            boss_key = "#{info.name}:#{conv.mood}:#{conv.resistance}:#{conv.poise}"
            if boss_key != last_boss_key
              last_boss_key = boss_key
              boss_node << U::Picture.new(HUD.draw_boss_crest(info.name, conv, family))
            end
            peace_ready = conv.sympathetic?
            HUD.show_text(btn_peace, peace_ready ? "4  Offer Peace!" : "4  Calm Outreach")
            if peace_ready != last_peace_ready
              last_peace_ready = peace_ready
              btn_peace << (peace_ready ? row_box_peace_ready : row_box_normal)
              btn_peace << U::Foreground.new(peace_ready ? :accent : :foreground)
            end
          end

          # 4. Update Active Actor Command Header + Unified Party Crest Strip
          active_id = ribbon.active_actor_id
          party_map = {} of String => PartyStatus
          w.query(Encounter::Combatant, Encounter::Vitality, Encounter::Composure) do |e, c, vit, comp|
            next unless c.party?
            is_now = (c.id == active_id)
            party_map[c.id] = PartyStatus.new(c.id, c.name, c.role, vit.current, vit.max, comp.current, comp.max, is_now)
            if is_now
              role_str = c.role.empty? ? "" : "  ·  #{c.role.upcase}"
              HUD.show_text(cmd_header, "#{c.name.upcase}#{role_str}")
              if loadout = e[Encounter::PerspectiveLoadout]?
                HUD.show_text(btn_persp, "2  #{loadout.skill.name}")
              end
            end
          end

          ordered_party = PARTY_IDS.compact_map { |id| party_map[id]? }
          party_key = ordered_party.map { |m| "#{m.id}:#{m.hp}:#{m.cp}:#{m.active}" }.join("|")
          if party_key != last_party_key && !ordered_party.empty?
            last_party_key = party_key
            party_node << U::Picture.new(HUD.draw_party_strip(ordered_party, portraits, family))
          end
        end
      end
    end
  end
end
