require "garnet-ui/plugin"
require "garnet-graphics-stb"
require "garnet-text-harfbuzz"
require "garnet-vector"
require "harfbuzz/testing"
require "./encounter"

module Garnet::Examples::Tideweave
  # Pure Retained ECS Battle HUD powered by `Garnet::UI::Plugin`,
  # `Garnet::UI::Widgets`, and `Garnet::Signals::State`.
  #
  # - Zero immediate-mode drawing or custom font/glyph caching.
  # - Hidden during exploration (`Style#with_display(false)`), displayed whenever
  #   `Encounter::TurnRibbon#active?` is true.
  # - Command buttons emit `Encounter::BattleCommandEvent` / `ResetEncounterEvent`
  #   directly into the `World` via `Interactive#on_click_emit`.
  # - A single ECS system (`tideweave.hud.sync`) projects `Vitality`, `Composure`,
  #   `Conviction`, `PerspectiveLoadout`, and `TurnRibbon` into reactive signals.
  module HUD
    alias U = Garnet::UI
    alias L = Garnet::Layout
    alias S = Garnet::Signals
    alias G = Garnet::Graphics
    alias VP = Garnet::Vector
    alias Color = Garnet::Color

    PARTY_IDS = %w[koa nerea bram]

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

        scope = U::Scope.new
        ribbon_text = S::State(String).new("Turn Order: Koa")
        banner_text = S::State(String).new("")
        opp_title = S::State(String).new("Coral Reef-Snapper • Agitated")
        opp_res = S::State(Float32).new(1_f32)
        opp_poise = S::State(Float32).new(1_f32)
        persp_label = S::State(String).new("[2] Shared Water")
        peace_label = S::State(String).new("[4] Calm Outreach")

        party_hp_text = PARTY_IDS.to_h { |id| {id, S::State(String).new("HP 100")} }
        party_cp_text = PARTY_IDS.to_h { |id| {id, S::State(String).new("CP 100")} }
        party_hp_ratio = PARTY_IDS.to_h { |id| {id, S::State(Float32).new(1_f32)} }
        party_cp_ratio = PARTY_IDS.to_h { |id| {id, S::State(Float32).new(1_f32)} }
        party_name = PARTY_IDS.to_h { |id| {id, S::State(String).new(id.capitalize)} }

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
        root_entity << U::Retained.new(scope)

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
        ribbon_card << U::Widgets.label(scope, ribbon_text, family, size: 12_f32)
        ribbon_card << U::Widgets.label(scope, banner_text, family, size: 12_f32)
        left_top << ribbon_card
        top_row << left_top

        # Enemy Conviction & Poise Card
        enemy_card = U::Widgets.panel(U::Style.new(
          layout: L::Style.new(direction: :column, width: L::Length.points(240_f32), padding: 10_f32, gap: 5_f32),
        ))
        enemy_card << U::BoxStyle.new(fill: :background, radius: 6_f32, border: U::Border.new(1_f32, :border))
        enemy_card << U::Widgets.label(scope, opp_title, family, size: 13_f32)
        enemy_card << U::Widgets.progress(opp_res, label: "Resistance", height: 8_f32)
        enemy_card << U::Widgets.progress(opp_poise, label: "Poise", height: 6_f32)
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

        btn_persp = U::Widgets.button(U::Label.new(persp_label.get, family, 13_f32), btn_style)
        btn_persp << U::BoxStyle.new(fill: :surface, radius: 4_f32, border: U::Border.new(1_f32, :border))
        btn_persp << U::Foreground.new(:foreground)
        btn_persp[U::Interactive].state.on_click_emit(Encounter::BattleCommandEvent.new(Encounter::ActionKind::Perspective))
        scope.bind(persp_label) { |txt| btn_persp << U::Caption.new(U::Label.new(txt, family, 13_f32)) }
        cmd_panel << btn_persp

        btn_joint = U::Widgets.button(U::Label.new("[3] Joint Weave", family, 13_f32), btn_style)
        btn_joint << U::BoxStyle.new(fill: :surface, radius: 4_f32, border: U::Border.new(1_f32, :primary))
        btn_joint << U::Foreground.new(:foreground)
        btn_joint[U::Interactive].state.on_click_emit(Encounter::BattleCommandEvent.new(Encounter::ActionKind::JointLink))
        cmd_panel << btn_joint

        btn_peace = U::Widgets.button(U::Label.new(peace_label.get, family, 13_f32), btn_style)
        btn_peace << U::BoxStyle.new(fill: :surface, radius: 4_f32, border: U::Border.new(1_f32, :border))
        btn_peace << U::Foreground.new(:foreground)
        btn_peace[U::Interactive].state.on_click_emit(Encounter::BattleCommandEvent.new(Encounter::ActionKind::OfferPeace))
        scope.bind(peace_label) { |txt| btn_peace << U::Caption.new(U::Label.new(txt, family, 13_f32)) }
        cmd_panel << btn_peace

        bottom_row << cmd_panel

        # Party Status Cards (Koa, Nerea, Bram)
        party_row = U::Widgets.panel(U::Style.new(
          layout: L::Style.new(direction: :row, gap: 10_f32),
        ))
        party_cards = {} of String => Garnet::Entity
        PARTY_IDS.each do |id|
          card = U::Widgets.panel(U::Style.new(
            layout: L::Style.new(direction: :column, width: L::Length.points(160_f32), padding: 10_f32, gap: 4_f32),
          ))
          card << U::BoxStyle.new(fill: :background, radius: 6_f32, border: U::Border.new(1_f32, :border))
          card << U::Widgets.label(scope, party_name[id], family, size: 14_f32)
          card << U::Widgets.label(scope, party_hp_text[id], family, size: 12_f32)
          card << U::Widgets.progress(party_hp_ratio[id], label: "#{id} Vitality", height: 5_f32)
          card << U::Widgets.label(scope, party_cp_text[id], family, size: 12_f32)
          card << U::Widgets.progress(party_cp_ratio[id], label: "#{id} Composure", height: 5_f32)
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
          ribbon_text.set("Turn #{ribbon.turn_number}: #{ribbon_str}") if ribbon_text.get != "Turn #{ribbon.turn_number}: #{ribbon_str}"
          banner_text.set(ribbon.last_banner) if banner_text.get != ribbon.last_banner

          if opp = Encounter.find_opponent(w)
            _, info, conv = opp
            title = "#{info.name} • #{conv.mood}"
            opp_title.set(title) if opp_title.get != title
            opp_res.set(conv.resistance_ratio) if (opp_res.get - conv.resistance_ratio).abs > 0.001_f32
            opp_poise.set(conv.poise_ratio) if (opp_poise.get - conv.poise_ratio).abs > 0.001_f32
            pl = conv.sympathetic? ? "[4] Offer Peace ★" : "[4] Calm Outreach"
            peace_label.set(pl) if peace_label.get != pl
          end

          active_id = ribbon.active_actor_id
          w.query(Encounter::Combatant, Encounter::Vitality, Encounter::Composure) do |e, c, vit, comp|
            next unless c.party? && party_cards.has_key?(c.id)
            is_now = (c.id == active_id)
            label_name = is_now ? "▸ #{c.name}" : c.name
            party_name[c.id].set(label_name) if party_name[c.id].get != label_name
            hp_s = "HP #{vit.current}/#{vit.max}"
            cp_s = "CP #{comp.current}/#{comp.max}"
            party_hp_text[c.id].set(hp_s) if party_hp_text[c.id].get != hp_s
            party_cp_text[c.id].set(cp_s) if party_cp_text[c.id].get != cp_s
            party_hp_ratio[c.id].set(vit.ratio) if (party_hp_ratio[c.id].get - vit.ratio).abs > 0.001_f32
            party_cp_ratio[c.id].set(comp.ratio) if (party_cp_ratio[c.id].get - comp.ratio).abs > 0.001_f32
            party_cards[c.id] << U::BoxStyle.new(
              fill: is_now ? :surface : :background,
              radius: 6_f32,
              border: U::Border.new(is_now ? 2_f32 : 1_f32, is_now ? :primary : :border),
            )
            if is_now && (loadout = e[Encounter::PerspectiveLoadout]?)
              txt = "[2] #{loadout.skill.name}"
              persp_label.set(txt) if persp_label.get != txt
            end
          end
        end
      end
    end
  end
end
