require "./game_files"
require "garnet-spine-scene"
require "garnet-graphics-stb"
require "garnet-text-harfbuzz"
require "harfbuzz/testing"
require "garnet-vector"
require "./encounter"

module Garnet::Examples::Tideweave
  # Pure ECS Spine 4.2 Encounter Stage & VFX.
  #
  # Zero manual render loops or private `Garnet::Scene` instances:
  # - Every combatant entity receives `Garnet::Spine::Scene::Rig` + `StageSlot`
  #   + `Scene::Components::Transform`, so `Garnet::Spine::Scene::Plugin` owns
  #   asset loading, animation stepping, pose publication, and socket transforms.
  # - Contact shadows, socket glows, Joint Turn refraction arcs, and the calmed
  #   Sea-Glass crystal are ordinary 2D entities with `Graphics::Components::Picture`
  #   / `Drawable` components extracted natively by `Garnet::Scene::Plugin`.
  module Arena
    alias G = Garnet::Graphics
    alias SP = Garnet::Spine::Scene
    alias S = Garnet::Scene::Components
    alias VP = Garnet::Vector
    alias Color = Garnet::Color

    GOLD  = Color.srgb(1.0_f32, 0.812_f32, 0.361_f32)
    AMBER = Color.srgb(1.0_f32, 0.643_f32, 0.278_f32)
    TEAL  = Color.srgb(0.294_f32, 0.890_f32, 0.839_f32)
    JADE  = Color.srgb(0.322_f32, 0.878_f32, 0.533_f32)

    STAGE_LAYOUT = {
      "nerea"        => {308_f32, 560_f32, 1.46_f32, 56_f32, 13_f32, "prism_socket", GOLD},
      "bram"         => {182_f32, 622_f32, 1.54_f32, 60_f32, 14_f32, "censer_socket", AMBER},
      "koa"          => {448_f32, 616_f32, 1.48_f32, 56_f32, 14_f32, "weapon_tip", TEAL},
      "reef_snapper" => {910_f32, 618_f32, 1.56_f32, 138_f32, 26_f32, "peace_socket", JADE},
    }

    # --- ECS Components ---

    struct StageSlot < Garnet::Component
      getter base_x : Float32
      getter base_y : Float32
      getter scale : Float32
      getter shadow_rx : Float32
      getter shadow_ry : Float32
      getter socket_bone : String
      getter socket_color : Color
      getter offset_x : Float32
      getter flash : Float32
      getter socket_glow : Float32

      def initialize(@base_x : Float32, @base_y : Float32, @scale : Float32,
                     @shadow_rx : Float32, @shadow_ry : Float32,
                     @socket_bone : String, @socket_color : Color,
                     @offset_x : Float32 = 0_f32, @flash : Float32 = 0_f32,
                     @socket_glow : Float32 = 0.45_f32)
      end

      def copy_with(*, offset_x : Float32 = @offset_x, flash : Float32 = @flash,
                    socket_glow : Float32 = @socket_glow) : StageSlot
        StageSlot.new(@base_x, @base_y, @scale, @shadow_rx, @shadow_ry,
          @socket_bone, @socket_color, offset_x, flash, socket_glow)
      end
    end

    # Marker component linking a grounded shadow entity to its combatant entity.
    struct ShadowLink < Garnet::Component
      getter combatant : Garnet::Entity

      def initialize(@combatant : Garnet::Entity)
      end
    end

    # Marker component for a bone-attached socket glow entity.
    struct SocketGlow < Garnet::Component
      getter owner : Garnet::Entity
      getter color : Color

      def initialize(@owner : Garnet::Entity, @color : Color)
      end
    end

    # Transient entity driving the braided Joint Turn refraction arc VFX.
    struct WeaveBeam < Garnet::Component
      getter actor_id : String
      getter partner_id : String
      getter target_id : String
      getter remaining : Float32
      getter duration : Float32

      def initialize(@actor_id : String, @partner_id : String, @target_id : String,
                     @remaining : Float32 = 1.65_f32, @duration : Float32 = 1.65_f32)
      end

      def advance(dt : Float32) : WeaveBeam
        WeaveBeam.new(@actor_id, @partner_id, @target_id, {@remaining - dt, 0_f32}.max, @duration)
      end
    end

    # Transient floating JRPG combat damage / calm number entity.
    struct DamagePopup < Garnet::Component
      getter text : String
      getter x : Float32
      getter y : Float32
      getter color : Color
      getter remaining : Float32
      getter duration : Float32

      def initialize(@text : String, @x : Float32, @y : Float32, @color : Color,
                     @remaining : Float32 = 1.65_f32, @duration : Float32 = 1.65_f32)
      end

      def advance(dt : Float32) : DamagePopup
        DamagePopup.new(@text, @x, @y, @color, {@remaining - dt, 0_f32}.max, @duration)
      end
    end

    # Marker for auxiliary VFX entities (shadows, beam, damage popups).
    struct StageVisual < Garnet::Component
    end

    # Swappable ECS plugin attaching Spine rigs and reactive battle VFX to
    # `Encounter::Combatant` entities.
    class Plugin
      include Garnet::Plugin

      def initialize(@assets_dir : String = File.join(GameFiles::ROOT, "assets", "spine"))
      end

      def build(world : Garnet::World) : Nil
        world.require_plugin(SP::Plugin)
        assets_dir = @assets_dir
        stage_time = 0_f32
        popup_font_path = [
          "/System/Library/Fonts/Avenir Next.ttc",
          "/System/Library/Fonts/SFNS.ttf",
          "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
        ].find { |p| File.file?(p) } || HarfBuzz::Testing::SANS
        popup_font = Garnet::Text::HarfBuzzFont.new(Garnet::Content::FileSource.new(popup_font_path))
        popup_family = Garnet::Text::FontFamily.new([popup_font.as(Garnet::Text::Font)])
        glow_blur = G::EffectChain.new([G::GaussianBlur.new(12_f32).as(G::ImageEffect)])
        beam_blur = G::EffectChain.new([G::GaussianBlur.new(10_f32).as(G::ImageEffect)])

        # Automatically mount Spine Rig, StageSlot, Socket child, and Shadow entity
        # whenever an Encounter::Combatant is spawned into the World.
        world.on_add(Encounter::Combatant) do |entity, combatant|
          next if entity.dead? || entity.has_component?(StageSlot)
          layout = STAGE_LAYOUT[combatant.id]? || next
          bx, by, sc, srx, sry, bone, col = layout

          json_path = File.join(assets_dir, "#{combatant.id}.json")
          atlas_path = File.join(assets_dir, "#{combatant.id}.atlas")
          next unless File.file?(json_path) && File.file?(atlas_path)

          entity << StageSlot.new(bx, by, sc, srx, sry, bone, col)
          entity << S::Transform.new(x: bx, y: by, scale_x: sc, scale_y: -sc)
          entity << SP::Rig.new(json_path, atlas_path, animation: "idle", loop: true)

          socket_child = world.spawn(
            SP::Socket.new(bone, :bone),
            SocketGlow.new(entity, col),
            G::Components::Blend.new(G::BlendMode::Additive),
          )
          entity << socket_child

          world.spawn(ShadowLink.new(entity), StageVisual.new)
        end

        # Clean up auxiliary VFX entities when the encounter exits.
        world.schedule.add(:update, order: -8, name: "tideweave.arena.cleanup") do |w, _|
          w.events(Encounter::ExitEncounterEvent) do |_|
            dead_list = [] of Garnet::Entity
            w.query(StageVisual) { |e, _| dead_list << e unless e.dead? }
            dead_list.each(&.kill!)
          end

          w.events(Encounter::ResetEncounterEvent) do |_|
            w.query(Encounter::Combatant, StageSlot) do |e, _, slot|
              next if e.dead?
              e << slot.copy_with(offset_x: 0_f32, flash: 0_f32, socket_glow: 0.45_f32)
              w.emit(SP::PlayAnimation.new(e, "idle", loop: true))
            end
            beams = [] of Garnet::Entity
            w.query(WeaveBeam) { |e, _| beams << e unless e.dead? }
            beams.each(&.kill!)
          end
        end

        # React to Encounter::ActionOutcomeEvents by emitting Spine::Scene::PlayAnimation
        # and updating StageSlot / spawning WeaveBeam entities.
        world.schedule.add(:update, order: 10, name: "tideweave.arena.outcomes") do |w, _|
          w.events(Encounter::ActionOutcomeEvent) do |outcome|
            opp_tuple = Encounter.find_opponent(w)
            opp_entity = opp_tuple.try(&.[0])
            opp_sympathetic = opp_tuple.try(&.[2].sympathetic?) || false

            if outcome.actor_id == "reef_snapper"
              if oe = opp_entity
                if outcome.animation == "lunge"
                  ret = opp_sympathetic ? "sympathetic" : "idle"
                  w.emit(SP::PlayAnimation.new(oe, "lunge", loop: false, return_to: ret))
                  if slot = oe[StageSlot]?
                    oe << slot.copy_with(offset_x: -42_f32)
                  end
                else
                  w.emit(SP::PlayAnimation.new(oe, "sympathetic", loop: true))
                end
              end
              next
            end

            actor_entity = Encounter.find_combatant(w, outcome.actor_id).try(&.[0])
            if outcome.joint_name
              partner_id = outcome.partner_id || (outcome.actor_id == "koa" ? "nerea" : "koa")
              partner_entity = Encounter.find_combatant(w, partner_id).try(&.[0])
              if ae = actor_entity
                w.emit(SP::PlayAnimation.new(ae, "weave_link", loop: false, return_to: "idle"))
                if slot = ae[StageSlot]?
                  ae << slot.copy_with(offset_x: 34_f32, socket_glow: 1.6_f32)
                end
              end
              if pe = partner_entity
                w.emit(SP::PlayAnimation.new(pe, "weave_link", loop: false, return_to: "idle"))
                if slot = pe[StageSlot]?
                  pe << slot.copy_with(offset_x: 24_f32, socket_glow: 1.6_f32)
                end
              end
              w.spawn(WeaveBeam.new(outcome.actor_id, partner_id, "reef_snapper"), StageVisual.new)
            elsif outcome.mood_after.defused?
              Encounter.party_entities(w).each do |(pe, _)|
                w.emit(SP::PlayAnimation.new(pe, "listen", loop: false, return_to: "idle"))
              end
              if oe = opp_entity
                w.emit(SP::PlayAnimation.new(oe, "sympathetic", loop: true))
                if slot = oe[StageSlot]?
                  oe << slot.copy_with(socket_glow: 1.8_f32)
                end
              end
            elsif ae = actor_entity
              anim = outcome.animation == "peace" ? "listen" : outcome.animation
              w.emit(SP::PlayAnimation.new(ae, anim, loop: false, return_to: "idle"))
              if slot = ae[StageSlot]?
                ae << slot.copy_with(offset_x: 28_f32, socket_glow: 1.25_f32)
              end
            end

            if outcome.resistance_delta < 0 && (oe = opp_entity)
              if slot = oe[StageSlot]?
                oe << slot.copy_with(flash: 1.0_f32)
                val = outcome.resistance_delta.abs
                col = outcome.joint_name ? GOLD : TEAL
                w.spawn(
                  DamagePopup.new(val.to_s, slot.base_x - 16_f32, slot.base_y - 190_f32, col),
                  StageVisual.new,
                )
              end
            end

            if (outcome.mood_after.sympathetic? || outcome.mood_after.defused?) && (oe = opp_entity)
              w.emit(SP::PlayAnimation.new(oe, "sympathetic", loop: true))
              if slot = oe[StageSlot]?
                oe << slot.copy_with(socket_glow: 1.65_f32)
              end
            end
          end
        end

        # React to Spine timeline AnimationEvents emitted by Garnet::Spine::Scene::Plugin.
        world.schedule.add(:update, order: 15, name: "tideweave.arena.spine_events") do |w, _|
          w.events(SP::AnimationEvent) do |ev|
            case ev.name
            when "hit", "impact"
              if opp = Encounter.find_opponent(w)
                if slot = opp[0][StageSlot]?
                  opp[0] << slot.copy_with(flash: 1.0_f32)
                end
              end
            when "link", "prism", "ember", "chime"
              if !ev.entity.dead? && (slot = ev.entity[StageSlot]?)
                ev.entity << slot.copy_with(socket_glow: 1.5_f32)
              end
            end
          end
        end

        # Decay spring offsets/glows and synchronize Transforms + 2D VFX Drawables
        # before Scene::Plugin extracts the world.
        world.schedule.add(:post_update, order: -20, name: "tideweave.arena.stage_sync") do |w, dt|
          ribbon = w.resource?(Encounter::TurnRibbon)
          next unless ribbon && ribbon.active?

          stage_time += dt
          screen = w.resource?(Garnet::Scene::Screen)
          sw = screen && screen.width > 0 ? screen.width.to_f32 : 1280_f32
          sh = screen && screen.height > 0 ? screen.height.to_f32 : 800_f32
          s = {sw / 1280_f32, sh / 800_f32}.min

          opp_sympathetic = Encounter.find_opponent(w).try(&.[2].sympathetic?) || false

          # 1. Update combatant stage transforms & spring damping
          w.query(Encounter::Combatant, StageSlot) do |entity, combatant, slot|
            next if entity.dead?
            next_ox = slot.offset_x * (1_f32 - {dt * 4.5_f32, 1_f32}.min)
            next_flash = {slot.flash - dt * 2.8_f32, 0_f32}.max
            target_glow = (!combatant.party? && opp_sympathetic) ? 1.5_f32 : 0.45_f32
            next_glow = slot.socket_glow + (target_glow - slot.socket_glow) * {dt * 3.5_f32, 1_f32}.min
            updated = slot.copy_with(offset_x: next_ox, flash: next_flash, socket_glow: next_glow)
            entity << updated

            sc = updated.scale * s
            entity << S::Transform.new(
              x: (updated.base_x + updated.offset_x) * s,
              y: updated.base_y * s,
              scale_x: sc,
              scale_y: -sc,
            )
          end

          # 2. Update grounded contact shadow entities
          dead_shadows = [] of Garnet::Entity
          w.query(ShadowLink) do |entity, link|
            next if entity.dead?
            owner = link.combatant
            if owner.dead? || !(slot = owner[StageSlot]?) || !(combatant = owner[Encounter::Combatant]?)
              dead_shadows << entity
              next
            end
            cx = (slot.base_x + slot.offset_x) * s
            cy = (slot.base_y - 4_f32) * s
            rx = slot.shadow_rx * s
            ry = slot.shadow_ry * s
            active_turn = (combatant.id == ribbon.active_actor_id)
            pic = G::Drawing.record do |canvas|
              shadow = VP::Path.build do |p|
                p.move_to(cx - rx, cy)
                p.quadratic_to(cx - rx, cy - ry, cx, cy - ry)
                p.quadratic_to(cx + rx, cy - ry, cx + rx, cy)
                p.quadratic_to(cx + rx, cy + ry, cx, cy + ry)
                p.quadratic_to(cx - rx, cy + ry, cx - rx, cy)
                p.close
              end
              canvas.fill(shadow, paint: Color.new(0.02_f32, 0.04_f32, 0.07_f32, 0.42_f32))
              if active_turn
                pulse = 0.55_f32 + 0.30_f32 * ::Math.sin(stage_time * 4.5_f32).to_f32
                canvas.stroke(shadow, paint: Color.new(0.96_f32, 0.82_f32, 0.42_f32, pulse), style: VP::Stroke.new(2.0_f32 * s))
              end
            end
            entity << G::Components::Picture.new(pic)
          end
          dead_shadows.each(&.kill!)

          # 3. Update bone-socket glow & calmed Sea-Glass crystal on socket child entities
          w.query(SocketGlow) do |entity, glow|
            next if entity.dead? || glow.owner.dead?
            slot = glow.owner[StageSlot]? || next
            combatant = glow.owner[Encounter::Combatant]? || next
            show_glow = combatant.party? || opp_sympathetic || slot.flash > 0.05_f32
            pic = G::Drawing.record do |canvas|
              if show_glow
                rad = (18_f32 + 16_f32 * slot.socket_glow) / {slot.scale, 0.1_f32}.max
                col = Color.new(glow.color.red, glow.color.green, glow.color.blue,
                  (0.45_f32 * slot.socket_glow).clamp(0_f32, 0.90_f32))
                canvas.effects(glow_blur) do
                  canvas.fill(VP::Path.circle(0_f32, 0_f32, rad), paint: col)
                end
                canvas.fill(VP::Path.circle(0_f32, 0_f32, rad * 0.38_f32),
                  paint: Color.new(1_f32, 0.98_f32, 0.90_f32, (0.55_f32 * slot.socket_glow).clamp(0_f32, 0.92_f32)))
              end
              if !combatant.party? && opp_sympathetic
                pulse = 0.88_f32 + 0.12_f32 * ::Math.sin(stage_time * 4.0_f32).to_f32
                inv = 1_f32 / {slot.scale, 0.1_f32}.max
                gem = VP::Path.build do |p|
                  p.move_to(0_f32, -22_f32 * inv * pulse)
                  p.line_to(15_f32 * inv * pulse, 0_f32)
                  p.line_to(0_f32, 22_f32 * inv * pulse)
                  p.line_to(-15_f32 * inv * pulse, 0_f32)
                  p.close
                end
                canvas.fill(gem, paint: Color.new(0.58_f32, 1_f32, 0.90_f32, 0.92_f32))
                canvas.stroke(gem, paint: Color.new(1_f32, 0.98_f32, 0.85_f32, 0.95_f32), style: VP::Stroke.new(2.0_f32 * inv))
              end
            end
            entity << G::Components::Picture.new(pic)
          end

          # 4. Advance and render active Joint Turn WeaveBeam entities (blurred halation + crisp inner rays + starburst)
          expired = [] of Garnet::Entity
          w.query(WeaveBeam) do |entity, beam|
            next if entity.dead?
            next_beam = beam.advance(dt)
            if next_beam.remaining <= 0_f32
              expired << entity
              next
            end
            entity << next_beam
            a_pos = socket_position(w, next_beam.actor_id, s)
            b_pos = socket_position(w, next_beam.partner_id, s)
            t_pos = socket_position(w, next_beam.target_id, s)
            alpha = (next_beam.remaining / 1.4_f32).clamp(0_f32, 1_f32)
            mid_x = (a_pos[0] + b_pos[0]) * 0.5_f32 + 55_f32 * s
            mid_y = (a_pos[1] + b_pos[1]) * 0.5_f32 - 42_f32 * s

            pic = G::Drawing.record do |canvas|
              canvas.blend(G::BlendMode::Additive) do
                arc = VP::Path.build do |p|
                  p.move_to(a_pos[0], a_pos[1])
                  p.quadratic_to(mid_x, mid_y, b_pos[0], b_pos[1])
                end
                ray1 = VP::Path.build do |p|
                  p.move_to(mid_x, mid_y)
                  p.quadratic_to((mid_x + t_pos[0]) * 0.5_f32, mid_y - 72_f32 * s, t_pos[0], t_pos[1])
                end
                ray2 = VP::Path.build do |p|
                  p.move_to(mid_x, mid_y)
                  p.quadratic_to((mid_x + t_pos[0]) * 0.5_f32, mid_y + 24_f32 * s, t_pos[0], t_pos[1])
                end
                # Soft Gaussian-blurred outer halation
                canvas.effects(beam_blur) do
                  canvas.stroke(arc, paint: Color.new(1_f32, 0.86_f32, 0.36_f32, alpha * 0.85_f32), style: VP::Stroke.new(14_f32 * s))
                  canvas.stroke(ray1, paint: Color.new(0.24_f32, 0.94_f32, 0.86_f32, alpha * 0.88_f32), style: VP::Stroke.new(16_f32 * s))
                  canvas.stroke(ray2, paint: Color.new(1.0_f32, 0.72_f32, 0.28_f32, alpha * 0.82_f32), style: VP::Stroke.new(12_f32 * s))
                  canvas.fill(VP::Path.circle(t_pos[0], t_pos[1], 52_f32 * s * alpha),
                    paint: Color.new(1_f32, 0.84_f32, 0.40_f32, alpha * 0.78_f32))
                end
                # Crisp unblurred core filaments + starburst sparks
                canvas.stroke(arc, paint: Color.new(1_f32, 0.96_f32, 0.76_f32, alpha * 0.95_f32), style: VP::Stroke.new(3.5_f32 * s))
                canvas.stroke(ray1, paint: Color.new(0.76_f32, 1.0_f32, 0.96_f32, alpha * 0.95_f32), style: VP::Stroke.new(4.0_f32 * s))
                canvas.stroke(ray2, paint: Color.new(1.0_f32, 0.92_f32, 0.68_f32, alpha * 0.92_f32), style: VP::Stroke.new(3.0_f32 * s))
                canvas.fill(VP::Path.circle(t_pos[0], t_pos[1], 18_f32 * s * alpha),
                  paint: Color.new(1_f32, 0.98_f32, 0.88_f32, alpha * 0.95_f32))
                6.times do |k|
                  ang = stage_time * 2.2_f32 + k * (::Math::PI.to_f32 / 3_f32)
                  len = (34_f32 + (k.even? ? 22_f32 : 8_f32)) * s * alpha
                  spark = VP::Path.build do |p|
                    p.move_to(t_pos[0] + ::Math.cos(ang).to_f32 * 8_f32 * s, t_pos[1] + ::Math.sin(ang).to_f32 * 8_f32 * s)
                    p.line_to(t_pos[0] + ::Math.cos(ang).to_f32 * len, t_pos[1] + ::Math.sin(ang).to_f32 * len)
                  end
                  canvas.stroke(spark, paint: Color.new(1_f32, 0.96_f32, 0.80_f32, alpha * 0.90_f32), style: VP::Stroke.new(2.5_f32 * s))
                end
              end
            end
            entity << G::Components::Picture.new(pic)
          end
          expired.each(&.kill!)

          # 5. Advance and render rising JRPG DamagePopup entities
          dead_popups = [] of Garnet::Entity
          w.query(DamagePopup) do |entity, pop|
            next if entity.dead?
            next_pop = pop.advance(dt)
            if next_pop.remaining <= 0_f32
              dead_popups << entity
              next
            end
            entity << next_pop
            t = 1_f32 - (next_pop.remaining / {next_pop.duration, 0.01_f32}.max)
            rise = 54_f32 * (1_f32 - (1_f32 - t) * (1_f32 - t))
            alpha = (next_pop.remaining / 0.45_f32).clamp(0_f32, 1_f32)
            px = next_pop.x * s
            py = (next_pop.y - rise) * s
            fsize = (42_f32 * s).clamp(18_f32, 64_f32)
            para = Garnet::Text::Paragraph.layout(next_pop.text, popup_family, Garnet::Text::ParagraphStyle.new(fsize, 220_f32))
            fg_col = Color.new(next_pop.color.red, next_pop.color.green, next_pop.color.blue, alpha)
            sh_col = Color.new(0.03_f32, 0.06_f32, 0.12_f32, alpha * 0.85_f32)
            pic = G::Drawing.record do |canvas|
              canvas.save do
                canvas.translate(px + 3_f32 * s, py + 3_f32 * s)
                canvas.draw(para.drawing(sh_col))
              end
              canvas.save do
                canvas.translate(px, py)
                canvas.draw(para.drawing(fg_col))
              end
            end
            entity << G::Components::Picture.new(pic)
          end
          dead_popups.each(&.kill!)
        end
      end

      private def socket_position(world : Garnet::World, actor_id : String, s : Float32) : Tuple(Float32, Float32)
        if found = Encounter.find_combatant(world, actor_id)
          entity = found[0]
          world.query(SocketGlow) do |sock_entity, glow|
            next if sock_entity.dead? || glow.owner != entity
            wx, wy = Garnet::Scene.new.world_position(sock_entity)
            return {wx, wy} if wx != 0_f32 || wy != 0_f32
          end
          if slot = entity[StageSlot]?
            return {(slot.base_x + slot.offset_x) * s, (slot.base_y - 140_f32) * s}
          end
        end
        {640_f32 * s, 400_f32 * s}
      end
    end
  end
end
