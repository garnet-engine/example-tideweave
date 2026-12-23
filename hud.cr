require "./game_files"
require "garnet-ui/plugin"
require "garnet-graphics-stb"
require "garnet-text-harfbuzz"
require "garnet-vector"
require "./perspective_menu"

module Garnet::Examples::Tideweave
  # The screen owns layout and decoration. This adapter publishes encounter
  # values and translates authored action names into gameplay events.
  module HUD
    alias U = Garnet::UI
    alias G = Garnet::Graphics
    alias VP = Garnet::Vector
    alias Color = Garnet::Color

    # Shared Tideweave maritime-brass & deep-abyssal palette.
    INK_BG      = Color.srgb(0.039_f32, 0.082_f32, 0.141_f32, 0.84_f32)
    GOLD        = Color.srgb(0.929_f32, 0.776_f32, 0.392_f32, 0.96_f32)
    GOLD_DIM    = Color.srgb(0.840_f32, 0.690_f32, 0.340_f32, 0.48_f32)
    TEAL        = Color.srgb(0.294_f32, 0.890_f32, 0.839_f32, 1.0_f32)
    CORAL       = Color.srgb(0.945_f32, 0.404_f32, 0.427_f32, 1.0_f32)
    AMBER       = Color.srgb(0.976_f32, 0.690_f32, 0.282_f32, 1.0_f32)
    IVORY       = Color.srgb(0.961_f32, 0.973_f32, 0.953_f32, 1.0_f32)
    MIST        = Color.srgb(0.678_f32, 0.784_f32, 0.855_f32, 0.95_f32)
    SHADOW_SOFT = Color.srgb(0.010_f32, 0.020_f32, 0.040_f32, 0.48_f32)

    def self.draw_text(canvas, text : String, family : Garnet::Text::FontFamily,
                       size : Float32, x : Float32, y : Float32, color : Color,
                       max_width : Float32 = 300_f32, shadow : Bool = true) : Nil
      return if text.empty?
      para = Garnet::Text::Paragraph.layout(text, family, Garnet::Text::ParagraphStyle.new(size, max_width, line_height: size * 1.4_f32))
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

    # Shortens verbose combat banners into crisp single-line callouts so the stage stays unobstructed.
    def self.concise_banner(raw : String) : String
      return "" if raw.empty?
      clean = raw.strip
      clean.size > 108 ? "#{clean[0, 105]}…" : clean
    end

    class BattleScreen
      getter menu : PerspectiveMenu
      @showing_menu = false
      getter theme : U::Theme
      getter host = U::Widgets.panel(U::Style.new.with_display(false))
      getter values = {} of String => String
      @numbers = {} of String => Float32
      @flags = {} of String => Bool
      @context : U::Declarative::MountContext
      @asset : JSON::Any
      @model = U::Declarative::Model.new(strict: true)
      @device : String?
      @peace_label = ""
      @previous_queue = [] of String
      @partner : String?
      @last_turn = 0
      @previous_banner : String?
      @last_opponent : Tuple(String, Encounter::Conviction)?
      @last_party = {} of String => Tuple(Encounter::Combatant, Encounter::Vitality, Encounter::Composure, Bool, Encounter::PerspectiveSkill?)
      PRESENT = PARTY_IDS.to_h { |id| {id, "#{id}.present"} }

      def initialize(world : Garnet::World, locale : String = ENV["TIDEWEAVE_LOCALE"]? || "en")
        @copy = BattleText.new(locale)
        @asset = JSON.parse(File.read(File.join(GameFiles::ROOT, "ui", "battle_commands.ui.json")))
        @theme = @asset["theme"]?.try { |name| GameFiles.ui_theme(name.as_s) } || U::Theme.dark
        @context = U::Declarative::MountContext.new(HUD.load_font_family, @theme, messages: BattleText::MESSAGES, locale: @copy.locale, model: @model)
        @menu = PerspectiveMenu.new(world, @context.fonts, @theme, @copy)
        @model.handle("BattleScreen.issue") { |event| issue(world, event.arguments["kind"].as_s) }
        @model.handle("PerspectiveMenu.open") { |_| @menu.open }
        declare_fields
      end

      private def issue(world, kind) : Nil
        world.emit(Encounter::BattleCommandEvent.new(Encounter::ActionKind.parse(kind)))
      end

      private def text(key)
        @values[key] = ""
        @context.values[key] = U::ComputedTarget(String).new { @values[key] }
      end

      private def flag(key)
        @flags[key] = false
        @model.flags[key] = U::ComputedTarget(Bool).new { @flags[key] }
      end

      private def number(key)
        @numbers[key] = 0_f32
        @model.numbers[key] = U::ComputedTarget(Float32).new { @numbers[key] }
      end

      private def declare_fields
        BATTLE_MODEL.fields.each do |key, kind|
          case kind
          when "number"          then number(key)
          when "boolean"         then flag(key)
          when "texture", "text" then text(key)
          else                        raise ArgumentError.new("Unsupported battle field #{key} (#{kind})")
          end
        end
      end

      private def load_portraits
        decoder = G::STBDecoder.new
        (PARTY_IDS + ["reef_snapper"]).each do |id|
          path = File.join(GameFiles::ROOT, "assets", "portrait_#{id}.png")
          guid = JSON.parse(File.read(path + ".garnet.json"))["guid"].as_s
          image = G::Texture.load(Garnet::Content::FileSource.new(path), decoder)
          @context.textures[guid] = @context.textures[id] = G::TextureRegion.new(image)
        end
      end

      # The editor can also place artwork unrelated to the four combatants.
      # Only scan sidecars when a screen actually requests another texture.
      private def load_art(root)
        pending = [root]
        missing = Set(String).new
        while node = pending.pop?
          pending.concat(node.children)
          next unless node.type == "image"
          ref = node.attributes["source"].as_s
          missing << ref unless @context.textures.has_key?(ref)
        end
        return if missing.empty?
        decoder = G::STBDecoder.new
        Dir.glob(Path[GameFiles::ROOT, "assets", "**", "*.garnet.json"]).each do |sidecar|
          metadata = JSON.parse(File.read(sidecar))
          next unless metadata["kind"]?.try(&.as_s) == "texture"
          keys = [metadata["guid"].as_s, metadata["id"]?.try(&.as_s)].compact
          next unless keys.any? { |key| missing.includes?(key) }
          path = sidecar.rchop(".garnet.json")
          region = G::TextureRegion.new(G::Texture.load(Garnet::Content::FileSource.new(path), decoder))
          keys.each do |key|
            @context.textures[key] = region
            missing.delete(key)
          end
          break if missing.empty?
        end
      end

      def mount(width, height)
        device = if width < 760 && height > width
                   "phone"
                 elsif width >= 1920
                   "hd"
                 elsif width >= 1024 && width < 1280
                   "tablet"
                 else
                   "desktop"
                 end
        choosing = @menu.open?
        return if device == @device && @showing_menu == choosing
        screen = choosing ? @menu.build(device) : build_battle(device)
        detach_screen
        @host << @host[U::Style].with_display(true)
        @host << screen
        @device = device
        @showing_menu = choosing
      end

      private def build_battle(device)
        load_portraits if @context.textures.empty?
        doc = U::Declarative::Document.from_any(@asset, size_class: device)
        @copy.localize(doc.root, BATTLE_MODEL.name)
        load_art(doc.root)
        seed(doc.root)
        doc.instantiate(@context).first
      end

      private def seed(node)
        if (key = node.bind) && node.text && @values.has_key?(key)
          text = @context.resolve_text(node)
          @values[key] = text if @values[key].empty?
          @peace_label = text if key == "peace"
        end
        node.children.each { |child| seed(child) }
      end

      def unmount
        @menu.close
        detach_screen
      end

      private def detach_screen
        return unless child = @host.children.first?
        @host << @host[U::Style].with_display(false)
        @host.delete(child)
        child[U::Retained].scope.close
        child.kill!
        @device = nil
        @previous_queue.clear
        @last_opponent = nil
        @last_party.clear
      end

      def sync(world, ribbon)
        update_queue(world, ribbon)
        if @previous_banner != ribbon.last_banner
          @previous_banner = ribbon.last_banner
          @values["banner"] = banner_text(ribbon)
        end
        opponent = Encounter.find_opponent(world)
        @flags["boss.present"] = !!opponent
        if opponent
          _, info, conviction = opponent
          snapshot = {info.name, conviction}
          if @last_opponent != snapshot
            @last_opponent = snapshot
            update_boss(info.name, conviction)
          end
        else
          @last_opponent = nil
          @flags["peace.ready"] = false
          @values["peace"] = @peace_label
        end
        update_party(world, ribbon.active_actor_id)
      end

      private def banner_text(ribbon)
        key = ribbon.banner_key
        return HUD.concise_banner(ribbon.last_banner) if !key || @copy.locale == "en"
        args = ribbon.banner_args.dup
        if id = args["actor"]?
          args["actor"] = @copy.translated("name.#{id}", id)
        end
        @copy.text(key, args)
      end

      private def update_queue(world, ribbon)
        return if @previous_queue == ribbon.queue && @partner == ribbon.linked_partner_id && @last_turn == ribbon.turn_number
        @previous_queue = ribbon.queue.dup
        @partner = ribbon.linked_partner_id
        @last_turn = ribbon.turn_number
        @values["round"] = @copy.text("battle.turn", {"n" => @last_turn.to_s})
        slots = Encounter.ribbon_slots(world, ribbon)
        6.times do |index|
          key = "turn.#{index}"
          slot = slots[index]?
          @flags["#{key}.present"] = !!slot
          @flags["#{key}.linked"] = !!slot.try(&.linked)
          @values[key] = slot.try(&.actor_id) || ""
        end
      end

      private def update_boss(name, conviction)
        @values["boss.name"] = @copy.translated("battle.boss.name", name)
        @values["mood"] = @copy.text(conviction.mood.agitated? ? "battle.mood" : "mood.#{conviction.mood}")
        @values["boss.count"] = conviction.staggered? ? @copy.text("battle.staggered") : "#{conviction.resistance}/#{conviction.max_resistance}"
        @numbers["resistance"] = conviction.resistance.to_f32
        @numbers["resistance.max"] = conviction.max_resistance.to_f32
        intact = (conviction.poise_ratio * 4).ceil.to_i
        4.times { |index| @flags["shield.#{index}"] = index < intact }
        @flags["peace.ready"] = conviction.sympathetic?
        @values["peace"] = conviction.sympathetic? ? @copy.text("battle.offer") : @peace_label
      end

      private def update_party(world, active_id)
        PRESENT.each_value { |key| @flags[key] = false }
        world.query(Encounter::Combatant, Encounter::Vitality, Encounter::Composure) do |entity, member, hp, cp|
          next unless member.party? && PARTY_IDS.includes?(member.id)
          id = member.id
          @flags[PRESENT[id]] = true
          skill = entity[Encounter::PerspectiveLoadout]?.try(&.skill)
          snapshot = {member, hp, cp, id == active_id, skill}
          next if @last_party[id]? == snapshot
          @last_party[id] = snapshot
          @flags["#{id}.active"] = id == active_id
          name = @copy.translated("name.#{id}", member.name)
          @values["#{id}.name"] = name
          update_meter("#{id}.hp", hp)
          update_meter("#{id}.cp", cp)
          next unless id == active_id
          role = member.role.empty? ? "" : "  ·  #{@copy.translated("role.#{id}", member.role.upcase)}"
          @values["actor"] = "#{name.upcase}#{role}"
          if skill
            key = Encounter::PERSPECTIVES.ids.find { |entry| Encounter::PERSPECTIVES[entry] == skill }
            @values["skill"] = "2  #{key ? @copy.skill(key, "name", skill.name) : skill.name}"
          end
        end
      end

      private def update_meter(key, meter)
        @numbers[key] = meter.current.to_f32
        @numbers["#{key}.max"] = meter.max.to_f32
        @values["#{key}.text"] = meter.current.to_s
      end
    end

    class Plugin
      include Garnet::Plugin

      def build(world : Garnet::World) : Nil
        battle = BattleScreen.new(world)
        world.add_resource(battle.menu)
        ui = world.add_plugin(U::Plugin.new(battle.host, battle.theme))
        # Capture immediately, even when a later key is queued behind
        # the opening click. Release only after replacing the menu tree.
        battle.menu.on_open = -> { ui.exclusive_input = true; nil }
        world.schedule.add(:update, order: 20, name: "tideweave.hud.sync") do |w, _|
          ribbon = w.resource?(Encounter::TurnRibbon)
          unless ribbon && ribbon.active?
            battle.unmount
            ui.exclusive_input = false
            next
          end
          screen = w.resource(Garnet::Scene::Screen)
          battle.mount(screen.width, screen.height)
          battle.sync(w, ribbon)
          ui.exclusive_input = battle.menu.open?
        end
      end
    end
  end
end
