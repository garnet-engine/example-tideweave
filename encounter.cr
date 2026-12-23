require "garnet-ecs"
require "garnet-scene-data"

module Garnet::Examples::Tideweave
  # Pure ECS Convictions & Defusal encounter model.
  #
  # Every combatant is a `Garnet::Entity` carrying data components (`Combatant`,
  # `Vitality`, `Composure`, `Conviction`, `PerspectiveLoadout`). All combat
  # rules, turn order, and mood transitions execute inside scheduled ECS systems
  # driven by typed `World` events (`StartEncounterEvent`, `BattleCommandEvent`,
  # `ActionOutcomeEvent`, `ResetEncounterEvent`, `ExitEncounterEvent`).
  module Encounter
    enum Mood
      Agitated
      Wavering
      Sympathetic
      Defused
    end

    enum ActionKind
      Strike
      Perspective
      JointLink
      OfferPeace
    end

    record JointWeave, id : String, name : String, partners : Tuple(String, String),
      description : String, resistance_power : Int32, poise_damage : Int32, composure_restore : Int32

    record RibbonSlot, actor_id : String, name : String, party : Bool, linked : Bool

    # A Perspective: a skill the party learns by listening, usable in
    # encounters and Battles of Conviction. The rows live in
    # `data/perspectives.json`, a data table edited in the editor's Data mode.
    @[SceneData::Data(id: "tideweave.perspective", label: "Perspective",
      description: "A skill the party learns by listening, usable in encounters and Battles of Conviction")]
    struct PerspectiveSkill
      include SceneData::Authored

      @[SceneData::Property(label: "Name")]
      getter name : String

      @[SceneData::Property(label: "Origin", doc: "The people the Perspective was learned from")]
      getter origin : String

      @[SceneData::Property(label: "Description")]
      getter description : String

      @[SceneData::Property(min: 0, max: 100, label: "Resistance power", doc: "Resistance removed from the opponent")]
      getter resistance_power : Int32

      @[SceneData::Property(min: 0, max: 100, label: "Composure restore", doc: "Composure the user regains")]
      getter composure_restore : Int32

      @[SceneData::Property(min: 0, max: 100, label: "Poise bonus", doc: "Extra Resistance removed while the opponent is staggered")]
      getter poise_bonus : Int32

      def initialize(@name, @origin, @description, @resistance_power, @composure_restore, @poise_bonus)
      end
    end

    # The Perspectives table, compiled in so every target loads it without
    # the project directory.
    PERSPECTIVE_DATA = {{ read_file("#{__DIR__}/data/perspectives.json") }}
    PERSPECTIVES     = SceneData::Registry.new.load_table(PERSPECTIVE_DATA, PerspectiveSkill)

    JOINT_WEAVES = {
      {"koa", "nerea"} => JointWeave.new(
        id: "sun_net_refraction",
        name: "Sun-Net Refraction",
        partners: {"koa", "nerea"},
        description: "Koa casts a glowing Tali-Cord net while Nerea refracts golden sun-rings through every knot.",
        resistance_power: 46,
        poise_damage: 45,
        composure_restore: 12
      ),
      {"nerea", "bram"} => JointWeave.new(
        id: "prism_censer",
        name: "Prism-Censer Chorus",
        partners: {"nerea", "bram"},
        description: "Bram's ember incense catches Nerea's prism beam, filling the cove with warm calming light.",
        resistance_power: 42,
        poise_damage: 30,
        composure_restore: 26
      ),
      {"koa", "bram"} => JointWeave.new(
        id: "cord_and_ember",
        name: "Cord & Ember Knot",
        partners: {"koa", "bram"},
        description: "Koa snares the drifting debris while Bram warms the reef waters back to calm.",
        resistance_power: 40,
        poise_damage: 40,
        composure_restore: 18
      ),
    }

    # --- ECS Components ---

    struct Combatant < Garnet::Component
      getter id : String
      getter name : String
      getter role : String
      getter? party : Bool
      getter gift_name : String

      def initialize(@id : String, @name : String, @role : String = "", *,
                     @party : Bool = true, @gift_name : String = "")
      end
    end

    struct Vitality < Garnet::Component
      getter current : Int32
      getter max : Int32

      def initialize(@current : Int32, @max : Int32 = @current)
      end

      def ratio : Float32
        @max > 0 ? (@current.to_f32 / @max.to_f32).clamp(0_f32, 1_f32) : 0_f32
      end
    end

    struct Composure < Garnet::Component
      getter current : Int32
      getter max : Int32

      def initialize(@current : Int32, @max : Int32 = @current)
      end

      def ratio : Float32
        @max > 0 ? (@current.to_f32 / @max.to_f32).clamp(0_f32, 1_f32) : 0_f32
      end

      def with_delta(delta : Int32) : Tuple(Composure, Int32)
        next_val = (@current + delta).clamp(0, @max)
        {Composure.new(next_val, @max), next_val - @current}
      end
    end

    struct Conviction < Garnet::Component
      getter resistance : Int32
      getter max_resistance : Int32
      getter poise : Int32
      getter max_poise : Int32
      getter mood : Mood

      def initialize(@resistance : Int32, @max_resistance : Int32,
                     @poise : Int32, @max_poise : Int32,
                     @mood : Mood = Mood::Agitated)
      end

      def staggered? : Bool
        @poise <= 0
      end

      def sympathetic? : Bool
        @mood.sympathetic? || @mood.defused?
      end

      def defused? : Bool
        @mood.defused?
      end

      def resistance_ratio : Float32
        @max_resistance > 0 ? (@resistance.to_f32 / @max_resistance.to_f32).clamp(0_f32, 1_f32) : 0_f32
      end

      def poise_ratio : Float32
        @max_poise > 0 ? (@poise.to_f32 / @max_poise.to_f32).clamp(0_f32, 1_f32) : 0_f32
      end

      def compute_mood : Mood
        return @mood if @mood.defused?
        if @resistance <= 0
          Mood::Sympathetic
        elsif @resistance <= (@max_resistance * 45) // 100 || staggered?
          Mood::Wavering
        else
          Mood::Agitated
        end
      end

      def copy_with(*, resistance : Int32 = @resistance, poise : Int32 = @poise, mood : Mood = @mood) : Conviction
        Conviction.new(
          resistance.clamp(0, @max_resistance),
          @max_resistance,
          poise.clamp(0, @max_poise),
          @max_poise,
          mood,
        )
      end
    end

    struct PerspectiveLoadout < Garnet::Component
      getter skill : PerspectiveSkill

      def initialize(@skill : PerspectiveSkill)
      end
    end

    # --- Typed World Events ---

    record StartEncounterEvent, encounter_id : String = "coral_reef_snapper"
    record ExitEncounterEvent
    record ResetEncounterEvent
    record BattleCommandEvent, action : ActionKind
    record ActionOutcomeEvent, actor_id : String, partner_id : String?, action : ActionKind,
      label : String, resistance_delta : Int32, poise_delta : Int32, composure_delta : Int32,
      joint_name : String?, mood_after : Mood, banner : String, animation : String

    # --- World Resource (Turn Order & Active Encounter State) ---

    class TurnRibbon
      INITIAL_QUEUE  = ["koa", "nerea", "reef_snapper", "bram", "koa", "nerea"]
      INITIAL_BANNER = "The Reef-Snapper thrashes against snagged cable — lower its Poise or Link a Joint Turn to calm it!"

      property? active : Bool = false
      property encounter_id : String? = nil
      property queue : Array(String) = INITIAL_QUEUE.dup
      property linked_partner_id : String? = nil
      property turn_number : Int32 = 1
      property pending_opponent_timer : Float32 = 0_f32
      getter last_banner : String = INITIAL_BANNER
      getter banner_key : String? = "battle.banner"
      getter banner_args = {} of String => String

      def last_banner=(@last_banner : String)
        @banner_key = nil
        @banner_args.clear
      end

      getter log = [INITIAL_BANNER]
      getter encounter_log = [] of String

      def active_actor_id : String
        @queue.first? || "koa"
      end

      def reset_queue! : Nil
        @queue = INITIAL_QUEUE.dup
        @linked_partner_id = nil
        @turn_number = 1
        @pending_opponent_timer = 0_f32
        @last_banner = INITIAL_BANNER
        @banner_key = "battle.banner"
        @banner_args.clear
        @log.clear
        @log << INITIAL_BANNER
      end

      def record_banner(banner : String, @banner_key : String? = nil, @banner_args = {} of String => String) : Nil
        @last_banner = banner
        @log << banner
        @log.shift if @log.size > 16
      end

      def advance!(actor_id : String) : Nil
        @queue.shift unless @queue.empty?
        @queue << actor_id
        @turn_number += 1
      end

      def consume_joint!(first_id : String, second_id : String) : Nil
        @queue.shift unless @queue.empty?
        if idx = @queue.index(second_id)
          @queue.delete_at(idx)
        end
        @queue << first_id
        @queue << second_id
        @turn_number += 1
      end
    end

    # Pure helper queries over `World` entities (stateless, composable by any system).
    def self.find_combatant(world : Garnet::World, id : String) : Tuple(Garnet::Entity, Combatant)?
      found : Tuple(Garnet::Entity, Combatant)? = nil
      world.query(Combatant) do |e, c|
        next if e.dead?
        if c.id == id
          found = {e, c}
          break
        end
      end
      found
    end

    def self.find_opponent(world : Garnet::World) : Tuple(Garnet::Entity, Combatant, Conviction)?
      found : Tuple(Garnet::Entity, Combatant, Conviction)? = nil
      world.query(Combatant, Conviction) do |e, c, conv|
        next if e.dead? || c.party?
        found = {e, c, conv}
        break
      end
      found
    end

    def self.party_entities(world : Garnet::World) : Array(Tuple(Garnet::Entity, Combatant))
      list = [] of Tuple(Garnet::Entity, Combatant)
      world.query(Combatant) do |e, c|
        list << {e, c} if !e.dead? && c.party?
      end
      list
    end

    def self.linkable_partner(world : Garnet::World, ribbon : TurnRibbon) : Tuple(Garnet::Entity, Combatant)?
      current = find_combatant(world, ribbon.active_actor_id)
      return nil unless current && current[1].party?
      ribbon.queue.skip(1).each do |slot_id|
        next if slot_id == current[1].id
        if ally = find_combatant(world, slot_id)
          return ally if ally[1].party?
        end
      end
      nil
    end

    def self.joint_weave_for(a : String, b : String) : JointWeave
      JOINT_WEAVES[{a, b}]? || JOINT_WEAVES[{b, a}]? || JOINT_WEAVES[{"koa", "nerea"}]
    end

    def self.ribbon_slots(world : Garnet::World, ribbon : TurnRibbon) : Array(RibbonSlot)
      partner = linkable_partner(world, ribbon)
      current = find_combatant(world, ribbon.active_actor_id)
      active_is_party = !!(current && current[1].party?)
      ribbon.queue.first(6).map_with_index do |id, idx|
        if found = find_combatant(world, id)
          c = found[1]
          if c.party?
            linked = (ribbon.linked_partner_id == id) || (idx == 0 && !ribbon.linked_partner_id.nil?) ||
                     (idx == 1 && partner && partner[1].id == id && active_is_party)
            RibbonSlot.new(id, c.name, true, !!linked)
          else
            RibbonSlot.new(id, "Snapper", false, false)
          end
        else
          RibbonSlot.new(id, id, false, false)
        end
      end
    end

    # Swappable ECS plugin owning encounter lifecycle, turn resolution, and
    # reactive conviction mood transitions.
    class Plugin
      include Garnet::Plugin

      def build(world : Garnet::World) : Nil
        ribbon = world.resource(TurnRibbon) { TurnRibbon.new }

        # System 1: Spawn / reset / teardown combatant entities on lifecycle events.
        world.schedule.add(:update, order: -10, name: "tideweave.encounter.lifecycle") do |w, _|
          w.events(ExitEncounterEvent) do |_|
            teardown_combatants(w)
            ribbon.active = false
          end

          w.events(StartEncounterEvent) do |ev|
            ribbon.encounter_id = ev.encounter_id
            ribbon.encounter_log << ev.encounter_id
            unless ribbon.active? && Encounter.find_opponent(w)
              teardown_combatants(w)
              spawn_encounter_entities(w)
              ribbon.reset_queue!
            end
            ribbon.active = true
          end

          w.events(ResetEncounterEvent) do |_|
            next unless ribbon.active?
            reset_combatants(w)
            ribbon.reset_queue!
          end
        end

        # System 2: Resolve BattleCommandEvents and opponent turn timer against ECS components.
        world.schedule.add(:update, order: 0, name: "tideweave.encounter.commands") do |w, dt|
          next unless ribbon.active?

          if ribbon.pending_opponent_timer > 0_f32
            ribbon.pending_opponent_timer -= dt
            if ribbon.pending_opponent_timer <= 0_f32
              ribbon.pending_opponent_timer = 0_f32
              resolve_opponent_turn(w, ribbon)
            end
          end

          w.events(BattleCommandEvent) do |cmd|
            resolve_command(w, ribbon, cmd.action)
          end
        end

        # System 3: Reactive mood sync — keeps Conviction#mood consistent with resistance & poise.
        world.schedule.add(:update, order: 5, name: "tideweave.encounter.mood") do |w, _|
          next unless ribbon.active?
          w.query(Conviction) do |entity, conv|
            next if entity.dead?
            computed = conv.compute_mood
            if computed != conv.mood
              entity << conv.copy_with(mood: computed)
            end
          end
        end
      end

      private def spawn_encounter_entities(world : Garnet::World) : Nil
        world.spawn(
          Combatant.new("nerea", "Nerea", "Prism-Keeper", party: true),
          Vitality.new(88, 88),
          Composure.new(110, 110),
          PerspectiveLoadout.new(PERSPECTIVES["echo_listening"]),
        )
        world.spawn(
          Combatant.new("bram", "Bram", "Hearth Mediator", party: true),
          Vitality.new(112, 112),
          Composure.new(105, 105),
          PerspectiveLoadout.new(PERSPECTIVES["hearth_warmth"]),
        )
        world.spawn(
          Combatant.new("koa", "Koa", "Tali Weaver", party: true),
          Vitality.new(100, 100),
          Composure.new(100, 100),
          PerspectiveLoadout.new(PERSPECTIVES["shared_water"]),
        )
        world.spawn(
          Combatant.new("reef_snapper", "Coral Reef-Snapper", "Tangled in Dredge-Net",
            party: false, gift_name: "Sun-Washed Sea-Glass"),
          Conviction.new(100, 100, 60, 60, Mood::Agitated),
        )
      end

      private def reset_combatants(world : Garnet::World) : Nil
        world.query(Vitality) { |e, v| e << Vitality.new(v.max, v.max) unless e.dead? }
        world.query(Composure) { |e, c| e << Composure.new(c.max, c.max) unless e.dead? }
        world.query(Conviction) { |e, c| e << Conviction.new(c.max_resistance, c.max_resistance, c.max_poise, c.max_poise, Mood::Agitated) unless e.dead? }
      end

      private def teardown_combatants(world : Garnet::World) : Nil
        to_kill = [] of Garnet::Entity
        world.query(Combatant) { |e, _| to_kill << e unless e.dead? }
        to_kill.each(&.kill!)
      end

      private def resolve_command(world : Garnet::World, ribbon : TurnRibbon, action : ActionKind) : Nil
        opp_tuple = Encounter.find_opponent(world) || return
        opp_entity, opp_info, opp_conv = opp_tuple

        if opp_conv.defused?
          banner = "Defused! The Reef-Snapper gifts #{opp_info.gift_name}. Press R to replay."
          ribbon.record_banner(banner, "banner.peace")
          world.emit(ActionOutcomeEvent.new("koa", nil, ActionKind::OfferPeace, "Peace Made",
            0, 0, 0, nil, Mood::Defused, banner, "peace"))
          return
        end

        active = Encounter.find_combatant(world, ribbon.active_actor_id)
        if active.nil? || !active[1].party?
          ribbon.pending_opponent_timer = 0_f32
          resolve_opponent_turn(world, ribbon)
          return
        end

        actor_entity, actor = active
        outcome = case action
                  in .strike?
                    poise_dmg = 32
                    res_dmg = opp_conv.staggered? ? 24 : 16
                    updated = opp_conv.copy_with(
                      poise: opp_conv.poise - poise_dmg,
                      resistance: opp_conv.resistance - res_dmg,
                    )
                    next_mood = updated.compute_mood
                    opp_entity << updated.copy_with(mood: next_mood)
                    anim = case actor.id
                           when "koa"   then "attack"
                           when "nerea" then "chime_strike"
                           else              "deflect"
                           end
                    banner = if updated.staggered?
                               "#{actor.name} loosens the snagged line! Poise STAGGERED — Perspectives now hit deeper!"
                             else
                               "#{actor.name} deflects the claw safely! Poise -#{poise_dmg}, Resistance -#{res_dmg}."
                             end
                    ribbon.advance!(actor.id)
                    ActionOutcomeEvent.new(actor.id, nil, action, "Deflect & Loosen",
                      -res_dmg, -poise_dmg, 0, nil, next_mood, banner, anim)
                  in .perspective?
                    skill = actor_entity[PerspectiveLoadout].skill
                    bonus = opp_conv.staggered? ? skill.poise_bonus : 0
                    res_dmg = skill.resistance_power + bonus
                    updated = opp_conv.copy_with(resistance: opp_conv.resistance - res_dmg)
                    next_mood = updated.compute_mood
                    opp_entity << updated.copy_with(mood: next_mood)
                    next_comp, healed = actor_entity[Composure].with_delta(skill.composure_restore)
                    actor_entity << next_comp
                    banner = if next_mood.sympathetic?
                               "#{actor.name} invokes '#{skill.name}'! The Reef-Snapper calms into a SYMPATHETIC STATE!"
                             else
                               "#{actor.name} shares '#{skill.name}' (#{skill.origin}): Resistance -#{res_dmg}, Composure +#{healed}."
                             end
                    ribbon.advance!(actor.id)
                    ActionOutcomeEvent.new(actor.id, nil, action, skill.name,
                      -res_dmg, 0, healed, nil, next_mood, banner, "listen")
                  in .joint_link?
                    partner_tuple = Encounter.linkable_partner(world, ribbon) ||
                                    Encounter.party_entities(world).find { |(_, c)| c.id != actor.id }.not_nil!
                    partner = partner_tuple[1]
                    weave = Encounter.joint_weave_for(actor.id, partner.id)
                    ribbon.linked_partner_id = partner.id
                    updated = opp_conv.copy_with(
                      poise: opp_conv.poise - weave.poise_damage,
                      resistance: opp_conv.resistance - weave.resistance_power,
                    )
                    next_mood = updated.compute_mood
                    opp_entity << updated.copy_with(mood: next_mood)
                    Encounter.party_entities(world).each do |(pe, _)|
                      next_comp, _ = pe[Composure].with_delta(weave.composure_restore)
                      pe << next_comp
                    end
                    banner = "JOINT TURN: #{weave.name.upcase}! #{actor.name} + #{partner.name} harmonize — Resistance -#{weave.resistance_power}!"
                    ribbon.consume_joint!(actor.id, partner.id)
                    ActionOutcomeEvent.new(actor.id, partner.id, action, weave.name,
                      -weave.resistance_power, -weave.poise_damage, weave.composure_restore,
                      weave.name, next_mood, banner, "weave_link")
                  in .offer_peace?
                    if opp_conv.mood.sympathetic? || opp_conv.resistance <= 20
                      opp_entity << opp_conv.copy_with(resistance: 0, poise: 0, mood: Mood::Defused)
                      ribbon.linked_partner_id = nil
                      banner = "DEFUSED IN PEACE! The Reef-Snapper sheds the dredge cable and offers #{opp_info.gift_name}!"
                      ActionOutcomeEvent.new(actor.id, nil, action, "Offer Peace",
                        0, 0, 15, nil, Mood::Defused, banner, "peace")
                    else
                      res_dmg = 14
                      updated = opp_conv.copy_with(resistance: opp_conv.resistance - res_dmg)
                      next_mood = updated.compute_mood
                      opp_entity << updated.copy_with(mood: next_mood)
                      banner = "#{actor.name} lowers their stance in calm outreach (Resistance -#{res_dmg}). Lower Resistance to 0 to Defuse!"
                      ribbon.advance!(actor.id)
                      ActionOutcomeEvent.new(actor.id, nil, action, "Calm Outreach",
                        -res_dmg, 0, 8, nil, next_mood, banner, "idle")
                    end
                  end

        key = case action
              in .strike?      then opp_entity[Conviction].staggered? ? "banner.stagger" : "banner.strike"
              in .perspective? then outcome.mood_after.sympathetic? ? "banner.ready" : "banner.skill"
              in .joint_link?  then "banner.joint"
              in .offer_peace? then outcome.mood_after.defused? ? "banner.peace" : "banner.calm"
              end
        ribbon.record_banner(outcome.banner, key, {
          "actor" => actor.id, "poise" => outcome.poise_delta.to_s,
          "res" => outcome.resistance_delta.to_s, "cp" => outcome.composure_delta.to_s,
        })
        world.emit(outcome)

        # Schedule opponent auto-turn when the ribbon lands on an opponent slot.
        next_actor = Encounter.find_combatant(world, ribbon.active_actor_id)
        if (!next_actor || !next_actor[1].party?) && !outcome.mood_after.defused?
          ribbon.pending_opponent_timer = 0.85_f32
        end
      end

      private def resolve_opponent_turn(world : Garnet::World, ribbon : TurnRibbon) : Nil
        opp_tuple = Encounter.find_opponent(world) || return
        opp_entity, opp_info, opp_conv = opp_tuple
        party = Encounter.party_entities(world)
        return if party.empty?

        ribbon.linked_partner_id = nil
        if opp_conv.mood.sympathetic?
          banner = "The Reef-Snapper holds still, watching Koa's steady hands... Ready to Offer Peace [4]!"
          ribbon.advance!(opp_info.id)
          ribbon.record_banner(banner, "banner.ready")
          world.emit(ActionOutcomeEvent.new(opp_info.id, nil, ActionKind::OfferPeace, "Hesitates",
            0, 0, 0, nil, opp_conv.mood, banner, "sympathetic"))
          return
        end

        if opp_conv.staggered?
          opp_entity << opp_conv.copy_with(poise: (opp_conv.max_poise * 50) // 100)
        end

        target_entity, target = party[ribbon.turn_number % party.size]
        next_comp, delta = target_entity[Composure].with_delta(-14)
        target_entity << next_comp
        comp_loss = delta.abs
        banner = "Reef-Snapper snaps wildly in panic! #{target.name}'s Composure -#{comp_loss}."
        ribbon.advance!(opp_info.id)
        ribbon.record_banner(banner, "banner.snap", {"actor" => target.id, "cp" => comp_loss.to_s})
        world.emit(ActionOutcomeEvent.new(opp_info.id, nil, ActionKind::Strike, "Coral Thrash",
          0, 0, -comp_loss, nil, opp_conv.mood, banner, "lunge"))
      end
    end
  end
end
