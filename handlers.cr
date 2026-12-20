require "garnet-scene-data/runtime"
require "garnet-scene/world3d"
require "garnet-physics3d-scene/scene_data"
require "./encounter"
require "./ocean"
require "./sailing"
require "./swimming"
require "./buildings"
require "./archipelago/streaming"
require "./archipelago/persistence"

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
    description: "Display a speaker's line and record it in DialogueLog")]
  struct DialogueAction
    include Garnet::SceneData::Authored

    @[Garnet::SceneData::Property(label: "Speaker")]
    getter speaker : String = ""

    @[Garnet::SceneData::Property(label: "Line")]
    getter line : String = ""

    def initialize(@speaker = "", @line = "")
    end

    def call(event : Garnet::SceneData::TriggerEvent) : Nil
      message = speaker.empty? ? line : "#{speaker}: #{line}"
      if w = event.world
        w.resource(DialogueLog) { DialogueLog.new }.record(speaker, line)
        if w.resource?(Archipelago::State).try(&.active?)
          w.resource(Archipelago::Journal).tell(message)
          return
        end
      end
      event.zone << Garnet::Scene::Components::FloatingPopup.new(
        text: message,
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

    # Returns the area-matched, true character-scale 3D battle arena scene for overworld *id*.
    def self.battle_scene_for(id : String) : String
      id.includes?("solis") ? "tideweave.battle_solis_vela" : "tideweave.battle_baloa_cove"
    end

    def self.battle_scene?(id : String) : Bool
      id.includes?("battle_")
    end

    # Tracks the currently mounted additive 3D battle arena and the suspended overworld root/camera
    # so entering/exiting combat switches cleanly to an area-matched stage without destroying
    # overworld entities (player, boat, NPCs, or active trigger state).
    class BattleStageState
      property mounted_scene_id : String? = nil
      property overworld_root : Garnet::Entity? = nil
      property overworld_camera : Garnet::Entity? = nil
      property saved_camera : Garnet::Scene::Components::ScreenCamera3D? = nil
      property? loading : Bool = false
    end

    private def loadout_input?(world, keyboard)
      {% if Garnet::Examples::Tideweave.has_constant?(:HUD) && Garnet::Examples::Tideweave::HUD.has_constant?(:PerspectiveMenu) %}
        if menu = world.resource?(HUD::PerspectiveMenu)
          if menu.open?
            menu.close if keyboard.pressed?(Garnet::Input::Key::Escape)
            return true
          elsif keyboard.pressed?(Garnet::Input::Key::I)
            menu.open
            return true
          end
        end
      {% end %}
      false
    end

    def build(world : Garnet::World) : Nil
      world.resource(DialogueLog) { DialogueLog.new }
      world.resource(Garnet::Scene::CollisionWorld3D) { Garnet::Scene::CollisionWorld3D.new }.step_clearance = STEP_CLEARANCE
      world.require_plugin(Encounter::Plugin)
      world.require_plugin(Ocean::Plugin)
      world.require_plugin(Ocean::BuoyancyAndSailingPlugin)
      world.require_plugin(Ocean::SwimmingPlugin)
      world.require_plugin(Buildings::Plugin)
      world.require_plugin(Archipelago::Plugin)
      {% if Garnet::Examples::Tideweave.has_constant?(:Arena) %}
        world.require_plugin(Arena::Plugin)
      {% end %}
      {% if Garnet::Examples::Tideweave.has_constant?(:HUD) && Garnet::Examples::Tideweave::HUD.has_constant?(:Plugin) %}
        world.require_plugin(HUD::Plugin)
      {% end %}

      # The districts stream: once an overworld scene loads, preload its sibling
      # district so switching with M only adopts it.
      battle_stage = world.resource(BattleStageState) { BattleStageState.new }
      if manager = world.resource?(Garnet::SceneData::SceneManager)
        manager.on_load do |_instance, _document, id|
          next if Plugin.battle_scene?(id) || id == Archipelago::ID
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
          map_open = !!w.first?(Archipelago::Overworld)
          journal = w.resource(Archipelago::Journal)
          if in_battle && loadout_input?(w, kb)
            # The picker owns input until it closes.
          elsif w.resource(Ocean::SailingState).lost?
            w.exit if kb.pressed?(Garnet::Input::Key::Escape)
          elsif map_open && !in_battle && kb.pressed?(Garnet::Input::Key::M)
            journal.chart_open = !journal.chart_open?
          elsif journal.chart_open? && kb.pressed?(Garnet::Input::Key::Escape)
            journal.chart_open = false
          elsif journal.chart_open?
            unless w.resource(Ocean::SailingState).boarded?
              journal.select(-1) if kb.pressed?(Garnet::Input::Key::Left) || kb.pressed?(Garnet::Input::Key::A)
              journal.select(1) if kb.pressed?(Garnet::Input::Key::Right) || kb.pressed?(Garnet::Input::Key::D)
              journal.toggle_pin if kb.pressed?(Garnet::Input::Key::Enter)
            end
          elsif kb.pressed?(Garnet::Input::Key::Escape)
            in_battle ? w.emit(Encounter::ExitEncounterEvent.new) : w.exit
          elsif kb.pressed?(Garnet::Input::Key::L)
            w.resource?(Garnet::Scene::AtmosphereController).try &.cycle_mood(w)
          elsif kb.pressed?(Garnet::Input::Key::V) && !in_battle && !map_open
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
          elsif !map_open && kb.pressed?(Garnet::Input::Key::M)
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

        # Pause ground controls in battle, aboard and in the water.
        in_world = !in_battle && !w.resource(Ocean::SailingState).lost?
        swimming = w.resource?(Ocean::SwimState).try(&.in_water_mode?) || false
        chart = w.resource(Archipelago::State)
        on_foot = (!chart.active? || (chart.ready? && !w.resource(Archipelago::Journal).chart_open?)) && in_world && !w.resource(Ocean::SailingState).aboard? && !swimming
        w.query(Garnet::Scene::Components::CharacterController3D) do |e, ctrl|
          if ctrl.input_enabled? != on_foot
            e << ctrl.copy_with(input_enabled: on_foot)
          end
        end
      end

      # A climb, capsize or bite can finish after the input pass. Select
      # the shore/swim sprite only once the hull and the shark have moved.
      world.schedule.add(:post_update, order: 60, name: "tideweave.koa.sprite") do |w, _|
        helm = w.resource(Ocean::SailingState)
        visible = !helm.aboard? && !helm.lost? && !w.resource(Encounter::TurnRibbon).active?
        w.query(Garnet::Scene::Components::CharacterController3D) do |e, _|
          if e[Garnet::Scene::Components::Visibility]?.try(&.visible?) != visible
            e << Garnet::Scene::Components::Visibility.new(visible)
          end
          # Let the screen determine both axes, including during a climb.
          if e[Garnet::Scene::Components::Billboard3D]?.try(&.upright?) != false
            e << Garnet::Scene::Components::Billboard3D.new
          end
        end
      end

      # Switch between the overworld 3D scene and its theme-matched character-scale
      # 3D battle arena right after `Encounter::Plugin` updates `TurnRibbon` (order -10).
      world.schedule.add(:update, order: -5, name: "tideweave.battle_stage") do |w, _|
        in_battle = w.resource(Encounter::TurnRibbon).active?
        if mgr = w.resource?(Garnet::SceneData::SceneManager)
          if in_battle && battle_stage.mounted_scene_id.nil? && !battle_stage.loading?
            if active_scene = mgr.active
              ow_id = active_scene.id
              unless Plugin.battle_scene?(ow_id)
                map = w.resource(Archipelago::State)
                battle_id = Plugin.battle_scene_for(map.active? ? map.island.district : ow_id)
                ow_root = active_scene.instance.root
                battle_stage.overworld_root = ow_root
                ow_root << Garnet::Scene::Components::Visibility.new(false) unless ow_root.dead?
                if cam_entity = active_scene.instance["camera"]?
                  if !cam_entity.dead?
                    if saved_cam = cam_entity[Garnet::Scene::Components::ScreenCamera3D]?
                      battle_stage.overworld_camera = cam_entity
                      battle_stage.saved_camera = saved_cam
                      cam_entity << Garnet::Scene::Components::ScreenCamera3D.new(
                        root: saved_cam.root,
                        layers: saved_cam.layers,
                        viewport: saved_cam.viewport,
                        inset: saved_cam.inset,
                        clear_color: saved_cam.clear_color,
                        active: false,
                        priority: saved_cam.priority,
                        layer: saved_cam.layer,
                        target: saved_cam.target,
                      )
                    end
                  end
                end
                battle_stage.loading = true
                mount_battle = -> do
                  if w.resource(Encounter::TurnRibbon).active?
                    mgr.load_additive(battle_id, activate: false)
                    battle_stage.mounted_scene_id = battle_id
                    if ocean = w.resource?(Ocean::Simulation)
                      ocean.battle_water_mode = true
                      ocean.bathy_dirty = true
                    end
                  else
                    if root_e = battle_stage.overworld_root
                      root_e << Garnet::Scene::Components::Visibility.new(true) unless root_e.dead?
                    end
                    if (cam_e = battle_stage.overworld_camera) && (scam = battle_stage.saved_camera)
                      cam_e << scam unless cam_e.dead?
                    end
                    battle_stage.overworld_root = nil
                    battle_stage.overworld_camera = nil
                    battle_stage.saved_camera = nil
                  end
                  battle_stage.loading = false
                end
                w.at_boundary? ? mount_battle.call : w.defer { mount_battle.call }
              end
            end
          elsif !in_battle && (mounted_id = battle_stage.mounted_scene_id)
            battle_stage.mounted_scene_id = nil
            if root_e = battle_stage.overworld_root
              root_e << Garnet::Scene::Components::Visibility.new(true) unless root_e.dead?
            end
            if (cam_e = battle_stage.overworld_camera) && (scam = battle_stage.saved_camera)
              cam_e << scam unless cam_e.dead?
            end
            battle_stage.overworld_root = nil
            battle_stage.overworld_camera = nil
            battle_stage.saved_camera = nil
            unmount_battle = -> do
              mgr.unload(mounted_id)
              if ocean = w.resource?(Ocean::Simulation)
                ocean.battle_water_mode = false
                ocean.bathy_dirty = true
              end
            end
            w.at_boundary? ? unmount_battle.call : w.defer { unmount_battle.call }
          end
        end
      end
    end
  end
end
