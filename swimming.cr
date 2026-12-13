require "garnet-scene/world3d"
require "./ocean"
require "./sailing"

module Garnet::Examples::Tideweave
  module Ocean
    # Overworld aquatic locomotion state for Koa: seamless Land <-> Jumping <->
    # Swimming <-> Climbing-out-of-water (onto piers, shore ledges, or the paraw boat deck).
    enum SwimMode
      Land
      Swimming
      Climbing
      Jumping
    end

    # World resource tracking Koa's current swimming / climbing / jumping state.
    class SwimState
      property mode : SwimMode = SwimMode::Land
      property position : M::Vec3 = M::Vec3.new
      property velocity : M::Vec3 = M::Vec3.new
      property facing : M::Vec3 = M::Vec3.new(0.0_f32, 0.0_f32, 1.0_f32)
      property climb_from : M::Vec3 = M::Vec3.new
      property climb_to : M::Vec3 = M::Vec3.new
      property climb_elapsed : Float32 = 0.0_f32
      property climb_duration : Float32 = 0.50_f32
      property? climb_boards_boat : Bool = false
      property climb_boat : Garnet::Entity? = nil
      property jump_from : M::Vec3 = M::Vec3.new
      property jump_to : M::Vec3 = M::Vec3.new
      property jump_elapsed : Float32 = 0.0_f32
      property jump_duration : Float32 = 0.48_f32
      property jump_peak_lift : Float32 = 0.65_f32
      property last_land_pos : M::Vec3 = M::Vec3.new
      property? last_land_valid : Bool = false
      property ledge_push_time : Float32 = 0.0_f32
      property ripple_timer : Float32 = 0.0_f32
      property? boat_prompt_active : Bool = false
      property? ledge_prompt_active : Bool = false
      property? jump_prompt_active : Bool = false

      def swimming? : Bool
        @mode.swimming?
      end

      def climbing? : Bool
        @mode.climbing?
      end

      def jumping? : Bool
        @mode.jumping?
      end

      def in_water_mode? : Bool
        @mode.swimming? || @mode.climbing? || @mode.jumping?
      end

      def reset_to_land : Nil
        @mode = SwimMode::Land
        @velocity = M::Vec3.new
        @climb_elapsed = 0.0_f32
        @climb_boards_boat = false
        @climb_boat = nil
        @jump_elapsed = 0.0_f32
        @ledge_push_time = 0.0_f32
        @boat_prompt_active = false
        @ledge_prompt_active = false
        @jump_prompt_active = false
      end
    end

    # ECS plugin adding directional swimming, dock/boathouse jump-into-water arcs,
    # water-to-boat boarding, and directional climb-out-of-water mantling onto piers.
    class SwimmingPlugin
      include Garnet::Plugin

      WALK_SHEET  = "char_koa_walk.png"
      SWIM_SHEET  = "char_koa_swim.png"
      CLIMB_SHEET = "char_koa_climb.png"
      JUMP_SHEET  = "char_koa_jump.png"

      SHEET_COLS = 8
      SHEET_ROWS = 4
      DOWN_ROW   = 0
      LEFT_ROW   = 1
      RIGHT_ROW  = 2
      UP_ROW     = 3

      SWIM_ENTER_DEPTH      =  0.56_f32
      WADE_EXIT_DEPTH       =  0.34_f32
      SWIM_SPEED            =   4.6_f32
      SWIM_SPRINT           =   6.8_f32
      SWIM_ACCEL            =   7.8_f32
      SWIM_WATER_OFF_Y      = -1.36_f32
      JUMP_LEDGE_MIN_HEIGHT =  0.35_f32
      JUMP_DURATION         =  0.48_f32
      JUMP_PEAK_LIFT        =  0.65_f32

      BOAT_BOARD_DIST =  5.4_f32
      CLIMB_DURATION  = 0.50_f32

      @scene = Garnet::Scene.new
      @saved_shadow : S::ContactShadow3D = S::ContactShadow3D.new(radius: 0.65_f32)

      def build(world : Garnet::World) : Nil
        world.resource(SwimState) { SwimState.new }

        # Run at order 15: strictly after CharacterController3DPlugin (order 10)
        # and before Flipbook3DPlugin (order 20) so swimming/climbing cleanly owns
        # Koa's water-surface Transform3D and directional Flipbook3D row/frame!
        world.schedule.add(:update, order: 15, name: "tideweave.swimming.update") do |world_ref, seconds|
          step_swimming(world_ref, seconds.clamp(0.0_f32, 0.05_f32))
        end
      end

      def close(world : Garnet::World) : Nil
        world.resource?(SwimState).try &.reset_to_land
      end

      # Places Koa directly into swimming mode at *water_pos* (used when jumping
      # overboard from the paraw boat out in open water).
      def self.enter_water_at(world : Garnet::World, koa : Garnet::Entity, water_pos : M::Vec3) : Nil
        swim = world.resource(SwimState)
        ocean = world.resource(Simulation)
        wy = ocean.sample_for_body(water_pos.x, water_pos.z, 0.35_f32).height
        swim.mode = SwimMode::Swimming
        swim.position = M::Vec3.new(water_pos.x, wy + SWIM_WATER_OFF_Y, water_pos.z)
        swim.velocity = M::Vec3.new
        swim.ledge_push_time = 0.0_f32
        swim.boat_prompt_active = false
        swim.ledge_prompt_active = false
        swim.jump_prompt_active = false
        swim.last_land_valid = false

        koa.delete(S::ContactShadow3D)
        koa << S::Transform3D.new(position: swim.position)
        if ctrl = koa[S::CharacterController3D]?
          koa << ctrl.copy_with(input_enabled: false).with_motion(M::Vec3.new, swim.facing)
        end
        apply_sheet(koa, SWIM_SHEET, fps: 7.0_f32, row: row_for_facing(swim.facing), frame: 0, playing: true)
        ocean.queue_impulse(WaterImpulse.new(water_pos.x, water_pos.z, 0.0_f32, -2.2_f32, 0.0_f32, 0.65_f32, 1.1_f32))
        if ocean.settings.splash_particles?
          ocean.splashes.emit_splash_crown(water_pos.x, wy, water_pos.z, 0.42_f32, 1.6_f32, 0.0_f32, 0.0_f32, 0.95_f32)
        end
      end

      # Begins a directional climb-out animation from the water onto the paraw boat deck.
      def self.begin_climb_onto_boat(world : Garnet::World, koa : Garnet::Entity, boat : Garnet::Entity) : Bool
        return false if koa.dead? || boat.dead?
        swim = world.resource(SwimState)
        scene = Garnet::Scene.new
        from = scene.world_position_3d(koa)
        seat_world = boat_deck_target(world, scene, boat)
        dir = M::Vec3.new(seat_world.x - from.x, 0.0_f32, seat_world.z - from.z)
        dir_len = dir.length
        facing = dir_len > 1e-4_f32 ? dir / dir_len : swim.facing

        swim.mode = SwimMode::Climbing
        swim.velocity = M::Vec3.new
        swim.facing = facing
        swim.climb_from = from
        swim.climb_to = seat_world
        swim.climb_elapsed = 0.0_f32
        swim.climb_duration = CLIMB_DURATION
        swim.climb_boards_boat = true
        swim.climb_boat = boat
        swim.boat_prompt_active = false
        swim.ledge_prompt_active = false

        koa.delete(S::ContactShadow3D)
        if ctrl = koa[S::CharacterController3D]?
          koa << ctrl.copy_with(input_enabled: false)
        end
        apply_sheet(koa, CLIMB_SHEET, fps: 0.0_f32, row: row_for_facing(facing), frame: 0, playing: false)
        true
      end

      # Begins a directional parabolic jump-into-water animation from an elevated
      # dock, boathouse walkway, or pier ledge, transitioning into swimming on splashdown.
      def self.begin_jump_into_water(
        world : Garnet::World,
        koa : Garnet::Entity,
        from : M::Vec3,
        target_xz : M::Vec3,
        facing : M::Vec3,
      ) : Bool
        return false if koa.dead?
        swim = world.resource(SwimState)
        ocean = world.resource(Simulation)
        wy = ocean.sample_for_body(target_xz.x, target_xz.z, 0.35_f32).height

        horiz = M::Vec3.new(facing.x, 0.0_f32, facing.z)
        hlen = horiz.length
        dir = hlen > 1e-4_f32 ? horiz / hlen : swim.facing

        swim.mode = SwimMode::Jumping
        swim.velocity = M::Vec3.new
        swim.facing = dir
        swim.position = from
        swim.jump_from = from
        swim.jump_to = M::Vec3.new(target_xz.x, wy + SWIM_WATER_OFF_Y, target_xz.z)
        swim.jump_elapsed = 0.0_f32
        swim.jump_duration = JUMP_DURATION
        swim.jump_peak_lift = JUMP_PEAK_LIFT
        swim.boat_prompt_active = false
        swim.ledge_prompt_active = false
        swim.jump_prompt_active = false
        swim.last_land_valid = false

        koa.delete(S::ContactShadow3D)
        koa << S::Transform3D.new(position: from)
        if ctrl = koa[S::CharacterController3D]?
          koa << ctrl.copy_with(input_enabled: false).with_motion(M::Vec3.new, dir)
        end
        apply_sheet(koa, JUMP_SHEET, fps: 0.0_f32, row: row_for_facing(dir), frame: 0, playing: false)
        true
      end

      def self.boat_deck_target(world : Garnet::World, scene : Garnet::Scene, boat : Garnet::Entity) : M::Vec3
        seat = boat[Sailboat]?.try(&.seat_offset) || M::Vec3.new(0.0_f32, 0.82_f32, 0.75_f32)
        line = world.resource(SailingState).righting
        seat = line.foot if line.inverted?
        if (phys_plugin = world.plugin?(P3S::Plugin)) && (body = phys_plugin.body?(boat))
          pose = phys_plugin.physics(boat).pose(body)
          pose.position + pose.orientation.rotate(seat)
        else
          scene.world_position_3d(boat) + seat
        end
      end

      def self.row_for_facing(facing : M::Vec3) : Int32
        if facing.x.abs > facing.z.abs
          facing.x < 0.0_f32 ? LEFT_ROW : RIGHT_ROW
        else
          facing.z < 0.0_f32 ? UP_ROW : DOWN_ROW
        end
      end

      def self.apply_sheet(
        koa : Garnet::Entity,
        sheet : String,
        *,
        fps : Float32,
        row : Int32,
        frame : Int32,
        playing : Bool,
      ) : Nil
        cur = koa[S::Flipbook3D]?
        w = cur ? cur.width : 1.85_f32
        h = cur ? cur.height : 2.38_f32
        casts = cur ? cur.casts_shadow? : true
        tint = cur ? cur.tint : Garnet::Color::WHITE
        elapsed = 0.0_f32
        texture : Garnet::Graphics::Texture? = nil
        rebuild = true
        if cur && cur.texture_asset == sheet
          elapsed = cur.elapsed
          texture = cur.texture
          rebuild = (cur.row != row || cur.frame != frame)
        end
        next_fb = S::Flipbook3D.new(
          columns: SHEET_COLS,
          rows: SHEET_ROWS,
          row: row,
          frame: frame,
          fps: fps,
          elapsed: elapsed,
          width: w,
          height: h,
          playing: playing,
          casts_shadow: casts,
          tint: tint,
          texture: texture,
          texture_asset: sheet,
          down_row: DOWN_ROW,
          up_row: UP_ROW,
          left_row: LEFT_ROW,
          right_row: RIGHT_ROW,
        )
        # Clear Drawables3D whenever switching sheets, directional rows, or explicit
        # frames so Flipbook3DPlugin rebuilds the billboard texture/UVs immediately.
        koa.delete(S::Drawables3D) if rebuild
        koa << next_fb
      end

      private def step_swimming(world : Garnet::World, dt : Float32) : Nil
        return if dt <= 0.0_f32
        return if (map = world.resource?(Archipelago::State)) && map.active? && !map.ready?
        swim = world.resource(SwimState)
        sailing = world.resource(SailingState)
        return if sailing.lost?
        if world_pauses_swimming?(world, sailing)
          swim.reset_to_land if swim.in_water_mode? && !sailing.boarded?
          return
        end

        koa = find_player(world) || return
        advance_mode(world, koa, swim, sailing, dt)
      end

      private def advance_mode(world, koa, swim, sailing, dt)
        case swim.mode
        when .land?     then check_water_entry(world, koa, swim)
        when .swimming? then step_active_swim(world, koa, swim, sailing, dt)
        when .climbing? then step_active_climb(world, koa, swim, dt)
        when .jumping?  then step_active_jump(world, koa, swim, dt)
        end
      end

      private def world_pauses_swimming?(world : Garnet::World, sailing : SailingState) : Bool
        sailing.aboard? || (world.resource?(Encounter::TurnRibbon).try(&.active?) || false)
      end

      private def check_water_entry(world : Garnet::World, koa : Garnet::Entity, swim : SwimState) : Nil
        ocean = world.resource(Simulation)
        collision = world.resource?(Garnet::Scene::CollisionWorld3D) || return
        pos = @scene.world_position_3d(koa)
        water_y = ocean.sample_for_body(pos.x, pos.z, 0.35_f32).height
        ground_y = sample_land_or_seabed_y(world, pos.x, pos.z, pos.y, water_y)

        ensure_land_sheet(koa)

        if water_y - ground_y > SWIM_ENTER_DEPTH &&
           (pos.y < water_y + 0.25_f32 || (swim.last_land_valid? && swim.last_land_pos.y > water_y + JUMP_LEDGE_MIN_HEIGHT))
          enter_or_jump_into_water(world, koa, swim, ocean, collision, pos, water_y)
          return
        end

        # Remember Koa's latest elevated footing so stepping off a dock or boathouse
        # ledge launches a jump arc instead of snapping directly underwater.
        swim.last_land_pos = pos
        swim.last_land_valid = true

        check_proactive_ledge_jump(world, koa, swim, ocean, collision, pos, water_y)
      end

      private def ensure_land_sheet(koa : Garnet::Entity) : Nil
        fb = koa[S::Flipbook3D]? || return
        known = fb.texture_asset == WALK_SHEET || fb.texture_asset == SWIM_SHEET ||
                fb.texture_asset == CLIMB_SHEET || fb.texture_asset == JUMP_SHEET
        return if known
        SwimmingPlugin.apply_sheet(koa, WALK_SHEET, fps: 10.0_f32, row: DOWN_ROW, frame: 0, playing: false)
      end

      private def enter_or_jump_into_water(
        world : Garnet::World,
        koa : Garnet::Entity,
        swim : SwimState,
        ocean : Simulation,
        collision : Garnet::Scene::CollisionWorld3D,
        pos : M::Vec3,
        water_y : Float32,
      ) : Nil
        save_shadow_and_facing(koa, swim)
        if swim.last_land_valid? && swim.last_land_pos.y > water_y + JUMP_LEDGE_MIN_HEIGHT
          step_delta = M::Vec3.new(pos.x - swim.last_land_pos.x, 0.0_f32, pos.z - swim.last_land_pos.z)
          dir = step_delta.length > 0.02_f32 ? step_delta.normalized : swim.facing
          target = resolve_jump_landing(world, ocean, collision, swim.last_land_pos, dir, fallback: pos)
          SwimmingPlugin.begin_jump_into_water(world, koa, swim.last_land_pos, target, dir)
        else
          SwimmingPlugin.enter_water_at(world, koa, pos)
        end
      end

      private def check_proactive_ledge_jump(
        world : Garnet::World,
        koa : Garnet::Entity,
        swim : SwimState,
        ocean : Simulation,
        collision : Garnet::Scene::CollisionWorld3D,
        pos : M::Vec3,
        water_y : Float32,
      ) : Nil
        unless pos.y > water_y + JUMP_LEDGE_MIN_HEIGHT
          swim.jump_prompt_active = false
          return
        end

        facing = koa[S::CharacterController3D]?.try(&.facing) || swim.facing
        target = find_jumpable_water_edge(world, ocean, collision, pos, facing)
        unless target
          swim.jump_prompt_active = false
          return
        end

        unless swim.jump_prompt_active?
          swim.jump_prompt_active = true
          koa << S::FloatingPopup.new(
            text: "Press Space to jump in",
            color: Garnet::Color.srgb(0.62_f32, 0.96_f32, 1.0_f32),
            lifetime: 2.0_f32,
            rise_speed: 0.5_f32,
            offset: M::Vec3.new(0.0_f32, 2.4_f32, 0.0_f32),
          )
        end
        if space_pressed?(world)
          save_shadow_and_facing(koa, swim)
          SwimmingPlugin.begin_jump_into_water(world, koa, pos, target, facing)
        end
      end

      private def save_shadow_and_facing(koa : Garnet::Entity, swim : SwimState) : Nil
        if shadow = koa[S::ContactShadow3D]?
          @saved_shadow = shadow
        end
        if ctrl = koa[S::CharacterController3D]?
          swim.facing = ctrl.facing
        end
      end

      private def space_pressed?(world : Garnet::World) : Bool
        return false if world.resource?(Archipelago::Journal).try(&.chart_open?)
        devices = world.resource?(Garnet::Input::Devices) || return false
        devices.keyboard.pressed?(Garnet::Input::Key::Space)
      end

      # Probes ahead from an elevated dock/boathouse ledge to detect open deep water
      # right beyond the edge (mirror of `find_climbable_ledge`).
      private def find_jumpable_water_edge(
        world : Garnet::World,
        ocean : Simulation,
        collision : Garnet::Scene::CollisionWorld3D,
        pos : M::Vec3,
        facing : M::Vec3,
      ) : M::Vec3?
        horiz = M::Vec3.new(facing.x, 0.0_f32, facing.z)
        hlen = horiz.length
        return if hlen <= 1e-4_f32
        dir = horiz / hlen

        edge_seen = false
        best : M::Vec3? = nil
        {0.85_f32, 1.45_f32, 2.05_f32}.each_with_index do |dist, idx|
          # Only show the jump prompt / allow Space-jump when standing near an actual edge.
          break if idx == 2 && !edge_seen
          px = pos.x + dir.x * dist
          pz = pos.z + dir.z * dist
          break if collision.blocked?(world, px, pz, 0.35_f32, above: pos.y + 0.25_f32)
          wy = ocean.sample_for_body(px, pz, 0.35_f32).height
          gy = sample_land_or_seabed_y(world, px, pz, pos.y, wy)
          if wy - gy > SWIM_ENTER_DEPTH
            edge_seen = true
            best = M::Vec3.new(px, wy, pz)
          elsif edge_seen
            # Do not jump across a narrow slip onto a far walkway.
            break
          end
        end
        best
      end

      # Projects a step-off from an elevated dock/boathouse edge forward over open water
      # while avoiding any solid wall/post or landing back on a far walkway.
      private def resolve_jump_landing(
        world : Garnet::World,
        ocean : Simulation,
        collision : Garnet::Scene::CollisionWorld3D,
        from : M::Vec3,
        dir : M::Vec3,
        fallback : M::Vec3,
      ) : M::Vec3
        best = fallback
        {0.75_f32, 1.20_f32, 1.65_f32}.each do |dist|
          px = from.x + dir.x * dist
          pz = from.z + dir.z * dist
          break if collision.blocked?(world, px, pz, 0.40_f32, above: from.y + 0.25_f32)
          wy = ocean.sample_for_body(px, pz, 0.35_f32).height
          gy = sample_land_or_seabed_y(world, px, pz, from.y, wy)
          break unless wy - gy > SWIM_ENTER_DEPTH
          best = M::Vec3.new(px, wy, pz)
        end
        best
      end

      # Samples terrain + walkable decks at `(x, z)`, falling back to deep open ocean
      # (`water_y - 4.0`) instead of `current_y` when beyond the terrain mesh bounds.
      private def sample_land_or_seabed_y(
        world : Garnet::World,
        x : Float32,
        z : Float32,
        current_y : Float32,
        water_y : Float32,
      ) : Float32
        best : Float32? = world.resource?(Garnet::Scene::TerrainSampler).try(&.sample_height(world, x, z))
        world.query(S::WalkSurface3D) do |entity, surf|
          next if entity.dead?
          sy = walk_surface_y_at(entity, surf, x, z, pad: 0.0_f32)
          next unless sy
          next if sy > current_y + surf.step_height
          best = best ? {best, sy}.max : sy
        end
        best || (water_y - 4.0_f32)
      end

      private def walk_surface_y_at(
        entity : Garnet::Entity,
        surf : S::WalkSurface3D,
        x : Float32,
        z : Float32,
        *,
        pad : Float32 = 0.0_f32,
      ) : Float32?
        mat = @scene.world_transform_3d(entity)
        ox = mat[0, 3]; oy = mat[1, 3]; oz = mat[2, 3]
        yaw = ::Math.atan2(mat[0, 2].to_f64, mat[2, 2].to_f64).to_f32
        ca = ::Math.cos(yaw.to_f64).to_f32
        sa = ::Math.sin(yaw.to_f64).to_f32
        dx = x - ox; dz = z - oz
        lx = dx * ca - dz * sa
        lz = dx * sa + dz * ca
        return unless lx.abs <= surf.width * 0.5_f32 + pad && lz.abs <= surf.depth * 0.5_f32 + pad
        oy + surf.surface_y + lz * surf.slope_z
      end

      private def step_active_swim(
        world : Garnet::World,
        koa : Garnet::Entity,
        swim : SwimState,
        sailing : SailingState,
        dt : Float32,
      ) : Nil
        ocean = world.resource(Simulation)
        collision = world.resource?(Garnet::Scene::CollisionWorld3D)
        pos = swim.position

        mx, mz, sprint, press_action = read_swim_input(world)
        mx, mz, mag = normalize_swim_axes(mx, mz)
        swim.facing = M::Vec3.new(mx, 0.0_f32, mz) if mag > 0.05_f32

        return if try_water_boat_board(world, koa, swim, sailing, pos, press_action)
        return if collision && try_ledge_climb(world, koa, swim, ocean, collision, pos, mag, press_action, dt)

        advance_swim_motion(world, koa, swim, ocean, collision, pos, mx, mz, sprint, dt)
      end

      private def normalize_swim_axes(mx : Float32, mz : Float32) : Tuple(Float32, Float32, Float32)
        mag = ::Math.sqrt((mx * mx + mz * mz).to_f64).to_f32
        return {mx / mag, mz / mag, 1.0_f32} if mag > 1.0_f32
        return {mx / mag, mz / mag, mag} if mag > 0.05_f32
        {mx, mz, mag}
      end

      private def advance_swim_motion(
        world : Garnet::World,
        koa : Garnet::Entity,
        swim : SwimState,
        ocean : Simulation,
        collision : Garnet::Scene::CollisionWorld3D?,
        pos : M::Vec3,
        mx : Float32,
        mz : Float32,
        sprint : Bool,
        dt : Float32,
      ) : Nil
        speed = sprint ? SWIM_SPRINT : SWIM_SPEED
        blend = (1.0_f32 - ::Math.exp((-SWIM_ACCEL * dt).to_f64)).to_f32
        vx = damp_axis(swim.velocity.x, mx * speed, blend)
        vz = damp_axis(swim.velocity.z, mz * speed, blend)
        swim.velocity = M::Vec3.new(vx, 0.0_f32, vz)

        next_x = pos.x + vx * dt
        next_z = pos.z + vz * dt
        water_y = ocean.sample_for_body(next_x, next_z, 0.35_f32).height

        if collision
          resolved = collision.resolve_xz(world, M::Vec3.new(next_x, water_y, next_z), 0.48_f32, ignore: koa)
          next_x = resolved.x
          next_z = resolved.z
          ground_y = sample_land_or_seabed_y(world, next_x, next_z, water_y, water_y)
          if water_y - ground_y < WADE_EXIT_DEPTH
            exit_to_land(koa, swim, M::Vec3.new(next_x, ground_y, next_z))
            return
          end
        end

        swim.position = M::Vec3.new(next_x, water_y + SWIM_WATER_OFF_Y, next_z)
        koa << S::Transform3D.new(position: swim.position)
        if ctrl = koa[S::CharacterController3D]?
          koa << ctrl.copy_with(input_enabled: false).with_motion(swim.velocity, swim.facing)
        end
        update_swim_visuals_and_ripples(koa, swim, ocean, next_x, next_z, vx, vz, sprint, dt)
      end

      private def damp_axis(cur : Float32, target : Float32, blend : Float32) : Float32
        val = cur + (target - cur) * blend
        (val.abs < 0.01_f32 && target == 0.0_f32) ? 0.0_f32 : val
      end

      private def update_swim_visuals_and_ripples(
        koa : Garnet::Entity,
        swim : SwimState,
        ocean : Simulation,
        wx : Float32,
        wz : Float32,
        vx : Float32,
        vz : Float32,
        sprint : Bool,
        dt : Float32,
      ) : Nil
        spd = ::Math.sqrt((vx * vx + vz * vz).to_f64).to_f32
        target_fps = spd > 0.35_f32 ? (sprint ? 12.5_f32 : 9.5_f32) : 5.0_f32
        row = SwimmingPlugin.row_for_facing(swim.facing)
        cur_frame = koa[S::Flipbook3D]?.try(&.frame) || 0
        SwimmingPlugin.apply_sheet(koa, SWIM_SHEET, fps: target_fps, row: row, frame: cur_frame, playing: true)

        swim.ripple_timer += dt
        return unless spd > 0.45_f32 && swim.ripple_timer >= 0.11_f32
        swim.ripple_timer = 0.0_f32
        ocean.queue_impulse(WaterImpulse.new(
          x: wx, z: wz,
          vx: vx * 0.45_f32, vy: -0.35_f32, vz: vz * 0.45_f32,
          radius: 0.52_f32, strength: 0.65_f32,
        ))
      end

      private def try_water_boat_board(
        world : Garnet::World,
        koa : Garnet::Entity,
        swim : SwimState,
        sailing : SailingState,
        pos : M::Vec3,
        triggered : Bool,
      ) : Bool
        boat = sailing.boat
        if boat.nil? || boat.dead?
          swim.boat_prompt_active = false
          return false
        end
        bpos = @scene.world_position_3d(boat)
        dist = ::Math.hypot(pos.x - bpos.x, pos.z - bpos.z).to_f32
        if dist <= BOAT_BOARD_DIST
          unless swim.boat_prompt_active?
            swim.boat_prompt_active = true
            boat << S::FloatingPopup.new(
              text: sailing.righting.inverted? ? "E / Space to climb onto the keel" : "Press E / Space to climb aboard",
              color: Garnet::Color.srgb(0.60_f32, 0.98_f32, 0.92_f32),
              lifetime: 2.6_f32,
              rise_speed: 0.5_f32,
              offset: M::Vec3.new(0.0_f32, 2.2_f32, 0.0_f32),
            )
          end
          if triggered
            return SwimmingPlugin.begin_climb_onto_boat(world, koa, boat)
          end
        else
          swim.boat_prompt_active = false
        end
        false
      end

      private def try_ledge_climb(
        world : Garnet::World,
        koa : Garnet::Entity,
        swim : SwimState,
        ocean : Simulation,
        collision : Garnet::Scene::CollisionWorld3D,
        pos : M::Vec3,
        input_mag : Float32,
        triggered : Bool,
        dt : Float32,
      ) : Bool
        target = find_climbable_ledge(world, ocean, collision, pos, swim.facing)
        unless target
          swim.ledge_push_time = 0.0_f32
          swim.ledge_prompt_active = false
          return false
        end

        unless swim.ledge_prompt_active?
          swim.ledge_prompt_active = true
          koa << S::FloatingPopup.new(
            text: "Press Space / E to climb up",
            color: Garnet::Color.srgb(0.95_f32, 0.96_f32, 0.72_f32),
            lifetime: 2.0_f32,
            rise_speed: 0.5_f32,
            offset: M::Vec3.new(0.0_f32, 2.4_f32, 0.0_f32),
          )
        end

        swim.ledge_push_time = input_mag > 0.35_f32 ? (swim.ledge_push_time + dt) : 0.0_f32
        return false unless triggered || swim.ledge_push_time >= 0.22_f32

        dir = M::Vec3.new(target.x - pos.x, 0.0_f32, target.z - pos.z)
        dlen = dir.length
        facing = dlen > 1e-4_f32 ? dir / dlen : swim.facing

        swim.mode = SwimMode::Climbing
        swim.velocity = M::Vec3.new
        swim.facing = facing
        swim.climb_from = pos
        swim.climb_to = target
        swim.climb_elapsed = 0.0_f32
        swim.climb_duration = CLIMB_DURATION
        swim.climb_boards_boat = false
        swim.climb_boat = nil
        swim.ledge_push_time = 0.0_f32
        swim.ledge_prompt_active = false

        SwimmingPlugin.apply_sheet(koa, CLIMB_SHEET, fps: 0.0_f32, row: SwimmingPlugin.row_for_facing(facing), frame: 0, playing: false)
        true
      end

      private def find_climbable_ledge(
        world : Garnet::World,
        ocean : Simulation,
        collision : Garnet::Scene::CollisionWorld3D,
        pos : M::Vec3,
        facing : M::Vec3,
      ) : M::Vec3?
        water_y = ocean.sample_for_body(pos.x, pos.z, 0.35_f32).height
        # Probe ahead along facing direction for piers (`WalkSurface3D`) or raised shore banks.
        {0.95_f32, 1.45_f32}.each do |dist|
          px = pos.x + facing.x * dist
          pz = pos.z + facing.z * dist
          ledge_y = sample_climb_surface_y(world, collision, px, pz, water_y)
          next unless ledge_y
          next if ledge_y < water_y + 0.14_f32 || ledge_y > water_y + 2.0_f32
          next if collision.blocked?(world, px, pz, 0.35_f32, above: ledge_y + 0.35_f32)
          return M::Vec3.new(px, ledge_y, pz)
        end
        nil
      end

      private def sample_climb_surface_y(
        world : Garnet::World,
        collision : Garnet::Scene::CollisionWorld3D,
        x : Float32,
        z : Float32,
        water_y : Float32,
      ) : Float32?
        best : Float32? = world.resource?(Garnet::Scene::TerrainSampler).try(&.sample_height(world, x, z))
        world.query(S::WalkSurface3D) do |entity, surf|
          next if entity.dead?
          sy = walk_surface_y_at(entity, surf, x, z, pad: 0.15_f32)
          next unless sy
          next if sy > water_y + 2.2_f32
          best = best ? {best, sy}.max : sy
        end
        best
      end

      private def step_active_climb(world : Garnet::World, koa : Garnet::Entity, swim : SwimState, dt : Float32) : Nil
        swim.climb_elapsed += dt
        t = (swim.climb_elapsed / {swim.climb_duration, 0.05_f32}.max).clamp(0.0_f32, 1.0_f32)

        # Track moving boat deck dynamically when climbing aboard!
        if swim.climb_boards_boat? && (boat = swim.climb_boat) && !boat.dead?
          swim.climb_to = SwimmingPlugin.boat_deck_target(world, @scene, boat)
        end

        # Smooth mantle arc: rise cleanly first (hands pulling chest up), then step forward onto surface.
        ease_y = 1.0_f32 - (1.0_f32 - t) * (1.0_f32 - t)
        ease_xz = t * t * (3.0_f32 - 2.0_f32 * t)
        arc_lift = ::Math.sin(t * ::Math::PI.to_f32).to_f32 * 0.28_f32
        cx = swim.climb_from.x + (swim.climb_to.x - swim.climb_from.x) * ease_xz
        cz = swim.climb_from.z + (swim.climb_to.z - swim.climb_from.z) * ease_xz
        cy = swim.climb_from.y + (swim.climb_to.y - swim.climb_from.y) * ease_y + arc_lift
        swim.position = M::Vec3.new(cx, cy, cz)
        koa << S::Transform3D.new(position: swim.position)
        if ctrl = koa[S::CharacterController3D]?
          koa << ctrl.copy_with(input_enabled: false).with_motion(M::Vec3.new, swim.facing)
        end

        frame = (t * (SHEET_COLS - 1).to_f32).round.to_i.clamp(0, SHEET_COLS - 1)
        SwimmingPlugin.apply_sheet(
          koa,
          CLIMB_SHEET,
          fps: 0.0_f32,
          row: SwimmingPlugin.row_for_facing(swim.facing),
          frame: frame,
          playing: false,
        )

        if t >= 1.0_f32
          if swim.climb_boards_boat?
            swim.reset_to_land
            koa << @saved_shadow
            SwimmingPlugin.apply_sheet(koa, WALK_SHEET, fps: 10.0_f32, row: DOWN_ROW, frame: 0, playing: false)
            line = world.resource(SailingState).righting
            if line.inverted?
              line.climb
            else
              BuoyancyAndSailingPlugin.board_boat(world)
            end
          else
            exit_to_land(koa, swim, swim.climb_to)
          end
        end
      end

      private def step_active_jump(world : Garnet::World, koa : Garnet::Entity, swim : SwimState, dt : Float32) : Nil
        swim.jump_elapsed += dt
        t = (swim.jump_elapsed / {swim.jump_duration, 0.05_f32}.max).clamp(0.0_f32, 1.0_f32)

        # Ballistic jump arc: spring upward above the dock edge (apex ~t=0.30) then plunge into water.
        y0 = swim.jump_from.y
        y1 = swim.jump_to.y
        drop = {y0 - y1, 0.05_f32}.max
        lift = swim.jump_peak_lift
        b = 2.0_f32 * lift + ::Math.sqrt((4.0_f32 * lift * lift + 4.0_f32 * lift * drop).to_f64).to_f32
        c = b + drop
        cy = y0 + b * t - c * t * t

        ease_xz = (t * (1.15_f32 - 0.15_f32 * t)).clamp(0.0_f32, 1.0_f32)
        cx = swim.jump_from.x + (swim.jump_to.x - swim.jump_from.x) * ease_xz
        cz = swim.jump_from.z + (swim.jump_to.z - swim.jump_from.z) * ease_xz

        swim.position = M::Vec3.new(cx, cy, cz)
        koa << S::Transform3D.new(position: swim.position)
        if ctrl = koa[S::CharacterController3D]?
          koa << ctrl.copy_with(input_enabled: false).with_motion(M::Vec3.new, swim.facing)
        end

        frame = (t * (SHEET_COLS - 1).to_f32).round.to_i.clamp(0, SHEET_COLS - 1)
        SwimmingPlugin.apply_sheet(
          koa,
          JUMP_SHEET,
          fps: 0.0_f32,
          row: SwimmingPlugin.row_for_facing(swim.facing),
          frame: frame,
          playing: false,
        )

        if t >= 1.0_f32
          SwimmingPlugin.enter_water_at(world, koa, swim.jump_to)
        end
      end

      private def exit_to_land(koa : Garnet::Entity, swim : SwimState, land_pos : M::Vec3) : Nil
        facing = swim.facing
        swim.reset_to_land
        swim.last_land_pos = land_pos
        swim.last_land_valid = true
        koa << S::Transform3D.new(position: land_pos)
        koa << @saved_shadow
        if ctrl = koa[S::CharacterController3D]?
          koa << ctrl.copy_with(input_enabled: true).with_motion(M::Vec3.new, facing)
        end
        SwimmingPlugin.apply_sheet(koa, WALK_SHEET, fps: 10.0_f32, row: SwimmingPlugin.row_for_facing(facing), frame: 0, playing: false)
      end

      private def read_swim_input(world : Garnet::World) : Tuple(Float32, Float32, Bool, Bool)
        return {0_f32, 0_f32, false, false} if world.resource?(Archipelago::Journal).try(&.chart_open?)
        devices = world.resource?(Garnet::Input::Devices) || return {0.0_f32, 0.0_f32, false, false}
        kb = devices.keyboard
        mx = axis_held(kb, Garnet::Input::Key::D, Garnet::Input::Key::Right) -
             axis_held(kb, Garnet::Input::Key::A, Garnet::Input::Key::Left)
        mz = axis_held(kb, Garnet::Input::Key::S, Garnet::Input::Key::Down) -
             axis_held(kb, Garnet::Input::Key::W, Garnet::Input::Key::Up)
        sprint = kb.held?(Garnet::Input::Key::LeftShift) || kb.held?(Garnet::Input::Key::RightShift)
        action = kb.pressed?(Garnet::Input::Key::E) || kb.pressed?(Garnet::Input::Key::Space)
        {mx, mz, sprint, action}
      end

      private def axis_held(kb : Garnet::Input::Keyboard, primary : Garnet::Input::Key, alt : Garnet::Input::Key) : Float32
        (kb.held?(primary) || kb.held?(alt)) ? 1.0_f32 : 0.0_f32
      end

      private def find_player(world : Garnet::World) : Garnet::Entity?
        world.query(S::CharacterController3D, S::Transform3D) do |entity, _, _|
          return entity unless entity.dead?
        end
        nil
      end
    end
  end
end
