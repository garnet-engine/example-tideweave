require "garnet-scene-data/runtime"
require "garnet-scene/world3d"
require "garnet-physics3d-scene/scene_data"
require "./encounter"
require "./ocean"
require "./sailing"
require "./swimming"

module Garnet::Examples::Tideweave
  # Thin resource capturing dialogue lines triggered by `tideweave.dialogue` actions.
  class DialogueLog
    property last_speaker : String? = nil
    property last_line : String? = nil
    getter entries = [] of String

    def record(speaker : String, line : String) : Nil
      @last_speaker = speaker
      @last_line = line
      @entries << "#{speaker}: #{line}"
    end
  end

  # Declarative trigger handler invoked by `garnet.trigger_zone` nodes in
  # `scenes/baloa_cove.json` and `scenes/solis_vela.json`.
  @[Garnet::SceneData::Action(slot: Garnet::SceneData::Triggers::EVENT, id: "tideweave.dialogue", version: 1,
    label: "Show Dialogue", category: "Narrative",
    description: "Display a speaker's line as a 3D floating callout and record it in DialogueLog")]
  struct DialogueAction
    include Garnet::SceneData::Authored

    @[Garnet::SceneData::Property(label: "Speaker")]
    getter speaker : String = ""

    @[Garnet::SceneData::Property(label: "Line")]
    getter line : String = ""

    def initialize(@speaker = "", @line = "")
    end

    def call(event : Garnet::SceneData::TriggerEvent) : Nil
      if w = event.world
        w.resource(DialogueLog) { DialogueLog.new }.record(speaker, line)
      end
      event.zone << Garnet::Scene::Components::FloatingPopup.new(
        text: speaker.empty? ? line : "#{speaker}: #{line}",
        color: Garnet::Color.srgb(0.98_f32, 0.94_f32, 0.80_f32),
        lifetime: 3.0_f32,
        rise_speed: 0.9_f32,
        offset: Garnet::Math::Vec3.new(0_f32, 2.2_f32, 0_f32),
      ) unless event.zone.dead?
    end
  end

  # Declarative trigger handler that emits `Encounter::StartEncounterEvent` on the `World`.
  @[Garnet::SceneData::Action(slot: Garnet::SceneData::Triggers::EVENT, id: "tideweave.start_encounter", version: 1,
    label: "Start Encounter", category: "Combat",
    description: "Emit Encounter::StartEncounterEvent to open a Convictions & Defusal encounter")]
  struct StartEncounterAction
    include Garnet::SceneData::Authored

    @[Garnet::SceneData::Property(label: "Encounter ID")]
    getter encounter_id : String = "coral_reef_snapper"

    def initialize(@encounter_id = "coral_reef_snapper")
    end

    def call(event : Garnet::SceneData::TriggerEvent) : Nil
      if w = event.world
        w.emit(Encounter::StartEncounterEvent.new(encounter_id))
      end
    end
  end

  # Composes Tideweave's ECS plugins (`Encounter::Plugin`, optional `Arena::Plugin`,
  # optional `HUD::Plugin`) and maps keyboard hotkeys directly to World events.
  class Plugin
    include Garnet::Plugin

    # How high a ledge Koa steps up without stopping. Movement is height
    # aware with it set: Koa's capsule collides, so low colliders are stood
    # on and ones overhead don't block. Every solid collider rises at least
    # 1 m above the ground beneath it, so nothing authored as an obstacle
    # becomes a step.
    STEP_CLEARANCE = 0.3_f32

    # The district to switch to from scene *id*.
    def self.other_district(id : String) : String
      id.includes?("solis") ? "tideweave.baloa_cove" : "tideweave.solis_vela"
    end

    def build(world : Garnet::World) : Nil
      world.resource(DialogueLog) { DialogueLog.new }
      world.resource(Garnet::Scene::CollisionWorld3D) { Garnet::Scene::CollisionWorld3D.new }.step_clearance = STEP_CLEARANCE
      world.require_plugin(Encounter::Plugin)
      world.require_plugin(Ocean::Plugin)
      world.require_plugin(Ocean::BuoyancyAndSailingPlugin)
      world.require_plugin(Ocean::SwimmingPlugin)
      {% if Garnet::Examples::Tideweave.has_constant?(:Arena) %}
        world.require_plugin(Arena::Plugin)
      {% end %}
      {% if Garnet::Examples::Tideweave.has_constant?(:HUD) %}
        world.require_plugin(HUD::Plugin)
      {% end %}

      # The districts stream: once one loads, the other is built in the
      # background, so switching with M only adopts it.
      if manager = world.resource?(Garnet::SceneData::SceneManager)
        manager.on_load do |_instance, _document, id|
          other = Plugin.other_district(id)
          manager.preload(other) unless manager.preloaded?(other)
        end
      end

      vista_index = 0
      baloa_vistas = [
        Garnet::Math::Vec3.new(-56.5_f32, 1.18_f32, 16.5_f32),
        Garnet::Math::Vec3.new(-2.0_f32, 0.35_f32, 8.5_f32),
        Garnet::Math::Vec3.new(-2.5_f32, 6.2_f32, -49.0_f32),
      ]
      solis_vistas = [
        Garnet::Math::Vec3.new(-5.0_f32, 2.2_f32, -6.5_f32),
        Garnet::Math::Vec3.new(8.5_f32, 6.84_f32, -36.0_f32),
        Garnet::Math::Vec3.new(70.5_f32, 4.8_f32, 2.0_f32),
      ]

      world.schedule.add(:update, order: -20, name: "tideweave.hotkeys") do |w, _|
        ribbon = w.resource(Encounter::TurnRibbon)
        in_battle = ribbon.active?

        if devices = w.resource?(Garnet::Input::Devices)
          kb = devices.keyboard
          if kb.pressed?(Garnet::Input::Key::Escape)
            in_battle ? w.emit(Encounter::ExitEncounterEvent.new) : w.exit
          elsif kb.pressed?(Garnet::Input::Key::L)
            w.resource?(Garnet::Scene::AtmosphereController).try &.cycle_mood(w)
          elsif kb.pressed?(Garnet::Input::Key::V) && !in_battle
            mgr = w.resource?(Garnet::SceneData::SceneManager)
            is_solis = (mgr.try(&.active_id) || "").includes?("solis")
            list = is_solis ? solis_vistas : baloa_vistas
            target_pos = list[vista_index % list.size]
            vista_index += 1
            terrain = w.resource?(Garnet::Scene::TerrainSampler)
            gy = terrain.try(&.sample_height(w, target_pos.x, target_pos.z)) || target_pos.y
            pos = Garnet::Math::Vec3.new(target_pos.x, {gy, target_pos.y}.max, target_pos.z)
            w.query(Garnet::Scene::Components::CharacterController3D) do |e, _|
              e << Garnet::Scene::Components::Transform3D.new(position: pos)
            end
          elsif kb.pressed?(Garnet::Input::Key::M)
            w.emit(Encounter::ExitEncounterEvent.new) if in_battle
            vista_index = 0
            if mgr = w.resource?(Garnet::SceneData::SceneManager)
              mgr.load_async(Plugin.other_district(mgr.active_id || ""), additive: false) unless mgr.streaming?
            end
          elsif kb.pressed?(Garnet::Input::Key::B) || kb.pressed?(Garnet::Input::Key::Tab)
            in_battle ? w.emit(Encounter::ExitEncounterEvent.new) : w.emit(Encounter::StartEncounterEvent.new)
          elsif in_battle
            if kb.pressed?(Garnet::Input::Key::Num1)
              w.emit(Encounter::BattleCommandEvent.new(Encounter::ActionKind::Strike))
            elsif kb.pressed?(Garnet::Input::Key::Num2)
              w.emit(Encounter::BattleCommandEvent.new(Encounter::ActionKind::Perspective))
            elsif kb.pressed?(Garnet::Input::Key::Num3) || kb.pressed?(Garnet::Input::Key::J)
              w.emit(Encounter::BattleCommandEvent.new(Encounter::ActionKind::JointLink))
            elsif kb.pressed?(Garnet::Input::Key::Num4) ||
                  kb.pressed?(Garnet::Input::Key::Space) ||
                  kb.pressed?(Garnet::Input::Key::Enter)
              w.emit(Encounter::BattleCommandEvent.new(Encounter::ActionKind::OfferPeace))
            elsif kb.pressed?(Garnet::Input::Key::R)
              w.emit(Encounter::ResetEncounterEvent.new)
            end
          end
        end

        # Pause overworld character locomotion while an encounter is active,
        # while sailing the paraw boat, or while swimming/climbing out of water;
        # hide overworld Koa only during battle.
        in_world = !in_battle
        swimming = w.resource?(Ocean::SwimState).try(&.in_water_mode?) || false
        on_foot = in_world && !w.resource(Ocean::SailingState).boarded? && !swimming
        w.query(Garnet::Scene::Components::CharacterController3D) do |e, ctrl|
          if ctrl.input_enabled? != on_foot
            e << ctrl.copy_with(input_enabled: on_foot)
          end
          vis = e[Garnet::Scene::Components::Visibility]?
          if vis.nil? || vis.visible? != in_world
            e << Garnet::Scene::Components::Visibility.new(in_world)
          end
        end
      end
    end
  end
end
