require "garnet-physics3d-scene"
require "./ocean"
require "./sail_trim"
require "./righting"
require "./sailing/rig"
require "./archipelago/course"

module Garnet::Examples::Tideweave
  module Ocean
    alias P3 = Garnet::Physics3D
    alias P3S = Garnet::Physics3D::Scene

    # One body-local buoyancy & wake probe sphere on a `BuoyantBody`.
    struct Pontoon
      getter offset : M::Vec3
      getter radius : Float32
      getter weight : Float32

      def initialize(@offset : M::Vec3, @radius : Float32 = 0.45_f32, @weight : Float32 = 1.0_f32)
      end
    end

    # Component giving any dynamic `Garnet::Physics3D` rigid body realistic
    # multi-point Archimedes buoyancy, added-mass damping, wave-slope drift,
    # hydrodynamic drag, two-way SWE wake impulses, and 3D splash emission.
    struct BuoyantBody < Garnet::Component
      getter pontoons : Array(Pontoon)
      # Relative density vs water (1.0): < 1 floats, > 1 sinks.
      getter density : Float32
      # Estimated rigid-body mass (kg) matching the Rapier collider's volume * density.
      getter mass : Float32
      getter linear_drag : Float32
      getter vertical_drag : Float32
      getter slope_scale : Float32
      getter impulse_scale : Float32
      getter? emits_splashes : Bool

      def initialize(
        @pontoons : Array(Pontoon),
        *,
        @density : Float32 = 0.55_f32,
        @mass : Float32 = 40.0_f32,
        @linear_drag : Float32 = 2.4_f32,
        @vertical_drag : Float32 = 3.2_f32,
        @slope_scale : Float32 = 3.2_f32,
        @impulse_scale : Float32 = 1.0_f32,
        @emits_splashes : Bool = true,
      )
      end

      # Single-sphere buoyant body (barrels, buoys, driftwood, plunging boulders).
      def self.sphere(radius : Float32, density : Float32, *, impulse_scale : Float32 = 1.0_f32,
                      emits_splashes : Bool = true) : self
        volume = (4.0_f32 / 3.0_f32) * ::Math::PI.to_f32 * radius * radius * radius
        mass = volume * density
        new(
          [Pontoon.new(M::Vec3.new, radius, 1.0_f32)],
          density: density,
          mass: {mass, 0.2_f32}.max,
          impulse_scale: impulse_scale,
          emits_splashes: emits_splashes,
        )
      end

      # 8-point Filipino paraw outrigger sailboat hull matching `models/paraw_sailboat.glb`
      # (Lapidary watertight manifold mesh: 7.51m along Z with bow at -Z, 4.98m beam along X,
      # keel bottom at y=0, cockpit floor at y~0.65, gunwales at y~1.15).
      # Low relative density (0.24) gives strong reserve buoyancy (~4.1x gravity) so the boat
      # rides high and dry over tall swells without water washing over the cockpit.
      def self.paraw_boat(mass : Float32 = 5.56_f32) : self
        pontoons = [
          # Bow (-Z) & forward canoe hull (waterline calibrated at local y ~ 0.28..0.34m)
          Pontoon.new(M::Vec3.new(0.0_f32, 0.50_f32, -3.15_f32), 0.55_f32, 1.15_f32),
          Pontoon.new(M::Vec3.new(0.0_f32, 0.52_f32, -1.10_f32), 0.58_f32, 1.30_f32),
          # Aft canoe hull & stern (+Z)
          Pontoon.new(M::Vec3.new(0.0_f32, 0.52_f32, 1.10_f32), 0.58_f32, 1.30_f32),
          Pontoon.new(M::Vec3.new(0.0_f32, 0.50_f32, 3.05_f32), 0.55_f32, 1.15_f32),
          # Port bamboo outrigger (katig at -X)
          Pontoon.new(M::Vec3.new(-2.30_f32, 0.34_f32, -1.45_f32), 0.40_f32, 0.78_f32),
          Pontoon.new(M::Vec3.new(-2.30_f32, 0.34_f32, 1.45_f32), 0.40_f32, 0.78_f32),
          # Starboard bamboo outrigger (katig at +X)
          Pontoon.new(M::Vec3.new(2.30_f32, 0.34_f32, -1.45_f32), 0.40_f32, 0.78_f32),
          Pontoon.new(M::Vec3.new(2.30_f32, 0.34_f32, 1.45_f32), 0.40_f32, 0.78_f32),
        ]
        new(
          pontoons,
          density: 0.24_f32,
          mass: mass,
          linear_drag: 0.80_f32,
          vertical_drag: 4.5_f32,
          slope_scale: 2.0_f32,
          impulse_scale: 1.40_f32,
          emits_splashes: true,
        )
      end

      def total_weight : Float32
        weight = 0.0_f32
        @pontoons.each { |pontoon| weight += pontoon.weight }
        weight > 0.0001_f32 ? weight : 1.0_f32
      end
    end

    # Component tagging a playable sailboat entity driven by wind, sail trim,
    # keel lateral resistance, and rudder torque.
    struct Sailboat < Garnet::Component
      getter sail_drive : Float32
      getter paddle_drive : Float32
      getter keel_drag : Float32
      getter rudder_torque : Float32
      getter max_speed : Float32
      getter mast_height : Float32
      getter seat_offset : M::Vec3
      getter dock_position : M::Vec3

      def initialize(
        @sail_drive : Float32 = 98.0_f32,
        @paddle_drive : Float32 = 14.0_f32,
        @keel_drag : Float32 = 14.0_f32,
        @rudder_torque : Float32 = 20.0_f32,
        @max_speed : Float32 = 10.5_f32,
        @mast_height : Float32 = 3.2_f32,
        @seat_offset : M::Vec3 = M::Vec3.new(0.0_f32, 0.997_f32, 0.91_f32),
        @dock_position : M::Vec3 = M::Vec3.new(-3.5_f32, 0.85_f32, 23.0_f32),
      )
      end
    end

    # World resource tracking sailing controls, active helm status, and telemetry.
    class SailingState
      getter rig = SailTrim.new
      getter righting = Righting.new
      property storm = 0_f32
      property crest : Breaker::Approach?
      property? lost = false
      property last_port : Archipelago::Island = Archipelago::BALOA
      CONTACT_TIME = 0.64_f32
      @push_time = 0_f32
      @push_side = 1_f32
      @push_load = 0_f32

      def struck(side, hits)
        @push_side = side
        @push_time = CONTACT_TIME
        @push_load = {68_f32, 106_f32, 251_f32}[(hits - 1).clamp(0, 2)]
      end

      # Transfer a glancing strike over the time the shark's shoulder
      # bears against a float. Repeat passes build to a committed ram.
      def nudge(physics, body, point, right, dt)
        return unless @push_time > 0
        pulse = ::Math.sin(@push_time * (::Math::PI / CONTACT_TIME)).to_f32
        @push_time -= dt
        return unless @boarded
        contact = right * @push_side
        force = @push_load * pulse
        lift = M::Vec3.new(0, force, 0)
        physics.apply_impulse(body, (lift - contact * (force * 0.32_f32)) * dt,
          at: point + contact * 2.30_f32 + M::Vec3.new(0, 0.34, 0))
        physics.apply_impulse(body, lift * (-0.91_f32 * dt), at: point)
      end

      property? boarded : Bool = false
      property course : Archipelago::Course?
      property destination : Archipelago::Island = Archipelago::SOLIS
      property anchor : M::Vec3?
      property launch_yaw = 2.85_f32
      property heading = 2.85_f32
      property? in_shallows = false

      def stop_helm : Nil
        @course = nil
        @push_time = 0_f32
        @rig.hauling = 0_f32
        @throttle = @steer = @speed = 0_f32
        @full_sail = false
      end

      def aboard?
        @boarded || @righting.on_keel?
      end

      property boat : Garnet::Entity? = nil
      property throttle : Float32 = 0.0_f32
      property steer : Float32 = 0.0_f32
      property? full_sail : Bool = false
      property speed : Float32 = 0.0_f32
      property wind_efficiency : Float32 = 0.0_f32
      property heel_degrees : Float32 = 0.0_f32
      property drop_counter : Int32 = 0
      property spawned_scene_id : String? = nil
      property spawned_entities = [] of Garnet::Entity

      def reset_scene_entities : Nil
        @spawned_entities.each { |e| e.kill! unless e.dead? }
        @spawned_entities.clear
        @boat = nil
        @rig = SailTrim.new
        @righting = Righting.new
        @storm = 0_f32
        @crest = nil
        @last_port = Archipelago::BALOA
        @lost = false
        @boarded = false
        stop_helm
        @anchor = nil
        @destination = Archipelago::SOLIS
        @heading = @launch_yaw = 2.85_f32
        @in_shallows = false
      end
    end

    # Two-way `Garnet::Physics3D` buoyancy + playable paraw sailing plugin.
    #
    # - Applies multi-point Archimedes buoyancy, added mass, wave-radiation damping,
    #   slope drift, and current drag to every `BuoyantBody` in `FixedUpdate`
    #   immediately before `Physics3D::Scene::Plugin` steps Rapier.
    # - Injects hull/body impulses back into `Ocean::Simulation`'s SWE grid and
    #   emits 3D splash crowns, delayed Worthington jets, and curling bow spray.
    # - Provides playable paraw sailing (`G` or `E` near boat to board/disembark,
    #   `W`/`S` sail trim, `A`/`D` rudder, `Shift` full sail, `K` drop test boulder,
    #   `Q` cycle water quality tier).
    class BuoyancyAndSailingPlugin
      include Garnet::Plugin

      # Per-pontoon previous submersion fraction to detect fresh water-entry plunges.
      @prev_sub = {} of Tuple(UInt64, Int32) => Float32
      @oriented_boats = Set(UInt64).new
      @scene = Garnet::Scene.new
      @boulder_mesh : G::Mesh3D? = nil
      @boulder_material : G::Material3D? = nil
      @barrel_mesh : G::Mesh3D? = nil
      @barrel_material : G::Material3D? = nil

      def build(world : Garnet::World) : Nil
        world.resource(SailingState) { SailingState.new }
        rig = Paraw::Rig.new
        world.schedule.add(:prepare_render, order: -43, name: "tideweave.paraw.fit") do |ecs, _|
          if boat = ecs.resource(SailingState).boat
            rig.fit_hull(boat) unless boat.dead?
          end
        end

        # Spawn playable paraw boat + buoyant harbor props whenever a district loads.
        world.schedule.add(:update, order: -15, name: "tideweave.sailing.input") do |world_ref, _|
          ensure_district_boats(world_ref)
          handle_sailing_input(world_ref)
        end

        # Apply buoyancy & sailing forces right before `"physics3d.step"` (order 0).
        world.schedule.add(:fixed_update, order: -10, name: "tideweave.ocean.buoyancy") do |world_ref, step_dt|
          step_buoyancy_and_sailing(world_ref, step_dt)
        end

        # Seat Koa on deck when sailing and keep the sliding SWE window focused on the action.
        # Note: `Pose3D` from `Physics3D::Scene::Plugin` already supplies world position & rotation
        # (`Scene` composes `Pose3D * Transform3D`), so `Transform3D` stays scale-only on buoyant bodies.
        world.schedule.add(:post_update, order: 10, name: "tideweave.sailing.sync") do |world_ref, _|
          sync_boarded_player_and_focus(world_ref)
        end

        # The follow camera moves at 50 and the archipelago frames it at
        # 55. Place the sprite pivot and line ends using that same view.
        world.schedule.add(:post_update, order: 58, name: "tideweave.paraw.rig") do |world_ref, _|
          helm = world_ref.resource(SailingState)
          boat = helm.boat
          next if !boat || boat.dead?
          deck = boat.children.find(&.has_component?(Paraw::Rigging)) || next
          sea = world_ref.resource(Simulation)
          screen = M::Mat4.identity
          if helm.aboard? && (camera = world_ref.first?(S::ScreenCamera3D).try(&.first))
            if inverse = sea.boat_inv_matrix || @scene.world_transform_3d(boat).inverse_affine_3d?
              screen = inverse * @scene.camera_world_3d(camera)
            end
          end
          rig.dress(deck, helm, boat, sea, screen)
        end
      end

      def close(world : Garnet::World) : Nil
        @prev_sub.clear
        @oriented_boats.clear
        world.resource?(SailingState).try &.reset_scene_entities
      end

      # Finds the active `Scene3DRoot` entity so spawned 3D boats/props render in the 3D scene.
      def self.scene_root(world : Garnet::World) : Garnet::Entity?
        world.query(S::Scene3DRoot) do |entity, _|
          return entity unless entity.dead?
        end
        nil
      end

      # Spawns a dynamic `Physics3D` paraw sailboat at *position* with an 8-point outrigger hull.
      def self.spawn_paraw_boat(world : Garnet::World, position : M::Vec3, dock_pos : M::Vec3) : Garnet::Entity
        # Compound Rapier hull matching `models/paraw_sailboat.glb`:
        # main canoe along Z (-3.75..+3.75) + dual bamboo katig outriggers at X = +/-2.30.
        # Exact Rapier volume (8*hx*hy*hz): 4.76 + 0.40 + 0.40 = 5.56 m^3 -> mass = 5.56 kg.
        hull_parts = [
          P3::ColliderPart.new(:box, M::Vec3.new(0.58_f32, 0.36_f32, 2.85_f32),
            offset: M::Vec3.new(0.0_f32, 0.50_f32, 0.0_f32)),
          P3::ColliderPart.new(:box, M::Vec3.new(0.16_f32, 0.14_f32, 2.25_f32),
            offset: M::Vec3.new(-2.30_f32, 0.16_f32, 0.0_f32)),
          P3::ColliderPart.new(:box, M::Vec3.new(0.16_f32, 0.14_f32, 2.25_f32),
            offset: M::Vec3.new(2.30_f32, 0.16_f32, 0.0_f32)),
        ]
        mass = 5.56_f32
        root = scene_root(world)
        boat = if root
                 world.spawn(
                   S::Transform3D.new,
                   S::Model3D.new("models/paraw_sailboat.glb"),
                   P3S::BodyDescription.new(P3::BodyKind::Dynamic, position, hull_parts),
                   BuoyantBody.paraw_boat(mass: mass),
                   Sailboat.new(dock_position: dock_pos),
                   parent: root,
                 )
               else
                 world.spawn(
                   S::Transform3D.new,
                   S::Model3D.new("models/paraw_sailboat.glb"),
                   P3S::BodyDescription.new(P3::BodyKind::Dynamic, position, hull_parts),
                   BuoyantBody.paraw_boat(mass: mass),
                   Sailboat.new(dock_position: dock_pos),
                 )
               end
        world.spawn(S::Transform3D.new, Paraw::Rigging.new, parent: boat)
        world.spawn(S::Transform3D.new, S::Visibility.new(false), S::Billboard3D.new, Paraw::Crew.sprite, parent: boat)
        boat
      end

      # Spawns a floating buoyant wooden barrel (or plunging stone boulder if `density > 1`).
      def spawn_buoyant_prop(world : Garnet::World, position : M::Vec3, *,
                             radius : Float32 = 0.45_f32, density : Float32 = 0.52_f32,
                             initial_vy : Float32 = 0.0_f32, use_barrel_model : Bool = true) : Garnet::Entity
        part = P3::ColliderPart.new(:sphere, M::Vec3.new(radius, 0.0_f32, 0.0_f32))
        root = BuoyancyAndSailingPlugin.scene_root(world)
        entity = if use_barrel_model
                   if root
                     world.spawn(
                       S::Transform3D.new,
                       S::Model3D.new("models/prop_barrels.glb"),
                       P3S::BodyDescription.new(P3::BodyKind::Dynamic, position, [part]),
                       BuoyantBody.sphere(radius, density),
                       parent: root,
                     )
                   else
                     world.spawn(
                       S::Transform3D.new,
                       S::Model3D.new("models/prop_barrels.glb"),
                       P3S::BodyDescription.new(P3::BodyKind::Dynamic, position, [part]),
                       BuoyantBody.sphere(radius, density),
                     )
                   end
                 else
                   if root
                     world.spawn(
                       S::Transform3D.new,
                       S::Drawables3D.new([G::Draw3D.new(boulder_mesh(radius), material: boulder_material(density))]),
                       P3S::BodyDescription.new(P3::BodyKind::Dynamic, position, [part]),
                       BuoyantBody.sphere(radius, density, impulse_scale: 1.65_f32),
                       parent: root,
                     )
                   else
                     world.spawn(
                       S::Transform3D.new,
                       S::Drawables3D.new([G::Draw3D.new(boulder_mesh(radius), material: boulder_material(density))]),
                       P3S::BodyDescription.new(P3::BodyKind::Dynamic, position, [part]),
                       BuoyantBody.sphere(radius, density, impulse_scale: 1.65_f32),
                     )
                   end
                 end
        if initial_vy.abs > 0.01_f32
          entity << P3S::SetVelocity.new(M::Vec3.new(0.0_f32, initial_vy, 0.0_f32))
        end
        if phys_plugin = world.plugin?(P3S::Plugin)
          if body = phys_plugin.body?(entity)
            phys_plugin.physics(entity).material(body, friction: 0.4_f32, restitution: 0.25_f32, density: density)
          end
        end
        entity
      end

      # Boards the paraw boat directly (called from dock boarding or after climbing aboard from water).
      def self.board_boat(world : Garnet::World) : Bool
        state = world.resource(SailingState)
        return false if state.righting.inverted? || state.lost?
        boat = state.boat
        return false if boat.nil? || boat.dead?
        state.boarded = true
        state.anchor = nil
        world.query(S::CharacterController3D) do |koa, ctrl|
          koa << ctrl.copy_with(input_enabled: false)
        end
        boat << S::FloatingPopup.new(
          text: "W raise sail  ·  A/D steer  ·  Z/X trim  ·  Shift full sail",
          color: Garnet::Color.srgb(0.55_f32, 0.96_f32, 0.92_f32),
          lifetime: 4.5_f32,
          rise_speed: 0.7_f32,
          offset: M::Vec3.new(0_f32, 2.8_f32, 0_f32),
        ) unless state.spawned_scene_id == Archipelago::ID
        true
      end

      # Toggles boarding or disembarking the sailboat.
      def self.toggle_board(world : Garnet::World) : Bool
        state = world.resource(SailingState)
        boat = state.boat
        return false if boat.nil? || boat.dead?

        if state.boarded?
          state.boarded = false
          state.stop_helm

          scene = Garnet::Scene.new
          bpos = scene.world_position_3d(boat)
          dock = landing(world, bpos, boat, state)
          if dock
            world.query(S::CharacterController3D) do |koa, ctrl|
              koa << S::Transform3D.new(position: dock)
              koa << ctrl.copy_with(input_enabled: true).with_motion(M::Vec3.new, M::Vec3.new(0, 0, -1))
              koa << S::FloatingPopup.new(
                text: "Stepped onto Pier",
                color: Garnet::Color.srgb(0.84_f32, 0.96_f32, 1.0_f32),
                lifetime: 2.0_f32,
                rise_speed: 0.8_f32,
                offset: M::Vec3.new(0_f32, 2.2_f32, 0_f32),
              )
            end
          else
            # Out in the bay: jump overboard beside the boat into swimming mode!
            state.anchor = bpos if state.spawned_scene_id == Archipelago::ID
            starboard = M::Vec3.new(::Math.cos(state.heading), 0, -::Math.sin(state.heading))
            drop_pos = bpos + starboard * 3.2_f32
            world.query(S::CharacterController3D) do |koa, _|
              SwimmingPlugin.enter_water_at(world, koa, drop_pos)
              koa << S::FloatingPopup.new(
                text: "Swimming! WASD swim · E/Space climb boat or pier",
                color: Garnet::Color.srgb(0.58_f32, 0.94_f32, 1.0_f32),
                lifetime: 3.0_f32,
                rise_speed: 0.7_f32,
                offset: M::Vec3.new(0_f32, 2.3_f32, 0_f32),
              )
            end
          end
          false
        else
          board_boat(world)
        end
      end

      def self.landing(world, point, boat, state) : M::Vec3?
        if state.spawned_scene_id == Archipelago::ID
          chart = world.resource(Archipelago::State)
          return unless chart.ready?
          port = chart.island
          berth = port.world(port.berth)
          return if Archipelago::Course.range(point, berth) > 12
          state.anchor = berth
          state.last_port = port
          if route = Archipelago::Course.closest(point, port)
            state.destination = route.other(port) || state.destination
          end
          return port.world(port.dock)
        end
        dock = boat[Sailboat].dock_position
        dock if Archipelago::Course.range(point, dock) <= 11
      end

      private def ensure_district_boats(world : Garnet::World) : Nil
        state = world.resource(SailingState)
        scene_id = world.resource?(Garnet::SceneData::SceneManager).try(&.active_id) || "tideweave.baloa_cove"
        scene_id = Archipelago::ID if world.first?(Archipelago::Overworld)
        return if state.spawned_scene_id == scene_id && (b = state.boat) && !b.dead?

        state.reset_scene_entities
        state.spawned_scene_id = scene_id
        ocean = world.resource(Simulation)
        wy = ocean.waves.base_y

        if scene_id == Archipelago::ID
          # One hull for the lifetime of the map. Floating test barrels
          # belong to the standalone harbor previews.
          port = Archipelago::BALOA
          berth = port.world(port.berth)
          state.spawned_scene_id = Archipelago::ID
          state.anchor = berth
          state.heading = state.launch_yaw = Archipelago::Course.outward(port)
          if saved = world.plugin?(Archipelago::Persistence).try(&.resume)
            state.anchor = nil
            berth = saved.launch(state)
          end
          boat = BuoyancyAndSailingPlugin.spawn_paraw_boat(world, berth, port.world(port.dock))
          state.boat = boat
          state.spawned_entities << boat
          return
        end

        boat_pos, dock_pos, barrel_spots = if scene_id.includes?("solis")
                                             {
                                               M::Vec3.new(2.0_f32, wy - 0.15_f32, 30.0_f32),
                                               M::Vec3.new(-4.0_f32, 1.2_f32, 16.0_f32),
                                               [
                                                 M::Vec3.new(8.5_f32, wy + 0.45_f32, 31.0_f32),
                                                 M::Vec3.new(-6.0_f32, wy + 0.45_f32, 34.0_f32),
                                                 M::Vec3.new(12.0_f32, wy + 0.45_f32, 38.0_f32),
                                               ],
                                             }
                                           else
                                             # Baloa Cove: right beside the beach pier (x: -4, z: 21.5..25.5) facing open bay (+Z).
                                             {
                                               M::Vec3.new(2.5_f32, wy - 0.15_f32, 30.5_f32),
                                               M::Vec3.new(-3.8_f32, 0.85_f32, 23.0_f32),
                                               [
                                                 M::Vec3.new(9.5_f32, wy + 0.45_f32, 31.5_f32),
                                                 M::Vec3.new(-9.5_f32, wy + 0.45_f32, 33.0_f32),
                                                 M::Vec3.new(4.5_f32, wy + 0.45_f32, 38.0_f32),
                                                 M::Vec3.new(-2.5_f32, wy + 0.45_f32, 42.0_f32),
                                               ],
                                             }
                                           end

        boat = BuoyancyAndSailingPlugin.spawn_paraw_boat(world, boat_pos, dock_pos)
        state.boat = boat
        state.spawned_entities << boat

        barrel_spots.each do |pos|
          prop = spawn_buoyant_prop(world, pos, radius: 0.46_f32, density: 0.50_f32, use_barrel_model: true)
          state.spawned_entities << prop
        end
      end

      private def handle_sailing_input(world : Garnet::World) : Nil
        devices = world.resource?(Garnet::Input::Devices) || return
        kb = devices.keyboard
        state = world.resource(SailingState)
        ocean = world.resource(Simulation)

        state.rig.hauling = 0_f32
        state.righting.move = 0_f32
        state.righting.brace = false
        if state.lost?
          return_to_port(world, state) if kb.pressed?(Garnet::Input::Key::Enter)
          return
        end
        handle_quality_hotkey(world, kb, state, ocean)
        return if in_encounter?(world)

        return if state.spawned_scene_id == Archipelago::ID && chart_controls?(world, state, kb)
        if state.righting.on_keel?
          read_righting(world, kb, state)
          return
        end
        handle_boarding_hotkeys(world, kb, state)
        drop_test_body(world, state, ocean) if kb.pressed?(Garnet::Input::Key::K)
        read_helm_axes(kb, state)
        return unless state.boarded? && state.spawned_scene_id == Archipelago::ID
        adjust_course(kb, state)
      end

      private def chart_controls?(world, state, kb)
        change_port(world, state) if state.boarded? && kb.pressed?(Garnet::Input::Key::R)
        return false unless world.resource(Archipelago::Journal).chart_open?
        state.throttle = state.steer = 0_f32
        state.full_sail = false
        adjust_course(kb, state) if state.boarded?
        true
      end

      private def adjust_course(kb, state)
        if state.steer != 0 || state.throttle != 0 || state.rig.hauling != 0
          state.course = nil
          state.anchor = nil
        elsif kb.pressed?(Garnet::Input::Key::F)
          if state.course
            state.stop_helm
          elsif boat = state.boat
            point = @scene.world_position_3d(boat)
            state.anchor = nil
            state.course = Archipelago::Course.join(point, state.destination)
            unless state.course
              boat << S::FloatingPopup.new(text: "Steer toward the marked sea lane first", lifetime: 3_f32)
            end
          end
        end
      end

      private def return_to_port(world, state)
        boat = state.boat || return
        koa = first_player(world) || return
        plugin = world.plugin(P3S::Plugin)
        hull = plugin.body?(boat) || return
        physics = plugin.physics(boat)
        port = state.last_port
        dock = port.world(port.dock)
        berth = port.world(port.berth)
        state.stop_helm
        state.righting.release
        state.lost = false
        state.anchor = berth
        state.heading = state.launch_yaw = Archipelago::Course.outward(port)
        state.destination = Archipelago::PASSAGES.compact_map(&.other(port)).first
        physics.teleport(hull, berth, M::Quaternion.axis_angle(M::Vec3.new(0, 1, 0), state.heading))
        physics.velocity(hull, M::Vec3.zero)
        physics.angular_velocity(hull, M::Vec3.zero)
        world.resource(SwimState).reset_to_land
        world.resource(Archipelago::State).landing = dock
        koa << S::Transform3D.new(position: dock)
        koa << S::ContactShadow3D.new(radius: 0.65_f32)
        SwimmingPlugin.apply_sheet(koa, SwimmingPlugin::WALK_SHEET, fps: 10_f32,
          row: SwimmingPlugin::DOWN_ROW, frame: 0, playing: false)
        world.resource(Archipelago::Journal).dirty = true
      end

      private def read_righting(world, kb, state)
        line = state.righting
        if kb.pressed?(Garnet::Input::Key::G)
          boat = state.boat || return
          line.capsize(line.side)
          right = M::Vec3.new(::Math.cos(state.heading), 0, -::Math.sin(state.heading))
          throw_clear(world, @scene.world_position_3d(boat), right * line.side)
          return
        end
        line.grab if kb.pressed?(Garnet::Input::Key::E)
        line.move -= 1_f32 if kb.held?(Garnet::Input::Key::A) || kb.held?(Garnet::Input::Key::Left)
        line.move += 1_f32 if kb.held?(Garnet::Input::Key::D) || kb.held?(Garnet::Input::Key::Right)
        line.brace = kb.held?(Garnet::Input::Key::Space)
      end

      private def change_port(world, state)
        boat = state.boat || return
        here = @scene.world_position_3d(boat)
        route = state.course.try(&.route) || Archipelago::Course.closest(here, state.destination) || return
        target = route.other(state.destination) || return
        following = !!state.course
        state.stop_helm
        state.destination = target
        state.course = Archipelago::Course.join(here, target) if following
        book = world.resource(Archipelago::Journal)
        book.dirty = true
        book.tell("Destination   /   #{target.sites.first.name}", 3_f32)
      end

      private def handle_quality_hotkey(world : Garnet::World, kb : Garnet::Input::Keyboard,
                                        state : SailingState, ocean : Simulation) : Nil
        return unless kb.pressed?(Garnet::Input::Key::Q)
        preset = ocean.cycle_preset
        if state.spawned_scene_id == Archipelago::ID
          book = world.resource(Archipelago::Journal)
          book.dirty = true
          book.tell("Graphics   /   #{preset.label}", 3_f32)
          return
        end
        anchor = state.boarded? ? state.boat : first_player(world)
        return if anchor.nil? || anchor.dead?
        anchor << S::FloatingPopup.new(
          text: "Water Quality: #{preset.label}",
          color: Garnet::Color.srgb(0.65_f32, 0.95_f32, 1.0_f32),
          lifetime: 2.8_f32,
          rise_speed: 0.8_f32,
          offset: M::Vec3.new(0_f32, 2.6_f32, 0_f32),
        )
      end

      private def in_encounter?(world : Garnet::World) : Bool
        world.resource?(Encounter::TurnRibbon).try(&.active?) || false
      end

      private def handle_boarding_hotkeys(world : Garnet::World, kb : Garnet::Input::Keyboard,
                                          state : SailingState) : Nil
        # When Koa is swimming or climbing out of water, SwimmingPlugin owns E/Space
        # so boarding from the water plays the full climb-aboard animation.
        return if world.resource?(SwimState).try(&.in_water_mode?)

        toggle = kb.pressed?(Garnet::Input::Key::G)
        interact = kb.pressed?(Garnet::Input::Key::E)
        return unless toggle || interact
        if state.spawned_scene_id == Archipelago::ID && !state.boarded?
          return unless world.resource(Archipelago::State).ready?
          BuoyancyAndSailingPlugin.board_boat(world) if near_boat?(world, state, 10.5_f32)
        elsif toggle || (!state.boarded? && near_boat?(world, state, 7.5_f32))
          BuoyancyAndSailingPlugin.toggle_board(world)
        end
      end

      private def near_boat?(world, state, range)
        boat = state.boat || return false
        return false if boat.dead?
        koa = first_player(world) || return false
        (@scene.world_position_3d(boat) - @scene.world_position_3d(koa)).length <= range
      end

      private def read_helm_axes(kb : Garnet::Input::Keyboard, state : SailingState) : Nil
        unless state.boarded?
          state.throttle = 0.0_f32
          state.steer = 0.0_f32
          state.full_sail = false
          return
        end
        throttle = 0.0_f32
        throttle += 1.0_f32 if kb.held?(Garnet::Input::Key::W) || kb.held?(Garnet::Input::Key::Up)
        throttle -= 0.7_f32 if kb.held?(Garnet::Input::Key::S) || kb.held?(Garnet::Input::Key::Down)
        steer = 0.0_f32
        steer += 1.0_f32 if kb.held?(Garnet::Input::Key::A) || kb.held?(Garnet::Input::Key::Left)
        steer -= 1.0_f32 if kb.held?(Garnet::Input::Key::D) || kb.held?(Garnet::Input::Key::Right)
        state.throttle = throttle
        state.steer = steer
        state.rig.hauling = sheet_axis(kb)
        state.full_sail = kb.held?(Garnet::Input::Key::LeftShift) || kb.held?(Garnet::Input::Key::RightShift)
      end

      private def sheet_axis(kb)
        haul = kb.held?(Garnet::Input::Key::Z) ? 1_f32 : 0_f32
        ease = kb.held?(Garnet::Input::Key::X) ? 1_f32 : 0_f32
        ease - haul
      end

      private def drop_test_body(world : Garnet::World, state : SailingState, ocean : Simulation) : Nil
        anchor = state.boarded? ? state.boat : first_player(world)
        base = anchor && !anchor.dead? ? @scene.world_position_3d(anchor) : M::Vec3.new(2.5_f32, 0.0_f32, 30.0_f32)
        state.drop_counter += 1
        heavy = (state.drop_counter % 2) == 1
        drop_pos = M::Vec3.new(base.x + 2.5_f32, ocean.waves.base_y + 4.2_f32, base.z + 5.0_f32)
        prop = spawn_buoyant_prop(
          world,
          drop_pos,
          radius: heavy ? 0.58_f32 : 0.45_f32,
          density: heavy ? 2.15_f32 : 0.45_f32,
          initial_vy: heavy ? -5.8_f32 : -2.6_f32,
          use_barrel_model: !heavy,
        )
        state.spawned_entities << prop
      end

      private def step_buoyancy_and_sailing(world : Garnet::World, dt : Float32) : Nil
        return if dt <= 0.0_f32
        phys_plugin = world.plugin?(P3S::Plugin) || return
        ocean = world.resource(Simulation)
        state = world.resource(SailingState)
        terrain = world.resource?(Garnet::Scene::TerrainSampler)

        world.query(BuoyantBody) do |entity, buoyant|
          next if entity.dead?
          body = phys_plugin.body?(entity)
          next unless body
          step_buoyant_entity(world, phys_plugin.physics(entity), entity, body, buoyant, ocean, state, terrain, dt)
        end
      end

      private def step_buoyant_entity(
        world : Garnet::World,
        physics : P3::World,
        entity : Garnet::Entity,
        body : P3::Body,
        buoyant : BuoyantBody,
        ocean : Simulation,
        state : SailingState,
        terrain : Garnet::Scene::TerrainSampler?,
        dt : Float32,
      ) : Nil
        pose = physics.pose(body)
        motion = physics.motion(body)
        lin_vel = motion.linear
        ang_vel = motion.angular
        total_w = buoyant.total_weight
        any_submerged = false

        buoyant.pontoons.each_with_index do |pontoon, idx|
          if step_pontoon(physics, body, entity.id, idx, pontoon, pose, lin_vel, ang_vel, buoyant, total_w, ocean, dt)
            any_submerged = true
          end
        end

        if any_submerged
          physics.wake(body)
          ang_damp = M::Vec3.new(-ang_vel.x, -ang_vel.y * 0.65_f32, -ang_vel.z) * (buoyant.mass * 0.42_f32 * dt)
          physics.apply_torque_impulse(body, ang_damp)
        end

        map = world.resource?(Archipelago::State).try { |stream| stream if stream.active? }
        seabed = bottom_at(world, pose.position, map, terrain) || ocean.waves.base_y - 3.6_f32
        if pose.position.y < seabed + 0.35_f32 && lin_vel.y < 0.0_f32
          physics.apply_impulse(body, M::Vec3.new(-lin_vel.x * 0.25_f32, -lin_vel.y * 1.15_f32, -lin_vel.z * 0.25_f32) * buoyant.mass)
        end

        if sailboat = entity[Sailboat]?
          pose = orient_hull(physics, body, pose, state) if @oriented_boats.add?(entity.id)
          helm_map = map if state.boat.try(&.same?(entity))
          steer_course(state, pose, lin_vel, ang_vel) if helm_map
          balance_hull(world, physics, body, pose, motion, buoyant, ocean, state, dt)
          apply_sailboat_forces(physics, body, pose, lin_vel, buoyant, sailboat, ocean, state, entity, dt)
          state.in_shallows = deflect_shore(physics, body, pose, buoyant, helm_map, ocean.waves.base_y, dt) if helm_map
        end
      end

      private def orient_hull(physics, body, pose, state)
        rotation = M::Quaternion.axis_angle(M::Vec3.new(0, 1, 0), state.launch_yaw)
        if state.righting.inverted?
          rotation *= M::Quaternion.axis_angle(M::Vec3.new(0, 0, 1), ::Math::PI.to_f32)
        end
        physics.teleport(body, pose.position, rotation)
        physics.pose(body)
      end

      private def bottom_at(world, point, map, terrain)
        return map.height(point.x, point.z) if map
        terrain.try &.sample_height(world, point.x, point.z)
      end

      private def steer_course(state, pose, velocity, angular)
        bow = pose.orientation.rotate(M::Vec3.new(0, 0, -1))
        state.heading = Archipelago::Course.bearing(bow)
        return unless course = state.course
        speed = ::Math.hypot(velocity.x, velocity.z).to_f32
        if inputs = course.steer(pose.position, bow, angular.y, speed)
          state.throttle, state.steer = inputs
        else
          state.anchor = course.destination.world(course.destination.berth)
          state.stop_helm
        end
      end

      # Clip only the shoreward component of horizontal speed at a
      # grounded pontoon. The boat can slide along a beach or back away.
      private def deflect_shore(physics, body, pose, buoyant, chart, water_y, dt) : Bool
        velocity = physics.velocity(body)
        target = pose.position + velocity * dt
        hit = false
        buoyant.pontoons.each do |pontoon|
          p = target + pose.orientation.rotate(pontoon.offset)
          bed = chart.height(p.x, p.z) || next
          next if bed < water_y - 0.52_f32
          nx = (chart.height(p.x + 1, p.z) || bed) - (chart.height(p.x - 1, p.z) || bed)
          nz = (chart.height(p.x, p.z + 1) || bed) - (chart.height(p.x, p.z - 1) || bed)
          normal = M::Vec3.new(nx, 0, nz).normalized? || next
          closing = velocity.dot(normal)
          next if closing < -0.14_f32
          velocity -= normal * (closing + 0.15_f32)
          hit = true
        end
        physics.velocity(body, velocity) if hit
        hit
      end

      private def step_pontoon(
        physics : P3::World,
        body : P3::Body,
        entity_id : UInt64,
        idx : Int32,
        pontoon : Pontoon,
        pose : M::Transform3D,
        lin_vel : M::Vec3,
        ang_vel : M::Vec3,
        buoyant : BuoyantBody,
        total_w : Float32,
        ocean : Simulation,
        dt : Float32,
      ) : Bool
        arm = pose.orientation.rotate(pontoon.offset)
        wpos = pose.position + arm
        point_vel = lin_vel + ang_vel.cross(arm)
        ws = ocean.sample_for_body(wpos.x, wpos.z, pontoon.radius)
        r = pontoon.radius
        u = ((ws.height - (wpos.y - r)) / (2.0_f32 * r)).clamp(0.0_f32, 1.0_f32)
        sub_key = {entity_id, idx}
        prev_u = @prev_sub[sub_key]? || u
        @prev_sub[sub_key] = u
        return false if u <= 0.001_f32

        sub_frac = u * u * (3.0_f32 - 2.0_f32 * u)
        pt_mass = buoyant.mass * (pontoon.weight / total_w)
        buoy_force_y = (sub_frac / {buoyant.density, 0.1_f32}.max) * pt_mass * WaveField::GRAVITY

        rel_vx = point_vel.x - ws.vel_x
        rel_vy = point_vel.y
        rel_vz = point_vel.z - ws.vel_z
        rel_spd = ::Math.sqrt((rel_vx * rel_vx + rel_vy * rel_vy + rel_vz * rel_vz).to_f64).to_f32
        waterline = 4.0_f32 * u * (1.0_f32 - u)
        drag_h = pt_mass * sub_frac * (buoyant.linear_drag + 0.55_f32 * rel_spd)
        drag_y = pt_mass * (sub_frac * (buoyant.vertical_drag + 0.9_f32 * rel_vy.abs) + waterline * 2.8_f32)

        fx = -rel_vx * drag_h - ws.grad_x * pt_mass * sub_frac * buoyant.slope_scale
        fy = buoy_force_y - rel_vy * drag_y
        fz = -rel_vz * drag_h - ws.grad_z * pt_mass * sub_frac * buoyant.slope_scale

        max_imp = pt_mass * 24.0_f32
        imp = M::Vec3.new((fx * dt).clamp(-max_imp, max_imp), (fy * dt).clamp(-max_imp, max_imp), (fz * dt).clamp(-max_imp, max_imp))
        physics.apply_impulse(body, imp, at: wpos)

        emit_water_interaction(wpos, ws.height, r, u, prev_u, sub_frac, rel_vx, rel_vy, rel_vz, idx, buoyant, ocean) if u < 0.98_f32
        true
      end

      private def emit_water_interaction(
        wpos : M::Vec3,
        water_h : Float32,
        r : Float32,
        u : Float32,
        prev_u : Float32,
        sub_frac : Float32,
        rel_vx : Float32,
        rel_vy : Float32,
        rel_vz : Float32,
        idx : Int32,
        buoyant : BuoyantBody,
        ocean : Simulation,
      ) : Nil
        hspeed = ::Math.sqrt((rel_vx * rel_vx + rel_vz * rel_vz).to_f64).to_f32
        imp_vx = rel_vx * ((hspeed - 0.12_f32) / 0.45_f32).clamp(0.0_f32, 1.0_f32)
        imp_vy = rel_vy * ((rel_vy.abs.to_f32 - 0.08_f32) / 0.35_f32).clamp(0.0_f32, 1.0_f32)
        imp_vz = rel_vz * ((hspeed - 0.12_f32) / 0.45_f32).clamp(0.0_f32, 1.0_f32)
        if imp_vy.abs + ::Math.sqrt((imp_vx * imp_vx + imp_vz * imp_vz).to_f64).to_f32 > 0.05_f32
          strength = ((0.25_f32 + sub_frac * 0.70_f32) * buoyant.impulse_scale).clamp(0.15_f32, 2.2_f32)
          ocean.queue_impulse(WaterImpulse.new(
            x: wpos.x, z: wpos.z,
            vx: imp_vx.clamp(-4.0_f32, 4.0_f32),
            vy: imp_vy.clamp(-4.5_f32, 4.5_f32),
            vz: imp_vz.clamp(-4.0_f32, 4.0_f32),
            radius: r * 1.15_f32,
            strength: strength,
          ))
        end

        emit_pontoon_splashes(wpos, water_h, r, u, prev_u, rel_vx, rel_vy, rel_vz, hspeed, idx, buoyant, ocean)
      end

      private def emit_pontoon_splashes(
        wpos : M::Vec3,
        water_h : Float32,
        r : Float32,
        u : Float32,
        prev_u : Float32,
        rel_vx : Float32,
        rel_vy : Float32,
        rel_vz : Float32,
        hspeed : Float32,
        idx : Int32,
        buoyant : BuoyantBody,
        ocean : Simulation,
      ) : Nil
        return unless buoyant.emits_splashes? && ocean.settings.splash_particles?
        if rel_vy < -2.1_f32 && u >= 0.08_f32 && prev_u < 0.08_f32
          crown_e = (-rel_vy) * (r / 0.38_f32).clamp(0.55_f32, 1.85_f32)
          if crown_e > 1.25_f32
            ocean.splashes.emit_splash_crown(wpos.x, water_h, wpos.z, r, crown_e, rel_vx, rel_vz, buoyant.density)
            ocean.splashes.schedule_worthington_jet(wpos.x, wpos.z, crown_e) if crown_e > 2.2_f32 && r >= 0.35_f32
          end
        end
        ocean.splashes.emit_bow_spray(wpos.x, water_h, wpos.z, rel_vx, rel_vz, r) if hspeed > 3.6_f32 && idx == 0
      end

      private def balance_hull(world, physics, body, pose, motion, buoyant, ocean, state, dt)
        angular = motion.angular
        nose = pose.orientation.rotate(M::Vec3.new(0, 0, -1))
        forward = M::Vec3.new(nose.x, 0, nose.z).normalized? || return
        right = M::Vec3.new(-forward.z, 0, forward.x)
        up = pose.orientation.rotate(M::Vec3.new(0, 1, 0))
        roll = up.dot(right)
        state.heel_degrees = ::Math.atan2(roll, up.y).to_f32 * SailTrim::DEGREES
        point = pose.position
        state.storm = ocean.waves.storm_at(point.x, point.z)
        state.crest = state.boarded? ? Breaker.incoming(point, motion.linear, right, ocean.sim_time, state.storm) : nil
        state.nudge(physics, body, point, right, dt)
        line = state.righting
        leverage = line.leverage(dt)
        if state.boarded? && up.y < -0.02_f32
          state.righting.capsize(roll)
          state.stop_helm
          state.boarded = false
          state.anchor = point
          throw_clear(world, point, right * state.righting.side)
        elsif line.stage.rope? && up.y > 0.04_f32 && line.lean > 0.15_f32
          line.release
          throw_clear(world, point, right * -line.side)
        end
        # The floats supply the hydrostatic moment. Ballast and drag
        # damp small oscillations about the current stable orientation.
        inverted = state.righting.inverted?
        spring = inverted ? -17_f32 * (1_f32 - line.lean * 0.84_f32) : 17_f32
        torque = up.cross(M::Vec3.new(0, 1, 0)) * spring -
                 M::Vec3.new(angular.x * 4.8_f32, angular.y * 1.4_f32, angular.z * 4.8_f32)
        if inverted
          # The doubled line bears around the gunwale. Its reaction is a
          # couple, leaving buoyancy to carry the hull's vertical motion.
          torque += forward * (leverage * WaveField::GRAVITY * 1.65_f32 - angular.dot(forward) * 3_f32)
        elsif state.boarded?
          # Let the outriggers do more of the righting in a seaway.
          # Quadratic water drag checks a violent roll without smothering
          # slow rocking. Leave pitch and rudder authority alone.
          rate = angular.dot(forward)
          moment = state.storm * (6_f32 * roll + 1.45_f32 * rate) - 2.6_f32 * rate * rate.abs.to_f32
          moment += breaking_moment(point, right, ocean.sim_time, state) if state.storm > 0
          torque += forward * moment
        end
        physics.apply_torque_impulse(body, torque * (buoyant.mass * dt))
      end

      # A ridge takes time to travel from the windward float across
      # the hull to the other float. Sample the pressure over the beam
      # instead of delivering its entire impulse as it passes the keel.
      private def breaking_moment(point, right, time, state)
        beam = right.x * Breaker::DX + right.z * Breaker::DZ
        arm = right * (beam < 0 ? -2.30_f32 : 2.30_f32)
        near = Breaker.new(point.x - arm.x, point.z - arm.z, time, state.storm)
        mid = Breaker.new(point.x, point.z, time, state.storm)
        far = Breaker.new(point.x + arm.x, point.z + arm.z, time, state.storm)
        push = 0.38_f32 * near.lip + 0.46_f32 * mid.lip + 0.16_f32 * far.lip
        load = state.rig.canvas ** 3 * (0.42_f32 + state.rig.catch * 0.58_f32)
        beam * beam.abs.to_f32 * push * state.storm * (9_f32 + 115_f32 * load)
      end

      private def throw_clear(world, point, direction)
        if koa = first_player(world)
          SwimmingPlugin.enter_water_at(world, koa, point + direction * 3.2_f32)
        end
        if book = world.resource?(Archipelago::Journal)
          book.chart_open = false
          book.dirty = true
        end
      end

      private def apply_sailboat_forces(
        physics : P3::World,
        body : P3::Body,
        pose : M::Transform3D,
        lin_vel : M::Vec3,
        buoyant : BuoyantBody,
        sailboat : Sailboat,
        ocean : Simulation,
        state : SailingState,
        entity : Garnet::Entity,
        dt : Float32,
      ) : Nil
        # Hull local axes in world space (`models/paraw_sailboat.glb` bow points along local -Z).
        fwd = pose.orientation.rotate(M::Vec3.new(0.0_f32, 0.0_f32, -1.0_f32))
        up = pose.orientation.rotate(M::Vec3.new(0.0_f32, 1.0_f32, 0.0_f32))

        fwd_xz = M::Vec3.new(fwd.x, 0.0_f32, fwd.z)
        fwd_len = fwd_xz.length
        fwd_h = fwd_len > 1e-4_f32 ? fwd_xz / fwd_len : M::Vec3.new(0.0_f32, 0.0_f32, 1.0_f32)
        right_h = M::Vec3.new(-fwd_h.z, 0.0_f32, fwd_h.x)

        v_fwd = lin_vel.x * fwd_h.x + lin_vel.z * fwd_h.z
        v_lat = lin_vel.x * right_h.x + lin_vel.z * right_h.z

        # 1. Keel lateral resistance: resists sideways leeway so wind drives the boat forward.
        keel_pt = pose.position + pose.orientation.rotate(M::Vec3.new(0.0_f32, -0.15_f32, 0.0_f32))
        keel_force = right_h * (-v_lat * sailboat.keel_drag)
        physics.apply_impulse(body, keel_force * dt, at: keel_pt)

        is_active = state.boarded? && state.boat.try(&.same?(entity))
        rig = state.rig
        rig.update(ocean.waves, fwd_h, right_h, lin_vel, is_active ? state.throttle : 0_f32,
          state.full_sail?, !state.course.nil?, dt)
        state.wind_efficiency = rig.power
        if anchor = state.anchor
          # A spring line arrests surge without suppressing heave, pitch
          # or roll. It also keeps an unattended paraw where Koa left it.
          offset = anchor - pose.position
          tie = M::Vec3.new(offset.x * 2.8 - lin_vel.x * 3.25, 0, offset.z * 2.8 - lin_vel.z * 3.25)
          physics.apply_impulse(body, tie * (buoyant.mass * dt))
          state.speed = ::Math.hypot(lin_vel.x, lin_vel.z).to_f32
        elsif is_active
          if state.throttle < -0.01_f32
            # Short backing strokes for getting clear of a dock or reef.
            brake = (1_f32 + v_fwd / 2_f32).clamp(0_f32, 1_f32)
            physics.apply_impulse(body, fwd_h * (sailboat.paddle_drive * state.throttle * brake * dt))
          elsif rig.canvas > 0_f32
            pressure = ocean.waves.wind_strength * rig.canvas * rig.power
            taper = (1_f32 - v_fwd / sailboat.max_speed).clamp(0_f32, 1_f32)
            drive = sailboat.sail_drive * pressure * (0.23_f32 + 0.77_f32 * taper)
            physics.apply_impulse(body, fwd_h * (drive * dt), at: pose.position + up * 0.45_f32)
            across = ocean.waves.wind_direction.dot(right_h)
            heel = right_h * (across * pressure * 10_f32)
            physics.apply_impulse(body, heel * dt, at: pose.position + up * (sailboat.mast_height * 0.62_f32))
          end

          # Rudder steering torque (scales with forward water flow + gentle sculling at rest).
          if state.steer.abs > 0.01_f32
            flow = 0.88_f32 + (v_fwd.abs.to_f32 * 0.16_f32).clamp(0.0_f32, 1.03_f32)
            yaw_imp = state.steer * sailboat.rudder_torque * flow * dt
            physics.apply_torque_impulse(body, M::Vec3.new(0.0_f32, yaw_imp, 0.0_f32))
          end

          state.speed = ::Math.sqrt((lin_vel.x * lin_vel.x + lin_vel.z * lin_vel.z).to_f64).to_f32
        else
          # Light mooring damping while docked & unmanned so the boat bobs in place beside the pier.
          moor_damp = M::Vec3.new(-lin_vel.x, 0.0_f32, -lin_vel.z) * (buoyant.mass * 1.4_f32 * dt)
          physics.apply_impulse(body, moor_damp)
        end
      end

      private def sync_boarded_player_and_focus(world : Garnet::World) : Nil
        state = world.resource(SailingState)
        ocean = world.resource(Simulation)
        sync_boat_ocean_state(world, state, ocean)

        if state.aboard? && (boat = state.boat) && !boat.dead?
          sync_boarded_koa(world, boat, ocean)
        elsif koa = first_player(world)
          sync_on_foot_focus(koa, state, ocean)
        end
      end

      private def sync_boat_ocean_state(world : Garnet::World, state : SailingState, ocean : Simulation) : Nil
        boat = state.boat
        if boat.nil? || boat.dead?
          ocean.boat_inv_matrix = nil
          ocean.boat_submersion = 0.0_f32
          ocean.boat_velocity = M::Vec3.new
          return
        end

        world_mat = @scene.world_transform_3d(boat)
        ocean.boat_inv_matrix = state.righting.inverted? ? nil : world_mat.inverse_affine_3d?
        boat_pos = world_mat.translation
        ocean.boat_world_y = boat_pos.y
        water_y = ocean.waves.sample(boat_pos.x, boat_pos.z, ocean.sim_time).height
        ocean.boat_submersion = ((water_y + 0.65_f32 - boat_pos.y) / 0.70_f32).clamp(0.0_f32, 1.0_f32)
        ocean.boat_velocity = read_body_velocity(world, boat)
      end

      private def read_body_velocity(world : Garnet::World, entity : Garnet::Entity) : M::Vec3
        if (phys_plugin = world.plugin?(P3S::Plugin)) && (body = phys_plugin.body?(entity))
          phys_plugin.physics(entity).motion(body).linear
        else
          M::Vec3.new
        end
      end

      private def sync_boarded_koa(world : Garnet::World, boat : Garnet::Entity, ocean : Simulation) : Nil
        seat = boat[Sailboat]?.try(&.seat_offset) || M::Vec3.new(0.0_f32, 0.65_f32, -0.35_f32)
        line = world.resource(SailingState).righting
        seat = line.foot if line.on_keel?
        bpos, koa_pos = if (phys_plugin = world.plugin?(P3S::Plugin)) && (body = phys_plugin.body?(boat))
                          pose = phys_plugin.physics(boat).pose(body)
                          {pose.position, pose.position + pose.orientation.rotate(seat)}
                        else
                          bp = @scene.world_position_3d(boat)
                          {bp, bp + seat}
                        end
        world.query(S::CharacterController3D) do |koa, _|
          koa << S::Transform3D.new(position: koa_pos)
        end
        ocean.set_focus(bpos.x, bpos.z)
      end

      private def sync_on_foot_focus(koa : Garnet::Entity, state : SailingState, ocean : Simulation) : Nil
        kpos = @scene.world_position_3d(koa)
        if (boat = state.boat) && !boat.dead?
          bpos = @scene.world_position_3d(boat)
          dx = bpos.x - kpos.x
          dz = bpos.z - kpos.z
          if dx * dx + dz * dz < 625.0_f32
            ocean.set_focus(kpos.x * 0.35_f32 + bpos.x * 0.65_f32, kpos.z * 0.35_f32 + bpos.z * 0.65_f32)
            return
          end
        end
        ocean.set_focus(kpos.x, kpos.z)
      end

      private def first_player(world : Garnet::World) : Garnet::Entity?
        world.query(S::CharacterController3D, S::Transform3D) do |entity, _, _|
          return entity unless entity.dead?
        end
        nil
      end

      private def boulder_mesh(radius : Float32) : G::Mesh3D
        @boulder_mesh ||= build_icosphere(radius)
      end

      private def boulder_material(density : Float32) : G::Material3D
        color = density > 1.0_f32 ? Garnet::Color.srgb(0.36_f32, 0.40_f32, 0.45_f32) : Garnet::Color.srgb(0.78_f32, 0.48_f32, 0.24_f32)
        G::Materials3D.stylized_lit(tint: color, roughness: 0.72_f32)
      end

      # Builds a low-poly UV sphere mesh for dropped boulders/buoys.
      private def build_icosphere(radius : Float32) : G::Mesh3D
        rings = 10
        segs = 14
        positions = [] of Float32
        normals = [] of Float32
        uvs = [] of Float32
        indices = [] of UInt32

        (0..rings).each do |ring|
          v = ring.to_f32 / rings.to_f32
          phi = v * ::Math::PI.to_f32
          y = ::Math.cos(phi.to_f64).to_f32
          sr = ::Math.sin(phi.to_f64).to_f32
          (0..segs).each do |seg|
            u = seg.to_f32 / segs.to_f32
            theta = u * 6.2831853_f32
            x = sr * ::Math.cos(theta.to_f64).to_f32
            z = sr * ::Math.sin(theta.to_f64).to_f32
            positions << x * radius << y * radius << z * radius
            normals << x << y << z
            uvs << u << v
          end
        end

        stride = segs + 1
        rings.times do |ring|
          segs.times do |seg|
            i0 = (ring * stride + seg).to_u32
            i1 = i0 + 1_u32
            i2 = i0 + stride.to_u32
            i3 = i2 + 1_u32
            indices << i0 << i2 << i1
            indices << i1 << i2 << i3
          end
        end

        G::Mesh3D.new(
          G::Stream(Float32).new(positions),
          G::Stream(UInt32).new(indices),
          uvs: G::Stream(Float32).new(uvs),
          normals: G::Stream(Float32).new(normals),
        )
      end
    end
  end
end
