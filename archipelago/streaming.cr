require "./skyline"
require "./channel"
require "./view"
require "./sea_life"
require "./weather"

module Garnet::Examples::Tideweave::Archipelago
  @[Garnet::SceneData::Component(id: "tideweave.archipelago", version: 1,
    label: "Shattered Sea", category: "World", description: "Stream Tideweave's island terrain and settlements around Koa")]
  struct Overworld < Garnet::Component
    include Garnet::SceneData::Authored
    @[Garnet::SceneData::Property(label: "Terrain distance (cells)", min: 2, max: 8)]
    getter horizon : Int32 = 5

    def initialize(@horizon : Int32 = 5)
    end
  end

  # Shores reach the horizon well before buildings and character colliders
  # are needed. Two independent budgets prevent a dense town from delaying
  # the terrain under the hull. Only nearby islands own these registries.
  class Region
    getter island : Island
    getter ground : D::CellStreamer
    getter details : D::CellStreamer
    @district : District?
    @lock = Mutex.new

    def initialize(@island : Island, @registry : D::Registry, root : Garnet::Entity, horizon : Int32, @skyline : Skyline)
      @ground = D::CellStreamer.new(@registry, parent: root, cell_size: CELL.to_f32,
        load_radius: horizon, max_entities_per_frame: 6)
      @details = D::CellStreamer.new(@registry, parent: root, cell_size: CELL.to_f32,
        load_radius: 2, max_entities_per_frame: 16)
      @ground.register_grid(@skyline.first, @skyline.last) { |coord| build_ground(coord) }
      @details.register_grid(@skyline.first, @skyline.last) { |coord| district.populate(@registry, coord) }
    end

    private def district : District
      @lock.synchronize { @district ||= District.new(@island, @skyline.source, @skyline.landscape) }
    end

    private def build_ground(coord)
      wx, wz = coord.x * CELL, coord.z * CELL
      entity = Garnet::Entity.new
      if field = @skyline.landscape.terrain_at(wx - @island.x, wz - @island.z)
        entity << S::Transform3D.new(position: V.new(wx + CELL // 2, 0, wz + CELL // 2))
        entity << GroundTile.new(coord, field)
      end
      D::Instance.new(entity, {} of String => Garnet::Entity)
    end

    def update(world : Garnet::World, focus : V) : Nil
      @ground.update(world, focus.x, 0_f32, focus.z)
      @details.update(world, focus.x, 0_f32, focus.z)
    end

    def pending? : Bool
      @ground.pending_count > 0 || @details.pending_count > 0
    end

    def close(world : Garnet::World) : Nil
      @details.unload_all(world)
      @ground.unload_all(world)
    end
  end

  class State
    REACH = CELL * (Skyline::RADIUS + 1)
    INDEX = IslandIndex.new(ISLANDS, REACH)
    @neighbors = [] of Island
    @seabed = {} of D::CellCoord => S::Terrain3D
    @quality : Ocean::QualityPreset?
    @shadows : S::CascadedShadow3D?
    @ssao : S::SSAO3D?
    @reflection : S::PlanarReflection3D?

    def track(key : D::CellCoord, field : S::Terrain3D?) : Nil
      if field
        @seabed[key] = field
      else
        @seabed.delete(key)
      end
    end

    # Constant-time height probes for the keel and both outriggers.
    def height(x : Float32, z : Float32) : Float32?
      key = cell(x, z)
      @seabed[key]?.try &.sample_local_height(x - (key.x * CELL + CELL // 2), z - (key.z * CELL + CELL // 2))
    end

    private def cell(x, z)
      D::CellCoord.new((x / CELL).floor.to_i, 0, (z / CELL).floor.to_i)
    end

    getter island : Island = BALOA
    getter focus : V = V.new
    getter regions = {} of String => Region
    @coasts = {} of String => Skyline
    @drawn = Set(D::CellCoord).new
    @channel : Channel?
    getter? ready : Bool = false
    property landing : V?
    getter root : Garnet::Entity?

    def active? : Bool
      !!@root.try { |root| !root.dead? }
    end

    # Keep the two nearest shelves in the water shader even in the middle
    # of a passage, when neither island has any collision terrain loaded.
    def shelter(waves : Ocean::WaveField) : Nil
      first = @island.shelf
      second = nil
      closest = first.distance(@focus.x, @focus.z)
      next_distance = Float32::INFINITY
      @neighbors.each do |isle|
        next if isle.id == @island.id
        shelf = isle.shelf
        distance = shelf.distance(@focus.x, @focus.z)
        if distance < closest
          second, next_distance = first, closest
          first, closest = shelf, distance
        elsif distance < next_distance
          second, next_distance = shelf, distance
        end
      end
      waves.shelf = first
      waves.other_shelf = second
    end

    def settled? : Bool
      active? && @ready && @channel.try(&.cells.pending_count) == 0 &&
        @regions.each_value.none?(&.pending?) && @coasts.each_value.all? { |coast| coast.cells.pending_count == 0 }
    end

    def update(world : Garnet::World, root : Garnet::Entity, map : Overworld, point : V) : Nil
      close(world) if @root && !@root.same?(root)
      root << S::GroupedDraws3D.new unless @root
      @root = root
      quality = world.resource?(Ocean::Simulation).try(&.settings.preset) || Ocean::QualityPreset::High
      apply_quality(root, quality) unless quality == @quality
      radius = {map.horizon, quality.low? ? 3 : (quality.medium? ? 4 : 8)}.min
      @focus = point
      select_islands(world, point)
      registry = world.resource(D::Registry)
      channel = @channel ||= Channel.new(registry, root)
      channel.cells.update(world, point.x, 0_f32, point.z)
      @neighbors.each { |isle| update_coast(world, root, registry, isle, point, radius) }
      update_detail(world, quality)
      @ready = @regions.each_value.all? do |region|
        coord = region.ground.coord_for(point.x, 0_f32, point.z)
        local = region.island.local(point)
        beyond = !((region.island.min_x...region.island.max_x).includes?(local.x) &&
                   (region.island.min_z...region.island.max_z).includes?(local.z))
        beyond || (region.ground.state(coord).loaded? && region.details.state(coord).loaded?)
      end
    end

    private def select_islands(world, point)
      nearby = INDEX.nearby(point)
      unless nearby.same?(@neighbors)
        @neighbors.each do |previous|
          leave(world, previous.id) unless nearby.any? { |candidate| candidate.id == previous.id }
        end
        @neighbors = nearby
      end
      @island = nearby.min_by? { |isle| (isle.world(isle.berth) - point).length_squared } || @island
    end

    private def update_coast(world, root, registry, isle, point, radius)
      dx, dz = point.x - isle.x, point.z - isle.z
      distance = {isle.min_x - dx, dx - isle.max_x, isle.min_z - dz, dz - isle.max_z}.max
      if distance > REACH
        leave(world, isle.id)
        return
      end
      coast = @coasts[isle.id] ||= Skyline.new(isle, registry, root)
      if distance <= CELL * (radius + 1)
        region = @regions[isle.id] ||= Region.new(isle, registry, root, radius, coast)
        region.ground.set_radii(radius)
        region.update(world, point)
      elsif old = @regions.delete(isle.id)
        old.close(world)
      end
      coast.cells.update(world, point.x, 0_f32, point.z)
    end

    private def leave(world, id)
      @regions.delete(id).try &.close(world)
      @coasts.delete(id).try &.cells.unload_all(world)
    end

    # A pier or bridge can span several cells. CharacterController3D
    # samples the ground even with keyboard input disabled. Hold the saved
    # feet in place while asynchronous construction catches up.
    def hold_landing(world) : Nil
      point = @landing || return
      # Respawning can request a landing after this tick's stream update.
      # Readiness from the previous (offshore) cell cannot release Koa.
      if @ready && Course.range(@focus, point) < 0.1_f32 && supported?(world, point)
        @landing = nil
      else
        @ready = false
        if koa = world.first?(S::CharacterController3D).try(&.first)
          koa << S::Transform3D.new(position: point)
        end
      end
    end

    private def supported?(world, point)
      floor = world.resource(Garnet::Scene::CollisionWorld3D).sample_ground_y(world, point.x, point.z)
      return true if (floor - point.y).abs < 0.35
      # If the district changed after the save, release onto the new
      # surface as soon as every nearby source has finished mounting.
      return false if @regions.each_value.any? { |region| region.details.pending_count > 0 }
      world.query(Buildings::TiledDock) { |e, _| return false unless e.has_component?(Buildings::SpawnedDockTag) }
      world.query(Buildings::EnterableBuilding) { |e, _| return false unless e.has_component?(Buildings::SpawnedEnterableTag) }
      true
    end

    # Existing drawables stay visible until a matching patch has actually
    # finished its job. Merely registering a ground probe is too early.
    def swap_coasts(world) : Nil
      @drawn.clear
      world.query(GroundTile, S::Drawables3D) { |_, tile, _| @drawn << tile.coord }
      world.query(Headland) do |entity, shore|
        drawn = @drawn.includes?(shore.coord)
        visible = entity[S::Visibility]?.try(&.visible?) != false
        entity << S::Visibility.new(!drawn) if drawn == visible
      end
    end

    # Keep the authored settings so High restores custom scene properties
    # after a temporary downgrade. No change to collision or the detail ring.
    private def apply_quality(root, quality) : Nil
      unless @quality
        @shadows = root[S::CascadedShadow3D]?
        @ssao = root[S::SSAO3D]?
        @reflection = root[S::PlanarReflection3D]?
      end
      @quality = quality
      lod = case quality
            when .low?    then S::LODSettings3D.low
            when .medium? then S::LODSettings3D.medium
            when .ultra?  then S::LODSettings3D.ultra
            else               S::LODSettings3D.high
            end
      root << lod
      quality_effects(root, quality)
    end

    private def quality_effects(root, quality)
      if shadows = @shadows
        if quality.low? || quality.medium?
          shadows = shadows.copy_with(resolution: {shadows.resolution, quality.low? ? 1024 : 1536}.min,
            cascades: {shadows.cascades, 2}.min, max_distance: {shadows.max_distance, quality.low? ? 80_f32 : 115_f32}.min)
        end
        root << shadows
      end
      if ssao = @ssao
        if quality.low? || quality.medium?
          root.delete(S::SSAO3D)
        else
          root << ssao
        end
      end
      if reflection = @reflection
        if quality.low?
          root.delete(S::PlanarReflection3D)
        elsif quality.medium?
          root << reflection.copy_with(width: {reflection.width, 384}.min, height: {reflection.height, 216}.min)
        else
          root << reflection
        end
      end
    end

    private def update_detail(world : Garnet::World, quality : Ocean::QualityPreset) : Nil
      scale = case quality
              when .low?    then 1.42_f32
              when .medium? then 1.17_f32
              when .ultra?  then 0.87_f32
              else               1_f32
              end
      world.query(GroundTile, S::Transform3D) do |entity, tile, transform|
        delta = transform.position - @focus
        distance = ::Math.hypot(delta.x, delta.z) * scale
        previous = entity[S::Terrain3D]?.try(&.mesh_step)
        # Different entry/exit thresholds prevent rebuilding on every
        # frame when the view rocks on a boundary.
        step = if distance < (previous == 1 ? 106 : 92)
                 1
               elsif distance < (previous == 2 ? 182 : 166)
                 2
               elsif distance < (previous == 4 ? 266 : 250)
                 4
               else
                 8
               end
        entity << tile.field.copy_with(mesh_step: step) unless step == previous
      end
    end

    def close(world : Garnet::World) : Nil
      @regions.each_value &.close(world)
      @regions.clear
      @coasts.each_value &.cells.unload_all(world)
      @coasts.clear
      @neighbors = [] of Island
      @channel.try &.cells.unload_all(world)
      @channel = nil
      @drawn.clear
      @seabed.clear
      @root = nil
      @quality = nil
      @landing = nil
      @ready = false
    end
  end

  class Plugin
    include Garnet::Plugin

    # Workshop's scene view only mounts the island geometry. Preview and
    # the standalone game also install the ocean, input and encounter systems.
    def initialize(*, @simulate : Bool = true)
    end

    def build(world : Garnet::World) : Nil
      state = world.resource(State) { State.new }
      world.schedule.add(:prepare_render, order: -45, name: "tideweave.world.coasts") do |ecs, _|
        state.swap_coasts(ecs) if state.active?
      end
      install_gameplay(world, state) if @simulate
      world.on_add(GroundTile) do |_, tile|
        state.track(tile.coord, tile.field)
        world.resource?(Ocean::Simulation).try &.bathy_dirty = true
      end
      world.on_remove(GroundTile) do |_, tile|
        state.track(tile.coord, nil)
        world.resource?(Ocean::Simulation).try &.bathy_dirty = true
      end
      world.schedule.add(:update, order: -40, name: "tideweave.world.stream") do |ecs, _|
        root = ecs.first?(Overworld).try(&.first)
        if root && (koa = ecs.first?(S::CharacterController3D).try(&.first))
          map = root[Overworld]
          point = koa[S::Transform3D].position
          ecs.defer { state.update(ecs, root, map, point) unless root.dead? }
        elsif state.root
          ecs.defer { state.close(ecs) }
        end
      end
    end

    private def install_gameplay(world, state) : Nil
      world.schedule.add(:update, order: 11, name: "tideweave.world.landing") do |ecs, _|
        state.hold_landing(ecs)
      end
      view = View.new
      weather = Weather.new
      watch_sea_life(world, state)
      world.schedule.add(:post_update, order: 55, name: "tideweave.world.view") do |ecs, seconds|
        next unless state.active?
        view.update(ecs, state, seconds)
        if ocean = ecs.resource?(Ocean::Simulation)
          Channel.animate(ecs, ocean)
          weather.update(ecs, state, ocean)
        end
      end
      journal = world.resource(Journal) { Journal.new }
      world.schedule.add(:post_update, order: 22, name: "tideweave.world.journal") do |ecs, _|
        next unless state.ready?
        journal.visit(state)
        ecs.query(Knot) do |marker, cord|
          next unless journal.knots.includes?(cord.id) && marker.has_component?(D::TriggerZone)
          marker << S::Visibility.new(false)
          marker.delete(D::TriggerZone)
        end
      end
    end

    private def watch_sea_life(world, state)
      wildlife = world.resource(SeaLife) { SeaLife.new }
      scene = Garnet::Scene.new
      world.schedule.add(:post_update, order: 48, name: "tideweave.world.sea_life") do |ecs, seconds|
        helm = ecs.resource(Ocean::SailingState)
        swim = ecs.resource(Ocean::SwimState)
        at_sea = helm.aboard? || swim.swimming? || swim.climbing?
        if at_sea && !helm.lost? && state.active? && !ecs.resource(Encounter::TurnRibbon).active?
          if (boat = helm.boat) && !boat.dead?
            point = scene.world_position_3d(boat)
            ecs.defer { encounter(ecs, state, wildlife, helm, swim, point, seconds) }
          end
        elsif !wildlife.members.empty?
          ecs.defer { wildlife.clear }
        end
      end
    end

    private def encounter(world, state, wildlife, helm, swim, hull, seconds)
      # The flipbook is anchored at Koa's feet. Test contact at chest
      # height until Koa reaches the dry half of a climb.
      exposed = swim.swimming? || (swim.climbing? && swim.climb_elapsed < 0.24_f32)
      victim = swim.position + V.new(0, -Ocean::SwimmingPlugin::SWIM_WATER_OFF_Y - 0.35_f32, 0) if exposed
      safe = !helm.boarded? && !exposed
      sea = world.resource(Ocean::Simulation)
      wildlife.update(world, state.root, sea, victim || hull, helm.heading, helm.speed, seconds, victim: victim, safe: safe)
      hunt = wildlife.hunt || return
      # The chart leaves time running and takes the helm keys. Give
      # them back at the start of the warning, while a turn still works.
      world.resource(Journal).chart_open = false if hunt.immediate_danger?(exposed)
      if hunt.bitten? && victim
        lose_swimmer(world, helm, swim, wildlife)
      elsif hunt.struck? && helm.boarded?
        helm.struck(hunt.side, hunt.hits)
        sea.queue_impulse(Ocean::WaterImpulse.new(hull.x, hull.z, 0_f32, -2.7_f32, 0_f32, 0.85_f32, 1.4_f32))
      end
    end

    private def lose_swimmer(world, helm, swim, wildlife)
      helm.stop_helm
      helm.boarded = false
      helm.lost = true
      swim.reset_to_land
      wildlife.clear
      book = world.resource(Journal)
      book.chart_open = false
      book.dirty = true
    end

    def close(world : Garnet::World) : Nil
      world.resource?(SeaLife).try &.clear
      world.resource?(State).try &.close(world)
    end
  end
end
