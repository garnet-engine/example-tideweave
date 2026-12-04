require "garnet-ui/plugin"
require "garnet-graphics-stb"
require "garnet-text-harfbuzz"
require "garnet-vector"
require "harfbuzz/testing"
require "./encounter"

module Garnet::Examples::Tideweave
  # Pure Retained ECS Battle HUD powered by `Garnet::UI::Plugin` and
  # `Garnet::UI::Widgets`.
  #
  # - Zero immediate-mode drawing or custom font/glyph caching.
  # - Hidden during exploration (`Style#with_display(false)`), displayed whenever
  #   `Encounter::TurnRibbon#active?` is true.
  # - Command buttons emit `Encounter::BattleCommandEvent` / `ResetEncounterEvent`
  #   directly into the `World` via `Interactive#on_click_emit`.
  # - A single ECS system (`tideweave.hud.sync`) projects `Vitality`, `Composure`,
  #   `Conviction`, `PerspectiveLoadout`, and `TurnRibbon` into the HUD's own
  #   components (`LabelText` on labels, `Amount` on progress bars), writing
  #   only what changed.
  module HUD
    alias U = Garnet::UI
    alias L = Garnet::Layout
    alias G = Garnet::Graphics
    alias VP = Garnet::Vector
    alias Color = Garnet::Color

    PARTY_IDS = %w[koa nerea bram]

    # Shows *text* on a label or button (through `LabelText`) if it differs.
    def self.show_text(entity : Garnet::Entity, text : String) : Nil
      entity << U::LabelText.new(text) unless entity[U::LabelText]?.try(&.value) == text
    end

    # Shows *ratio* on a progress bar if it moved noticeably.
    def self.show_amount(entity : Garnet::Entity, ratio : Float32) : Nil
      current = entity[U::Amount]?.try(&.value)
      entity << U::Amount.new(ratio) unless current && (current - ratio).abs <= 0.001_f32
    end

    def self.load_portraits : Hash(String, G::Texture)
      assets = File.join(__DIR__, "assets")
      decoder = G::STBDecoder.new
      res = {} of String => G::Texture
      %w[koa nerea bram reef_snapper].each do |id|
        path = File.join(assets, "portrait_#{id}.png")
        next unless File.file?(path)
        res[id] = G::Texture.load(Garnet::Content::FileSource.new(path), decoder)
      end
      res
    end

    def self.draw_diamond_timeline(slots : Array(Encounter::RibbonSlot),
                                   portraits : Hash(String, G::Texture)) : G::Drawing
      G::Drawing.record do |canvas|
        slots.first(6).each_with_index do |slot, i|
          active = (i == 0)
          r = active ? 24_f32 : 17_f32
          cx = 28_f32 + i * 54_f32 + (i > 0 ? 8_f32 : 0_f32)
          cy = 30_f32
          diamond = VP::Path.build do |p|
            p.move_to(cx, cy - r)
            p.line_to(cx + r, cy)
            p.line_to(cx, cy + r)
            p.line_to(cx - r, cy)
            p.close
          end
          bg = slot.party ? Color.srgb(0.06_f32, 0.14_f32, 0.24_f32, 0.94_f32) : Color.srgb(0.26_f32, 0.08_f32, 0.12_f32, 0.94_f32)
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
                     Color.srgb(1.0_f32, 0.85_f32, 0.36_f32)
                   elsif slot.party
                     Color.srgb(0.32_f32, 0.86_f32, 0.82_f32, 0.88_f32)
                   else
                     Color.srgb(0.95_f32, 0.42_f32, 0.44_f32, 0.90_f32)
                   end
          canvas.stroke(diamond, paint: border, style: VP::Stroke.new(active ? 2.6_f32 : 1.6_f32))
        end
      end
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

    # Swappable ECS plugin installing the retained Battle HUD UI tree and its
    # reactive state sync system.
    class Plugin
      include Garnet::Plugin

      def build(world : Garnet::World) : Nil
        family = HUD.load_font_family
        portraits = HUD.load_portraits
        theme = U::Theme.palette(
          background: 0x0c1b2e,
          surface: 0x163150,
          foreground: 0xf4f8fc,
          muted: 0x9ab4c8,
          primary: 0x4be3d6,
          accent: 0x183858,
          border: 0x82a8c4,
          danger: 0xf05c64,
        )

        text = ->(initial : String, size : Float32) do
          node = U::Widgets.label(U::Label.new(initial, family, size))
          node << U::LabelText.new(initial)
          node
        end

        # Full-screen overlay root (hidden until TurnRibbon#active? is true).
        root_style = U::Style.new(
          layout: L::Style.new(
            direction: :column,
            justify: :space_between,
            padding: 20_f32,
            gap: 12_f32,
          ).with_display(false),
        )
        root_entity = U::Widgets.panel(root_style)

        # --- Top Bar: Diamond Portrait Turn Timeline & Encounter Banner ---
        top_row = U::Widgets.panel(U::Style.new(
          layout: L::Style.new(direction: :row, justify: :space_between, align: :start, gap: 12_f32),
        ))
        left_top = U::Widgets.panel(U::Style.new(
          layout: L::Style.new(direction: :column, gap: 6_f32),
        ))
        timeline_node = U::Widgets.panel(U::Style.new(
          layout: L::Style.new(width: L::Length.points(370_f32), height: L::Length.points(60_f32)),
        ))
        left_top << timeline_node
        ribbon_card = U::Widgets.panel(U::Style.new(
          layout: L::Style.new(direction: :column, padding: 8_f32, gap: 3_f32, max_width: L::Length.points(520_f32)),
        ))
        ribbon_card << U::BoxStyle.new(fill: :background, radius: 6_f32, border: U::Border.new(1_f32, :border))
        ribbon_text = text.call("Turn Order: Koa", 12_f32)
        banner_text = text.call("", 12_f32)
        ribbon_card << ribbon_text
        ribbon_card << banner_text
        left_top << ribbon_card
        top_row << left_top

        # Enemy Conviction & Poise Card
        enemy_card = U::Widgets.panel(U::Style.new(
          layout: L::Style.new(direction: :column, width: L::Length.points(240_f32), padding: 10_f32, gap: 5_f32),
        ))
        enemy_card << U::BoxStyle.new(fill: :background, radius: 6_f32, border: U::Border.new(1_f32, :border))
        opp_title = text.call("Coral Reef-Snapper • Agitated", 13_f32)
        opp_res = U::Widgets.progress(1_f32, label: "Resistance", height: 8_f32)
        opp_poise = U::Widgets.progress(1_f32, label: "Poise", height: 6_f32)
        enemy_card << opp_title
        enemy_card << opp_res
        enemy_card << opp_poise
        top_row << enemy_card
        root_entity << top_row

        # --- Bottom Bar: Command Menu (Left) + Party Cards (Right) ---
        bottom_row = U::Widgets.panel(U::Style.new(
          layout: L::Style.new(direction: :row, justify: :space_between, align: :end, gap: 16_f32),
        ))

        # Command Menu (clickable buttons emitting typed World events!)
        cmd_panel = U::Widgets.panel(U::Style.new(
          layout: L::Style.new(direction: :column, width: L::Length.points(210_f32), padding: 10_f32, gap: 6_f32),
        ))
        cmd_panel << U::BoxStyle.new(fill: :background, radius: 6_f32, border: U::Border.new(1_f32, :border))

        btn_style = U::Style.new(
          layout: L::Style.new(height: L::Length.points(28_f32), padding: 6_f32, justify: :center),
        )

        btn_strike = U::Widgets.button(U::Label.new("[1] Deflect & Loosen", family, 13_f32), btn_style)
        btn_strike << U::BoxStyle.new(fill: :surface, radius: 4_f32, border: U::Border.new(1_f32, :border))
        btn_strike << U::Foreground.new(:foreground)
        btn_strike[U::Interactive].state.on_click_emit(Encounter::BattleCommandEvent.new(Encounter::ActionKind::Strike))
        cmd_panel << btn_strike

        btn_persp = U::Widgets.button(U::Label.new("[2] Shared Water", family, 13_f32), btn_style)
        btn_persp << U::BoxStyle.new(fill: :surface, radius: 4_f32, border: U::Border.new(1_f32, :border))
        btn_persp << U::Foreground.new(:foreground)
        btn_persp[U::Interactive].state.on_click_emit(Encounter::BattleCommandEvent.new(Encounter::ActionKind::Perspective))
        cmd_panel << btn_persp

        btn_joint = U::Widgets.button(U::Label.new("[3] Joint Weave", family, 13_f32), btn_style)
        btn_joint << U::BoxStyle.new(fill: :surface, radius: 4_f32, border: U::Border.new(1_f32, :primary))
        btn_joint << U::Foreground.new(:foreground)
        btn_joint[U::Interactive].state.on_click_emit(Encounter::BattleCommandEvent.new(Encounter::ActionKind::JointLink))
        cmd_panel << btn_joint

        btn_peace = U::Widgets.button(U::Label.new("[4] Calm Outreach", family, 13_f32), btn_style)
        btn_peace << U::BoxStyle.new(fill: :surface, radius: 4_f32, border: U::Border.new(1_f32, :border))
        btn_peace << U::Foreground.new(:foreground)
        btn_peace[U::Interactive].state.on_click_emit(Encounter::BattleCommandEvent.new(Encounter::ActionKind::OfferPeace))
        cmd_panel << btn_peace

        bottom_row << cmd_panel

        # Party Status Cards (Koa, Nerea, Bram)
        party_row = U::Widgets.panel(U::Style.new(
          layout: L::Style.new(direction: :row, gap: 10_f32),
        ))
        party_cards = {} of String => Garnet::Entity
        party_name = {} of String => Garnet::Entity
        party_hp_text = {} of String => Garnet::Entity
        party_cp_text = {} of String => Garnet::Entity
        party_hp_ratio = {} of String => Garnet::Entity
        party_cp_ratio = {} of String => Garnet::Entity
        PARTY_IDS.each do |id|
          card = U::Widgets.panel(U::Style.new(
            layout: L::Style.new(direction: :column, width: L::Length.points(160_f32), padding: 10_f32, gap: 4_f32),
          ))
          card << U::BoxStyle.new(fill: :background, radius: 6_f32, border: U::Border.new(1_f32, :border))
          card << (party_name[id] = text.call(id.capitalize, 14_f32))
          card << (party_hp_text[id] = text.call("HP 100", 12_f32))
          card << (party_hp_ratio[id] = U::Widgets.progress(1_f32, label: "#{id} Vitality", height: 5_f32))
          card << (party_cp_text[id] = text.call("CP 100", 12_f32))
          card << (party_cp_ratio[id] = U::Widgets.progress(1_f32, label: "#{id} Composure", height: 5_f32))
          party_row << card
          party_cards[id] = card
        end
        bottom_row << party_row
        root_entity << bottom_row

        # Install Garnet's native retained UI plugin (handles layout, input routing, and RenderQueue::UI!).
        world.add_plugin(U::Plugin.new(root_entity, theme, navigation: U::Plugin::Navigation::None))

        shown = false
        last_timeline_key = ""
        world.schedule.add(:update, order: 20, name: "tideweave.hud.sync") do |w, _|
          ribbon = w.resource?(Encounter::TurnRibbon)
          active = !!(ribbon && ribbon.active?)
          if active != shown
            shown = active
            root_entity << root_style.with_display(active)
          end
          next unless active && ribbon

          slots = Encounter.ribbon_slots(w, ribbon)
          timeline_key = slots.first(6).map(&.actor_id).join(",")
          if timeline_key != last_timeline_key
            last_timeline_key = timeline_key
            timeline_node << U::Picture.new(HUD.draw_diamond_timeline(slots, portraits))
          end
          ribbon_str = slots.map_with_index { |s, i| i == 0 ? "[#{s.name}]" : s.name }.join(" › ")
          HUD.show_text(ribbon_text, "Turn #{ribbon.turn_number}: #{ribbon_str}")
          HUD.show_text(banner_text, ribbon.last_banner)

          if opp = Encounter.find_opponent(w)
            _, info, conv = opp
            title = "#{info.name} • #{conv.mood}"
            HUD.show_text(opp_title, title)
            HUD.show_amount(opp_res, conv.resistance_ratio)
            HUD.show_amount(opp_poise, conv.poise_ratio)
            HUD.show_text(btn_peace, conv.sympathetic? ? "[4] Offer Peace ★" : "[4] Calm Outreach")
          end

          active_id = ribbon.active_actor_id
          w.query(Encounter::Combatant, Encounter::Vitality, Encounter::Composure) do |e, c, vit, comp|
            next unless c.party? && party_cards.has_key?(c.id)
            is_now = (c.id == active_id)
            label_name = is_now ? "▸ #{c.name}" : c.name
            HUD.show_text(party_name[c.id], label_name)
            HUD.show_text(party_hp_text[c.id], "HP #{vit.current}/#{vit.max}")
            HUD.show_text(party_cp_text[c.id], "CP #{comp.current}/#{comp.max}")
            HUD.show_amount(party_hp_ratio[c.id], vit.ratio)
            HUD.show_amount(party_cp_ratio[c.id], comp.ratio)
            party_cards[c.id] << U::BoxStyle.new(
              fill: is_now ? :surface : :background,
              radius: 6_f32,
              border: U::Border.new(is_now ? 2_f32 : 1_f32, is_now ? :primary : :border),
            )
            if is_now && (loadout = e[Encounter::PerspectiveLoadout]?)
              HUD.show_text(btn_persp, "[2] #{loadout.skill.name}")
            end
          end
        end
      end
    end
  end
end
