require "./game_files"
require "garnet-building"
require "garnet-graphics-stb"
require "garnet-model-gltf"
require "garnet-physics3d-scene"
require "garnet-scene-data/runtime"
require "garnet-scene/world3d"
require "digest/sha256"

module Garnet::Examples::Tideweave
  # Runtime integration of `garnet-building` for Tideweave's coastal districts.
  #
  # Supports two authored building components:
  # 1. `tideweave.enterable_building` — spawns a `garnet-building-v1` tile-composed
  #    enterable building (`building_blueprint.json` + modular `pieces/*.glb` +
  #    shared full-PBR `interior_props/ready_glb/*.glb`) with:
  #      - Content-deduplicated GPU textures & cached `TileAsset`s across all
  #        12 buildings and 77 shared interior props.
  #      - Automatic roof, upper-floor, and camera-facing wall cutaway driven by
  #        `Garnet::Building::Plugin` as Koa enters and climbs stories.
  #      - Proximity-driven hinged doors (`BuildingDoor`).
  #      - Walkable elevated decks & sloped stair ramps (`WalkSurface3D`).
  #      - Door-gapped perimeter exterior wall colliders (`Physics3D::Scene::Collider`).
  # 2. `tideweave.dynamic_building` — compiles legacy Wang-corner `.building.json`
  #    + `.btheme.json` splat meshes and socketed micro-props.
  module Buildings
    alias B = Garnet::Building
    alias G = Garnet::Graphics
    alias M = Garnet::Math
    alias S = Garnet::Scene::Components
    alias P = Garnet::Physics3D::Scene

    BALOA_WATER_Y = -0.32_f32

    @[Garnet::SceneData::Component(
      id: "tideweave.enterable_building",
      version: 1,
      label: "Enterable Building",
      category: "Architecture",
      description: "Spawns a modular enterable garnet-building-v1 blueprint with floor-hiding cutaway, hinged doors, walkable floors/stairs, and door-gapped wall colliders",
    )]
    struct EnterableBuilding < Garnet::Component
      include Garnet::SceneData::Authored

      @[Garnet::SceneData::Property(label: "Blueprint Path")]
      getter blueprint : String = ""

      @[Garnet::SceneData::Property(label: "Cutaway Mode")]
      getter cutaway_mode : String = "complete"

      @[Garnet::SceneData::Property(label: "Fade Speed")]
      getter fade_speed : Float32 = 6.0_f32

      @[Garnet::SceneData::Property(label: "Min Opacity")]
      getter min_opacity : Float32 = 0.0_f32

      @[Garnet::SceneData::Property(label: "Auto-Open Doors")]
      getter? auto_open_doors : Bool = true

      @[Garnet::SceneData::Property(label: "Door Trigger Radius")]
      getter door_trigger_radius : Float32 = 2.8_f32

      @[Garnet::SceneData::Property(label: "Interior Light")]
      getter? interior_light : Bool = true

      def initialize(
        @blueprint : String = "",
        @cutaway_mode : String = "complete",
        @fade_speed : Float32 = 6.0_f32,
        @min_opacity : Float32 = 0.0_f32,
        @auto_open_doors : Bool = true,
        @door_trigger_radius : Float32 = 2.8_f32,
        @interior_light : Bool = true,
      )
      end

      def cutaway_config : B::Components::BuildingCutaway
        mode = @cutaway_mode == "partial" ? B::CutawayMode::Partial : B::CutawayMode::CompleteFade
        B::Components::BuildingCutaway.new(
          wall_mode: mode,
          fade_speed: @fade_speed,
          min_opacity: @min_opacity,
        )
      end
    end

    # Tag attached once an `EnterableBuilding` entity has been spawned.
    struct SpawnedEnterableTag < Garnet::Component
      getter building_entity : Garnet::Entity
      getter? auto_open_doors : Bool
      getter door_trigger_radius : Float32
      getter light_entities : Array(Garnet::Entity)

      def initialize(
        @building_entity : Garnet::Entity,
        @auto_open_doors : Bool = true,
        @door_trigger_radius : Float32 = 2.8_f32,
        @light_entities : Array(Garnet::Entity) = [] of Garnet::Entity,
      )
      end
    end

    @[Garnet::SceneData::Component(
      id: "tideweave.tiled_dock",
      version: 1,
      label: "Tiled Dock",
      category: "Architecture",
      description: "Dynamically auto-tiles a contiguous 3D dock network from a garnet-dock-v1 grid document with curbs, bollards, railings, lanterns, beach stairs, and merged walkable surfaces",
    )]
    struct TiledDock < Garnet::Component
      include Garnet::SceneData::Authored

      @[Garnet::SceneData::Property(label: "Dock Document")]
      getter document : String = ""

      @[Garnet::SceneData::Property(label: "Lantern Lights")]
      getter? lantern_lights : Bool = true

      def initialize(@document : String = "", @lantern_lights : Bool = true)
      end
    end

    # Tag attached once a `TiledDock` entity has been compiled & spawned.
    struct SpawnedDockTag < Garnet::Component
      getter dock_entity : Garnet::Entity
      getter document : String

      def initialize(@dock_entity : Garnet::Entity, @document : String = "")
      end
    end

    # The archive index is small. Its KTX2 payloads are read on demand by
    # the renderer, with hardware-ready mip levels for each target. Resolve
    # by content so an edited PNG or embedded GLB image never goes stale.
    class BuildingPacks
      TARGET = {% if flag?(:garnet_metal) || flag?(:garnet_backend_metal) %} "metal" {% else %} "desktop" {% end %}
      @images = {} of String => Garnet::Content::PakSource
      @geometry = {} of String => Garnet::Content::PakSource

      def initialize(root : String, target : String = TARGET)
        folder = File.expand_path("assets/buildings", root)
        {target, "geometry"}.each do |group|
          Dir.glob(Path[folder, "stream", group, "*.pak"]).sort!.each do |file|
            archive = Garnet::Content::Pak.open(file)
            archive.entries.each do |entry|
              if group == "geometry"
                # The index uses POSIX separators. Expand both paths just
                # as fetch_tile does, including on a Windows player.
                @geometry[File.expand_path(entry.path, folder)] = archive.source(entry.path)
              else
                @images[entry.path] = archive.source(entry.path)
              end
            end
          end
        end
      end

      def model?(path : String) : Garnet::Content::Source?
        # An author can edit the original model without having to rebuild
        # the player. The package omits those source files altogether.
        File.file?(path) ? Garnet::Content::FileSource.new(path) : @geometry[File.expand_path(path)]?
      end

      def image(key : String) : Garnet::Content::Source
        @images[key]? || raise "Missing building texture #{key} in player archives"
      end

      def resolve(source : Garnet::Content::Source) : Garnet::Content::Source
        return source if @images.empty?
        key = source.open { |io| Digest::SHA256.hexdigest(io) } + ".ktx2"
        @images[key]? || source
      end
    end

    # Shared cache of parsed `Blueprint`s, loaded GLB `TileAsset`s, and deduplicated
    # GPU `Texture`s across every enterable building and shared interior prop.
    class BlueprintCache
      getter textures = {} of String => G::Texture
      getter tiles = {} of String => B::TileAsset
      getter blueprints = {} of String => B::Blueprint
      getter docks = {} of String => Tuple(B::DockDocument, B::Blueprint)
      @decoder : G::ImageDecoder = G::STBDecoder.new
      @lock = Mutex.new
      @texture_lock = Mutex.new

      def initialize(@project_dir : String = GameFiles::ROOT)
        @packs = BuildingPacks.new(@project_dir)
      end

      # Called only at a cell boundary after both preload queues have
      # finished. Keep shared props, cutaway stubs and texture handles if
      # any remaining house or dock still refers to them.
      def retain_resident(world : Garnet::World) : Nil
        houses = Set(String).new
        docks = Set(String).new
        furnished = Set(String).new
        world.query(EnterableBuilding) do |host, cfg|
          path = resolve_path(cfg.blueprint)
          houses << path
          root = host[SpawnedEnterableTag]?.try(&.building_entity)
          furnished << path if root.try(&.[B::Components::Building]?).try(&.furnished?)
        end
        world.query(TiledDock) { |_, cfg| docks << resolve_path(cfg.document) }
        @blueprints.reject! { |path, _| !houses.includes?(path) }
        @docks.reject! { |path, _| !docks.includes?(path) }
        keys = Set(String).new
        @blueprints.each { |path, plan| keep_tiles(keys, plan, File.dirname(path), furnished.includes?(path)) }
        @docks.each { |path, pair| keep_tiles(keys, pair[1], File.dirname(path)) }
        @tiles.reject! { |key, _| !keys.includes?(key) }
        images = Set(UInt64).new
        @tiles.each_value do |tile|
          keep_textures(images, tile.full)
          tile.stub.try { |stub| keep_textures(images, stub) }
        end
        @textures.reject! { |_, texture| !images.includes?(texture.resource.object_id) }
      end

      private def keep_tiles(keys, plan, directory, furnished = true)
        each_piece(plan, furnished) do |piece|
          full = File.expand_path(piece.glb, directory)
          stub = piece.stub_glb.try { |rel| File.expand_path(rel, directory) }
          keys << "#{full}|#{stub}"
        end
      end

      # A tile can occur in several rooms, and also on an outdoor terrace.
      # Choose the load set by placement rather than its palette entry.
      private def each_piece(plan, furnished, & : B::TileDefinition ->) : Nil
        ids = Set(String).new
        plan.floors.each do |floor|
          floor.tiles.each do |placement|
            next if !furnished && placement.furniture?
            ids << placement.tile_id
          end
        end
        plan.roof.try &.tiles.each { |tile| ids << tile.tile_id }
        ids.each { |id| yield plan.palette[id] }
      end

      private def keep_textures(images, draws)
        draws.each do |draw|
          material = draw.material
          material.texture.try { |texture| images << texture.resource.object_id }
          material.physical_maps.each { |binding| images << binding.texture.resource.object_id if binding }
        end
      end

      def resolve_path(rel : String) : String
        return rel if Path[rel].absolute?
        File.join(@project_dir, rel)
      end

      def fetch_blueprint(rel : String) : Tuple(B::Blueprint, String)?
        path = resolve_path(rel)
        return unless File.file?(path)
        if cached = @lock.synchronize { @blueprints[path]? }
          return {cached, File.dirname(path)}
        end
        parsed = B::Blueprint.from_json(File.read(path))
        bp = @lock.synchronize { @blueprints[path] ||= parsed }
        {bp, File.dirname(path)}
      end

      def fetch_dock(rel : String) : Tuple(B::DockDocument, B::Blueprint, String)?
        path = resolve_path(rel)
        return unless File.file?(path)
        if cached = @lock.synchronize { @docks[path]? }
          return {cached[0], cached[1], File.dirname(path)}
        end
        doc = B::DockDocument.from_json(File.read(path))
        bp = B::DockSolver.to_blueprint(doc)
        entry = @lock.synchronize { @docks[path] ||= {doc, bp} }
        {entry[0], entry[1], File.dirname(path)}
      end

      def preload_docks(dock_rels : Enumerable(String), jobs : Garnet::Jobs) : Nil
        plans = dock_rels.compact_map do |rel|
          fetch_dock(rel).try { |entry| {entry[1], entry[2]} }
        end
        preload_tiles(plans, jobs, true)
      end

      def fetch_tile(bp_dir : String, defn : B::TileDefinition) : B::TileAsset
        full_abs = File.expand_path(defn.glb, bp_dir)
        stub_abs = defn.stub_glb.try { |srel| File.expand_path(srel, bp_dir) }
        key = "#{full_abs}|#{stub_abs || ""}"
        if cached = @lock.synchronize { @tiles[key]? }
          return cached
        end
        loaded = load_tile_uncached(full_abs, stub_abs, defn.role.prop?)
        @lock.synchronize { @tiles[key] ||= loaded }
      end

      # Each job loads one unique tile. Simultaneous houses can share its
      # mesh and the textures used by other parts of their facades.
      def preload_blueprints(blueprint_rels : Enumerable(String), jobs : Garnet::Jobs, *, furnished : Bool = true) : Nil
        preload_tiles(blueprint_rels.compact_map { |rel| fetch_blueprint(rel) }, jobs, furnished)
      end

      private def preload_tiles(plans, jobs, furnished) : Nil
        missing = [] of Tuple(String, String, String?, Bool)
        seen = Set(String).new

        plans.each do |plan, bp_dir|
          each_piece(plan, furnished) do |defn|
            full_abs = File.expand_path(defn.glb, bp_dir)
            stub_abs = defn.stub_glb.try { |srel| File.expand_path(srel, bp_dir) }
            key = "#{full_abs}|#{stub_abs || ""}"
            next unless seen.add?(key)
            next if @lock.synchronize { @tiles.has_key?(key) }
            missing << {key, full_abs, stub_abs, defn.role.prop?}
          end
        end
        return if missing.empty?

        results = Array(B::TileAsset?).new(missing.size, nil)
        jobs.parallel_for(missing.size, chunk_size: 1) do |range, _|
          range.each do |idx|
            _, full_abs, stub_abs, is_prop = missing[idx]
            results[idx] = load_tile_uncached(full_abs, stub_abs, is_prop)
          end
        end

        @lock.synchronize do
          missing.each_with_index do |(key, _, _, _), idx|
            if tile = results[idx]
              @tiles[key] ||= tile
            end
          end
        end
      end

      private def load_tile_uncached(full_abs : String, stub_abs : String?, _is_prop : Bool) : B::TileAsset
        full_draws = load_glb_draws(full_abs, @textures, @texture_lock)
        stub_draws = stub_abs.try do |stub_path|
          draws = load_glb_draws(stub_path, @textures, @texture_lock)
          draws unless draws.empty?
        end
        B::TileAsset.new(full_draws, stub_draws)
      end

      private def load_glb_draws(
        abs_path : String,
        tex_cache : Hash(String, G::Texture)?,
        tex_lock : Mutex? = nil,
      ) : Array(G::Draw3D)
        source = @packs.model?(abs_path) || return [] of G::Draw3D
        archived = source.is_a?(Garnet::Content::PakSource)
        dir = File.dirname(abs_path)
        resolve = ->(uri : String) : Garnet::Content::Source do
          archived ? @packs.image(uri) : Garnet::Content::FileSource.new(File.expand_path(URI.decode(uri), dir))
        end
        asset = Garnet::GLTF.load(
          source,
          resolve: resolve,
          decoder: @decoder,
          mipmaps: true,
          # The player sees a whole street at once. Keep the original
          # source art while bounding each decoded building texture.
          max_texture_size: 1024,
          generate_lods: false,
          texture_cache: tex_cache,
          texture_cache_lock: tex_lock,
          texture_source: archived ? nil : ->(image : Garnet::Content::Source) { @packs.resolve(image) },
        )
        asset.pose.draws(gpu_skinning: false).map do |draw|
          Garnet::Scene::Model3DLoaderPlugin.stylized(draw)
        end
      end
    end

    # Computes axis-aligned bounds across *draws* in local tile space.
    def self.draws_bounds(draws : Array(G::Draw3D)) : Tuple(M::Vec3, M::Vec3)?
      return if draws.empty?
      mn_x = Float32::INFINITY
      mn_y = Float32::INFINITY
      mn_z = Float32::INFINITY
      mx_x = -Float32::INFINITY
      mx_y = -Float32::INFINITY
      mx_z = -Float32::INFINITY
      found = false

      draws.each do |draw|
        pts = draw.mesh.positions.to_a
        i = 0
        while i + 2 < pts.size
          wx, wy, wz, _ = draw.transform.transform(pts[i], pts[i + 1], pts[i + 2])
          mn_x = wx if wx < mn_x
          mx_x = wx if wx > mx_x
          mn_y = wy if wy < mn_y
          mx_y = wy if wy > mx_y
          mn_z = wz if wz < mn_z
          mx_z = wz if wz > mx_z
          found = true
          i += 3
        end
      end

      found ? {M::Vec3.new(mn_x, mn_y, mn_z), M::Vec3.new(mx_x, mx_y, mx_z)} : nil
    end

    @[Garnet::SceneData::Component(
      id: "tideweave.dynamic_building",
      version: 1,
      label: "Dynamic Building",
      category: "Architecture",
      description: "Constructs a Wang-corner multi-story building with 4-layer height-lerped splat meshes and socketed micro-props",
    )]
    struct DynamicBuilding < Garnet::Component
      include Garnet::SceneData::Authored

      @[Garnet::SceneData::Property(label: "Building Document")]
      getter document : String = ""

      @[Garnet::SceneData::Property(label: "Building Theme")]
      getter theme : String = "assets/buildings/baloa_archipelago.btheme.json"

      @[Garnet::SceneData::Property(label: "Water Level")]
      getter water_y : Float32 = BALOA_WATER_Y

      def initialize(
        @document : String = "",
        @theme : String = "assets/buildings/baloa_archipelago.btheme.json",
        @water_y : Float32 = BALOA_WATER_Y,
      )
      end
    end

    # Tag attached once a `DynamicBuilding` entity has been compiled into meshes + props.
    struct BuiltBuildingTag < Garnet::Component
    end

    # Cached theme definitions and compiled `Materials3D.building_splat` materials
    # shared across all dynamic buildings referencing the same `.btheme.json`.
    class ThemeCache
      record CompiledTheme,
        theme : B::BuildingTheme,
        wall_material : G::Material3D,
        roof_material : G::Material3D,
        floor_material : G::Material3D

      @themes = {} of String => CompiledTheme
      @textures = {} of String => G::Texture
      @srgb_decoder = G::STBDecoder.new(color_space: G::ColorSpace::SRGB)
      @linear_decoder = G::STBDecoder.new(color_space: G::ColorSpace::Linear)

      def initialize(@project_dir : String = GameFiles::ROOT)
      end

      def fetch(theme_rel : String, water_y : Float32) : CompiledTheme
        key = "#{theme_rel}@#{water_y.round(2)}"
        @themes[key] ||= load_theme(theme_rel, water_y)
      end

      private def load_theme(theme_rel : String, water_y : Float32) : CompiledTheme
        path = resolve_path(theme_rel)
        theme = B::BuildingTheme.from_json(File.read(path))
        CompiledTheme.new(
          theme,
          build_surface_material(theme.wall_surface, water_y, double_sided: false),
          build_surface_material(theme.roof_surface, water_y, double_sided: true),
          build_surface_material(theme.floor_surface, water_y, double_sided: false),
        )
      end

      private def build_surface_material(surface : B::SplatSurface, water_y : Float32, *, double_sided : Bool) : G::Material3D
        albedo = load_texture(surface.albedo_atlas, linear: false) || G::Drawing.white
        normal_height = surface.normal_height_atlas.try { |rel| load_texture(rel, linear: true) }
        orm = surface.orm_atlas.try { |rel| load_texture(rel, linear: true) }
        G::Materials3D.building_splat(
          albedo,
          normal_height_atlas: normal_height,
          orm_atlas: orm,
          normal_scale: surface.normal_scale,
          roughness: surface.roughness,
          tile_scale: surface.tile_scale,
          height_blend: surface.height_blend,
          world_variation: surface.world_variation,
          specular_strength: surface.specular_strength,
          water_y: water_y,
          double_sided: double_sided,
          casts_shadow: true
        )
      end

      private def load_texture(rel : String, *, linear : Bool) : G::Texture?
        return if rel.empty?
        path = resolve_path(rel)
        return unless File.file?(path)
        cache_key = "#{path}|#{linear ? "lin" : "srgb"}"
        @textures[cache_key] ||= begin
          decoder = linear ? @linear_decoder : @srgb_decoder
          G::Texture.load(Garnet::Content::FileSource.new(path), decoder, mipmaps: true)
        end
      end

      def resolve_path(rel : String) : String
        return rel if Path[rel].absolute?
        File.join(@project_dir, rel)
      end
    end

    # Builds walkable floor decks, entry/interior stair ramps, and door-gapped
    # perimeter wall colliders for an enterable `Blueprint`.
    module NavigationBuilder
      DOOR_MARGIN    = 0.16_f32
      WALL_THICKNESS = 0.44_f32
      MIN_SEG_LEN    = 0.35_f32

      def self.attach(
        world : Garnet::World,
        root : Garnet::Entity,
        blueprint : B::Blueprint,
        tile_assets : Hash(String, B::TileAsset),
      ) : Nil
        spawn_walk_surfaces(world, root, blueprint, tile_assets)
        spawn_perimeter_colliders(world, root, blueprint, tile_assets)
      end

      def self.floor_deck_y(floor : B::FloorPlan) : Float32
        if door = floor.tiles.find(&.role.door_leaf?)
          return door.position[1]
        end
        if box = floor.interior_boxes.first?
          return box.min[1] > 0.5_f32 ? box.min[1] + 0.132_f32 : floor.elevation_y + 0.10_f32
        end
        floor.elevation_y + 0.10_f32
      end

      private def self.spawn_walk_surfaces(
        world : Garnet::World,
        root : Garnet::Entity,
        blueprint : B::Blueprint,
        tile_assets : Hash(String, B::TileAsset),
      ) : Nil
        blueprint.floors.each_with_index do |floor, idx|
          deck_y = floor_deck_y(floor)
          has_cutout = floor.cell_size > 0_f32 &&
                       floor.cells.any?(&.walkable?) &&
                       floor.cells.any? { |cell| !cell.walkable? }

          if has_cutout
            spawn_cell_walk_surfaces(world, root, floor, deck_y)
          else
            floor.interior_boxes.each do |box|
              cx = (box.min[0] + box.max[0]) * 0.5_f32
              cz = (box.min[2] + box.max[2]) * 0.5_f32
              w = (box.max[0] - box.min[0]) + 0.7_f32
              d = (box.max[2] - box.min[2]) + 0.7_f32
              world.spawn(
                S::Transform3D.new(position: M::Vec3.new(cx, 0_f32, cz)),
                S::WalkSurface3D.new(width: w, depth: d, surface_y: deck_y, slope_z: 0_f32, step_height: 1.4_f32),
                parent: root,
              )
            end
          end

          if idx == 0 && deck_y > 0.5_f32
            spawn_elevated_entry_ramp(world, root, floor, deck_y, tile_assets)
          end

          if next_floor = blueprint.floors[idx + 1]?
            next_y = floor_deck_y(next_floor)
            spawn_interior_stairs(world, root, floor, deck_y, next_y, tile_assets)
          end
        end
      end

      # Greedily merges walkable `BlueprintCell` entries into minimal axis-aligned
      # `WalkSurface3D` slabs so interior cutouts (e.g. a boathouse boat slip) stay
      # genuinely open to the water underneath with zero invisible bridge.
      private def self.spawn_cell_walk_surfaces(
        world : Garnet::World,
        root : Garnet::Entity,
        floor : B::FloorPlan,
        deck_y : Float32,
      ) : Nil
        walkable = Set(Tuple(Int32, Int32)).new
        cutout = Set(Tuple(Int32, Int32)).new
        floor.cells.each do |cell|
          key = {cell.gx, cell.gy}
          cell.walkable? ? walkable.add(key) : cutout.add(key)
        end
        return if walkable.empty?

        merge_walkable_rects(walkable).each do |(x0, z0, x1, z1)|
          spawn_merged_cell_surface(world, root, floor, deck_y, walkable, cutout, x0, z0, x1, z1)
        end
      end

      private def self.merge_walkable_rects(
        walkable : Set(Tuple(Int32, Int32)),
      ) : Array(Tuple(Int32, Int32, Int32, Int32))
        remaining = walkable.dup
        rects = [] of Tuple(Int32, Int32, Int32, Int32)

        walkable.to_a.sort_by { |(col, row)| {row, col} }.each do |start|
          next unless remaining.includes?(start)
          x0, z0 = start
          x1 = x0
          while remaining.includes?({x1 + 1, z0})
            x1 += 1
          end
          z1 = z0
          while (x0..x1).all? { |col| remaining.includes?({col, z1 + 1}) }
            z1 += 1
          end
          (z0..z1).each do |row|
            (x0..x1).each { |col| remaining.delete({col, row}) }
          end
          rects << {x0, z0, x1, z1}
        end
        rects
      end

      private def self.spawn_merged_cell_surface(
        world : Garnet::World,
        root : Garnet::Entity,
        floor : B::FloorPlan,
        deck_y : Float32,
        walkable : Set(Tuple(Int32, Int32)),
        cutout : Set(Tuple(Int32, Int32)),
        x0 : Int32,
        z0 : Int32,
        x1 : Int32,
        z1 : Int32,
      ) : Nil
        cs = floor.cell_size
        outer_lip = 0.08_f32
        min_x = floor.origin_x + x0 * cs
        max_x = floor.origin_x + (x1 + 1) * cs
        min_z = floor.origin_z + z0 * cs
        max_z = floor.origin_z + (z1 + 1) * cs

        # Bridge flush seams on outer edges only; never overhang into cutout cells.
        min_x -= outer_lip if outer_edge_z?(walkable, cutout, x0 - 1, z0..z1)
        max_x += outer_lip if outer_edge_z?(walkable, cutout, x1 + 1, z0..z1)
        min_z -= outer_lip if outer_edge_x?(walkable, cutout, x0..x1, z0 - 1)
        max_z += outer_lip if outer_edge_x?(walkable, cutout, x0..x1, z1 + 1)

        world.spawn(
          S::Transform3D.new(position: M::Vec3.new((min_x + max_x) * 0.5_f32, 0_f32, (min_z + max_z) * 0.5_f32)),
          S::WalkSurface3D.new(
            width: max_x - min_x,
            depth: max_z - min_z,
            surface_y: deck_y,
            slope_z: 0_f32,
            step_height: 1.4_f32,
          ),
          parent: root,
        )
      end

      private def self.outer_edge_z?(
        walkable : Set(Tuple(Int32, Int32)),
        cutout : Set(Tuple(Int32, Int32)),
        col : Int32,
        rows : Range(Int32, Int32),
      ) : Bool
        rows.all? { |row| !walkable.includes?({col, row}) && !cutout.includes?({col, row}) }
      end

      private def self.outer_edge_x?(
        walkable : Set(Tuple(Int32, Int32)),
        cutout : Set(Tuple(Int32, Int32)),
        cols : Range(Int32, Int32),
        row : Int32,
      ) : Bool
        cols.all? { |col| !walkable.includes?({col, row}) && !cutout.includes?({col, row}) }
      end

      # Adds front porch deck and front entry stair ramp for elevated Baloa stilt/plinth cottages.
      private def self.spawn_elevated_entry_ramp(
        world : Garnet::World,
        root : Garnet::Entity,
        floor : B::FloorPlan,
        deck_y : Float32,
        tile_assets : Hash(String, B::TileAsset),
      ) : Nil
        slab = floor.tiles.find(&.role.floor_slab?) || return
        asset = tile_assets[slab.tile_id]? || return
        bounds = Buildings.draws_bounds(asset.full) || return
        _, mx = bounds
        box = floor.interior_boxes.first? || return

        front_wall_z = box.max[2]
        stair_foot_z = mx.z
        return unless stair_foot_z > front_wall_z + 0.8_f32

        porch_edge_z = front_wall_z + (stair_foot_z - front_wall_z) * 0.44_f32
        porch_depth = (porch_edge_z - front_wall_z) + 0.5_f32
        porch_width = box.max[0] - box.min[0] + 0.4_f32
        world.spawn(
          S::Transform3D.new(position: M::Vec3.new((box.min[0] + box.max[0]) * 0.5_f32, 0_f32, (front_wall_z + porch_edge_z) * 0.5_f32)),
          S::WalkSurface3D.new(width: porch_width, depth: porch_depth, surface_y: deck_y, slope_z: 0_f32, step_height: 1.4_f32),
          parent: root,
        )

        ramp_depth = (stair_foot_z - porch_edge_z) + 0.35_f32
        ramp_z = (porch_edge_z + stair_foot_z) * 0.5_f32
        slope_z = -deck_y / {stair_foot_z - porch_edge_z, 0.5_f32}.max
        door_x = floor.tiles.find(&.role.door_leaf?).try { |door_tile| door_tile.position[0] + 0.6_f32 } || 0_f32
        world.spawn(
          S::Transform3D.new(position: M::Vec3.new(door_x, 0_f32, ramp_z)),
          S::WalkSurface3D.new(width: 4.2_f32, depth: ramp_depth, surface_y: deck_y * 0.5_f32, slope_z: slope_z, step_height: 1.4_f32),
          parent: root,
        )
      end

      private def self.spawn_interior_stairs(
        world : Garnet::World,
        root : Garnet::Entity,
        floor : B::FloorPlan,
        from_y : Float32,
        to_y : Float32,
        tile_assets : Hash(String, B::TileAsset),
      ) : Nil
        floor.tiles.each do |tile|
          next unless tile.role.stairs?
          asset = tile_assets[tile.tile_id]? || next
          bounds = Buildings.draws_bounds(asset.full) || next
          mn, mx = bounds
          cx = tile.position[0] + (mn.x + mx.x) * 0.5_f32
          cz = tile.position[2] + (mn.z + mx.z) * 0.5_f32
          w = (mx.x - mn.x) + 0.35_f32
          span_z = {mx.z - mn.z, 0.5_f32}.max
          slope_z = -(to_y - from_y) / span_z
          world.spawn(
            S::Transform3D.new(position: M::Vec3.new(cx, 0_f32, cz)),
            S::WalkSurface3D.new(
              width: w,
              depth: span_z + 0.45_f32,
              surface_y: (from_y + to_y) * 0.5_f32,
              slope_z: slope_z,
              step_height: 1.5_f32,
            ),
            parent: root,
          )
        end
      end

      # Emits thin exterior wall box colliders for Floor 0 with gaps carved out
      # for every exterior doorway so Koa can walk inside while walls stay solid.
      private def self.spawn_perimeter_colliders(
        world : Garnet::World,
        root : Garnet::Entity,
        blueprint : B::Blueprint,
        tile_assets : Hash(String, B::TileAsset),
      ) : Nil
        floor = blueprint.floors.first? || return
        deck_y = floor_deck_y(floor)
        building_top = blueprint.floors.max_of { |floor_plan| floor_plan.elevation_y + floor_plan.height }
        foundation_skirt = 2.5_f32
        col_height = {deck_y + floor.height, building_top, 3.0_f32}.max + foundation_skirt
        half_h = col_height * 0.5_f32
        center_y = half_h - foundation_skirt

        doors = floor.tiles.select { |tile| tile.role.door_leaf? && !tile.interior? }
        floor.tiles.each do |wall|
          next if !wall.role.wall? || wall.interior?
          normal = wall.local_normal || next
          defn = blueprint.palette[wall.tile_id]? || next
          next if defn.pass_through?
          wx, wz = wall.position[0], wall.position[2]

          if normal.z.abs >= normal.x.abs
            spawn_x_wall_segments(world, root, wx, wz, defn.width, center_y, half_h, normal.z, doors, tile_assets, wall.open_spans)
          else
            spawn_z_wall_segments(world, root, wx, wz, defn.depth, center_y, half_h, normal.x, doors, tile_assets, wall.open_spans)
          end
        end
      end

      private def self.spawn_x_wall_segments(
        world : Garnet::World,
        root : Garnet::Entity,
        wx : Float32,
        wz : Float32,
        wall_w : Float32,
        center_y : Float32,
        half_h : Float32,
        normal_z : Float32,
        doors : Array(B::TilePlacement),
        tile_assets : Hash(String, B::TileAsset),
        open_spans : Array(Array(Float32))? = nil,
      ) : Nil
        min_x = wx - wall_w * 0.5_f32
        max_x = wx + wall_w * 0.5_f32
        gaps = [] of Tuple(Float32, Float32)

        doors.each do |door|
          dn = door.local_normal
          next unless dn && (dn.z * normal_z) > 0.5_f32
          g0, g1 = door_span_x(door, tile_assets)
          gaps << {g0 - DOOR_MARGIN, g1 + DOOR_MARGIN}
        end

        open_spans.try(&.each do |span|
          next unless span.size == 2
          gaps << {span[0], span[1]}
        end)

        carve_intervals(min_x, max_x, gaps).each do |(s0, s1)|
          len = s1 - s0
          next if len < MIN_SEG_LEN
          cx = (s0 + s1) * 0.5_f32
          world.spawn(
            S::Transform3D.new(position: M::Vec3.new(cx, center_y, wz)),
            P::Collider.box(len * 0.5_f32, half_h, WALL_THICKNESS * 0.5_f32),
            parent: root,
          )
        end
      end

      private def self.spawn_z_wall_segments(
        world : Garnet::World,
        root : Garnet::Entity,
        wx : Float32,
        wz : Float32,
        wall_d : Float32,
        center_y : Float32,
        half_h : Float32,
        normal_x : Float32,
        doors : Array(B::TilePlacement),
        tile_assets : Hash(String, B::TileAsset),
        open_spans : Array(Array(Float32))? = nil,
      ) : Nil
        min_z = wz - wall_d * 0.5_f32
        max_z = wz + wall_d * 0.5_f32
        gaps = [] of Tuple(Float32, Float32)

        doors.each do |door|
          dn = door.local_normal
          next unless dn && (dn.x * normal_x) > 0.5_f32
          width = door.door.try(&.clear_width) || 1.2_f32
          dz = door.position[2]
          gaps << {dz - width * 0.5_f32 - DOOR_MARGIN, dz + width * 0.5_f32 + DOOR_MARGIN}
        end

        open_spans.try(&.each do |span|
          next unless span.size == 2
          gaps << {span[0], span[1]}
        end)

        carve_intervals(min_z, max_z, gaps).each do |(s0, s1)|
          len = s1 - s0
          next if len < MIN_SEG_LEN
          cz = (s0 + s1) * 0.5_f32
          world.spawn(
            S::Transform3D.new(position: M::Vec3.new(wx, center_y, cz)),
            P::Collider.box(WALL_THICKNESS * 0.5_f32, half_h, len * 0.5_f32),
            parent: root,
          )
        end
      end

      private def self.door_span_x(
        door : B::TilePlacement,
        tile_assets : Hash(String, B::TileAsset),
      ) : Tuple(Float32, Float32)
        dx = door.position[0]
        if (asset = tile_assets[door.tile_id]?) && (bounds = Buildings.draws_bounds(asset.full))
          mn, mx = bounds
          return {dx + mn.x, dx + mx.x}
        end
        width = door.door.try(&.clear_width) || 1.2_f32
        {dx, dx + width}
      end

      def self.carve_intervals(
        lo : Float32,
        hi : Float32,
        gaps : Array(Tuple(Float32, Float32)),
      ) : Array(Tuple(Float32, Float32))
        return [{lo, hi}] if gaps.empty?
        sorted = gaps.sort_by(&.[0])
        segments = [] of Tuple(Float32, Float32)
        cursor = lo
        sorted.each do |(g0, g1)|
          clamped0 = g0.clamp(lo, hi)
          clamped1 = g1.clamp(lo, hi)
          segments << {cursor, clamped0} if clamped0 > cursor
          cursor = clamped1 if clamped1 > cursor
        end
        segments << {cursor, hi} if hi > cursor
        segments
      end
    end

    # ECS plugin handling both `EnterableBuilding` (`garnet-building-v1`) and
    # legacy `DynamicBuilding` (Wang-corner) entities.
    class Plugin
      include Garnet::Plugin

      # Scale applied to a `CameraFollow3D`'s outdoor offset while the player
      # is inside an enterable building (zooms in cleanly to frame the room).
      INDOOR_OFFSET_SCALE = 0.45_f32
      # Gentle downward pitch tilt (radians) while indoors so the diorama
      # camera looks comfortably over cut-away front walls into the room.
      INDOOR_PITCH_DELTA = -0.10_f32
      # Exponential blend speed (1/s) matching `EnterableBuilding#fade_speed`.
      INDOOR_ZOOM_SPEED = 5.5_f32
      # Scale applied to `DepthOfFieldConfig#focus_range` when fully zoomed in.
      INDOOR_DOF_RANGE_SCALE =   0.80_f32
      ZOOM_EPSILON           = 0.0005_f32

      private class CameraZoomState
        property base_offset : M::Vec3
        property base_pitch : Float32?
        property base_dof : S::DepthOfFieldConfig?
        property last_offset : M::Vec3
        property last_pitch : Float32?
        property last_dof : S::DepthOfFieldConfig?
        property zoom_t : Float32 = 0.0_f32

        def initialize(@base_offset, @base_pitch, @base_dof)
          @last_offset = @base_offset
          @last_pitch = @base_pitch
          @last_dof = @base_dof
        end
      end

      private record PreloadBatch,
        entries : Array(Tuple(Garnet::Entity, EnterableBuilding)),
        future : Garnet::Jobs::Future(Nil)

      private record DockPreloadBatch,
        entries : Array(Tuple(Garnet::Entity, TiledDock)),
        future : Garnet::Jobs::Future(Nil)

      @camera_zoom = {} of UInt64 => CameraZoomState
      @preload_batches = [] of PreloadBatch
      @furnishing : PreloadBatch?
      @dock_preload_batches = [] of DockPreloadBatch
      @in_flight = Set(UInt64).new
      @dock_in_flight = Set(UInt64).new
      @evict = false

      def initialize(
        *,
        @indoor_offset_scale : Float32 = INDOOR_OFFSET_SCALE,
        @indoor_pitch_delta : Float32 = INDOOR_PITCH_DELTA,
        @zoom_speed : Float32 = INDOOR_ZOOM_SPEED,
        @async : Bool = true,
      )
      end

      def build(world : Garnet::World) : Nil
        world.require_plugin(B::Plugin)
        theme_cache = world.resource(ThemeCache) { ThemeCache.new(GameFiles::ROOT) }
        bp_cache = world.resource(BlueprintCache) { BlueprintCache.new(GameFiles::ROOT) }
        world.on_remove(EnterableBuilding) { |_, _| @evict = true }
        world.on_remove(TiledDock) { |_, _| @evict = true }

        world.on_remove(S::CameraFollow3D) { |entity, _| @camera_zoom.delete(entity.id) }

        world.schedule.add(:update, order: 4, name: "tideweave.enterable_buildings") do |ecs, _|
          tag_cutaway_targets(ecs)
          attach_preloaded_enterables(ecs, bp_cache)
          spawn_pending_enterables(ecs, bp_cache)
          attach_preloaded_docks(ecs, bp_cache)
          spawn_pending_docks(ecs, bp_cache)
          stream_furniture(ecs, bp_cache)
          if @evict && !@furnishing && @preload_batches.empty? && @dock_preload_batches.empty?
            bp_cache.retain_resident(ecs)
            @evict = false
          end
          update_proximity_doors_and_lights(ecs)
        end

        world.schedule.add(:post_update, order: 20, name: "tideweave.building_camera_zoom") do |ecs, seconds|
          update_indoor_camera_zoom(ecs, seconds)
        end

        world.schedule.add(:update, order: 5, name: "tideweave.dynamic_buildings") do |ecs, _|
          pending = [] of Tuple(Garnet::Entity, DynamicBuilding, S::Transform3D)
          ecs.query(DynamicBuilding, S::Transform3D) do |entity, cfg, transform|
            next if entity[BuiltBuildingTag]?
            pending << {entity, cfg, transform}
          end
          next if pending.empty?

          terrain = ecs.resource?(Garnet::Scene::TerrainSampler)
          pending.each do |entity, cfg, transform|
            next if entity.dead?
            build_entity(ecs, entity, cfg, transform, theme_cache, terrain)
          end
        end
      end

      def close(world : Garnet::World) : Nil
        @camera_zoom.clear
        @furnishing = nil
        @preload_batches.clear
        @dock_preload_batches.clear
        @in_flight.clear
        @dock_in_flight.clear
      end

      private def tag_cutaway_targets(world : Garnet::World) : Nil
        to_tag = [] of Garnet::Entity
        world.query(S::CharacterController3D) do |entity, _|
          next if entity[B::Components::CutawayTarget]?
          to_tag << entity
        end
        to_tag.each { |entity| entity << B::Components::CutawayTarget.new }
      end

      private def attach_preloaded_enterables(world : Garnet::World, cache : BlueprintCache) : Nil
        return if @preload_batches.empty?
        @preload_batches.reject! do |batch|
          next false unless batch.future.done?
          batch.future.wait
          batch.entries.each do |entity, cfg|
            @in_flight.delete(entity.id)
            next if entity.dead? || entity[SpawnedEnterableTag]?
            spawn_enterable_entity(world, entity, cfg, cache)
          end
          true
        end
      end

      private def spawn_pending_enterables(world : Garnet::World, cache : BlueprintCache) : Nil
        # Adjacent cells often refer to the same uncached palette. Wait
        # for its parallel load to finish before collecting the next batch.
        return unless @preload_batches.empty?
        pending = [] of Tuple(Garnet::Entity, EnterableBuilding)
        world.query(EnterableBuilding, S::Transform3D) do |entity, cfg, _|
          next if entity[SpawnedEnterableTag]? || @in_flight.includes?(entity.id)
          pending << {entity, cfg}
        end
        return if pending.empty?

        jobs = world.jobs
        if @async && jobs.worker_count > 0
          rels = pending.map(&.[1].blueprint).uniq!
          pending.each { |(entity, _)| @in_flight << entity.id }
          future = jobs.submit { cache.preload_blueprints(rels, jobs, furnished: false) }
          @preload_batches << PreloadBatch.new(pending, future)
          return
        end

        pending.each do |entity, cfg|
          next if entity.dead?
          spawn_enterable_entity(world, entity, cfg, cache)
        end
      end

      private def spawn_enterable_entity(
        world : Garnet::World,
        entity : Garnet::Entity,
        cfg : EnterableBuilding,
        cache : BlueprintCache,
      ) : Nil
        fetched = cache.fetch_blueprint(cfg.blueprint)
        unless fetched
          entity << SpawnedEnterableTag.new(entity, auto_open_doors: false)
          return
        end
        bp, bp_dir = fetched

        loaded_tiles = {} of String => B::TileAsset
        building_ent = B.spawn(
          world,
          bp,
          transform: S::Transform3D.new,
          cutaway: cfg.cutaway_config,
          defer_interior_props: true,
          parent: entity,
        ) do |defn|
          tile_asset = cache.fetch_tile(bp_dir, defn)
          loaded_tiles[defn.id] = tile_asset
          tile_asset
        end

        NavigationBuilder.attach(world, building_ent, bp, loaded_tiles)

        lights = cfg.interior_light? ? spawn_interior_lights(world, building_ent, bp) : [] of Garnet::Entity
        entity << SpawnedEnterableTag.new(
          building_ent,
          auto_open_doors: cfg.auto_open_doors?,
          door_trigger_radius: cfg.door_trigger_radius,
          light_entities: lights,
        )
      end

      # Let the player see and collide with the waterfront well before
      # loading a single chair. Use a wider exit ring so pacing at a
      # doorway never thrashes the cache. An unfocused editor shows all.
      ROOM_ENTER = 18_f32
      ROOM_LEAVE = 26_f32

      private def stream_furniture(world, cache) : Nil
        focus = world.first?(S::CharacterController3D).try { |pair| world_position_3d(pair[0]) }
        if batch = @furnishing
          return unless batch.future.done?
          batch.future.wait
          @furnishing = nil
          batch.entries.each do |host, cfg|
            if host.dead? || room_distance(host, focus) > ROOM_LEAVE ** 2
              @evict = true
            else
              furnish(world, cache, host, cfg)
            end
          end
        end
        pending = [] of Tuple(Garnet::Entity, EnterableBuilding)
        world.query(SpawnedEnterableTag, EnterableBuilding) do |host, tag, cfg|
          root = tag.building_entity
          house = root[B::Components::Building]? || next
          distance = room_distance(host, focus)
          if house.furnished?
            next unless distance > ROOM_LEAVE ** 2
            B.unfurnish(world, root)
            @evict = true
          elsif distance <= ROOM_ENTER ** 2
            pending << {host, cfg}
          end
        end
        return if pending.empty?
        jobs = world.jobs
        if @async && jobs.worker_count > 0
          rels = pending.map(&.[1].blueprint).uniq!
          @furnishing = PreloadBatch.new(pending, jobs.submit { cache.preload_blueprints(rels, jobs) })
        else
          pending.each { |host, cfg| furnish(world, cache, host, cfg) }
        end
      end

      private def room_distance(host, focus)
        return 0_f32 unless focus
        delta = world_position_3d(host) - focus
        delta.x * delta.x + delta.z * delta.z
      end

      private def furnish(world, cache, host, cfg) : Nil
        root = host[SpawnedEnterableTag]?.try(&.building_entity) || return
        return unless root.has_component?(B::Components::Building)
        directory = File.dirname(cache.resolve_path(cfg.blueprint))
        B.furnish(world, root) { |piece| cache.fetch_tile(directory, piece) }
      end

      private def attach_preloaded_docks(world : Garnet::World, cache : BlueprintCache) : Nil
        return if @dock_preload_batches.empty?
        @dock_preload_batches.reject! do |batch|
          next false unless batch.future.done?
          batch.future.wait
          batch.entries.each do |entity, cfg|
            @dock_in_flight.delete(entity.id)
            next if entity.dead? || entity[SpawnedDockTag]?
            spawn_dock_entity(world, entity, cfg, cache)
          end
          true
        end
      end

      private def spawn_pending_docks(world : Garnet::World, cache : BlueprintCache) : Nil
        return unless @dock_preload_batches.empty?
        pending = [] of Tuple(Garnet::Entity, TiledDock)
        world.query(TiledDock, S::Transform3D) do |entity, cfg, _|
          next if entity[SpawnedDockTag]? || @dock_in_flight.includes?(entity.id)
          pending << {entity, cfg}
        end
        return if pending.empty?

        jobs = world.jobs
        if @async && jobs.worker_count > 0
          rels = pending.map(&.[1].document).uniq!
          pending.each { |(entity, _)| @dock_in_flight << entity.id }
          future = jobs.submit { cache.preload_docks(rels, jobs) }
          @dock_preload_batches << DockPreloadBatch.new(pending, future)
          return
        end

        pending.each do |entity, cfg|
          next if entity.dead?
          spawn_dock_entity(world, entity, cfg, cache)
        end
      end

      private def spawn_dock_entity(
        world : Garnet::World,
        entity : Garnet::Entity,
        cfg : TiledDock,
        cache : BlueprintCache,
      ) : Nil
        fetched = cache.fetch_dock(cfg.document)
        unless fetched
          entity << SpawnedDockTag.new(entity, cfg.document)
          return
        end
        doc, bp, bp_dir = fetched

        dock_ent = B.spawn(
          world,
          bp,
          transform: S::Transform3D.new,
          cutaway: B::Components::BuildingCutaway.new(wall_mode: B::CutawayMode::CompleteFade),
          parent: entity,
        ) do |defn|
          cache.fetch_tile(bp_dir, defn)
        end

        attach_dock_navigation(world, dock_ent, doc)
        spawn_dock_lantern_lights(world, dock_ent, doc, bp) if cfg.lantern_lights?
        entity << SpawnedDockTag.new(dock_ent, cfg.document)
      end

      private def attach_dock_navigation(
        world : Garnet::World,
        dock_ent : Garnet::Entity,
        doc : B::DockDocument,
      ) : Nil
        B::DockSolver.walk_surfaces(doc).each do |surf|
          yaw_rad = (surf.yaw_deg * ::Math::PI / 180.0).to_f32
          world.spawn(
            S::Transform3D.new(
              position: M::Vec3.new(surf.x, 0_f32, surf.z),
              rotation: M::Quaternion.euler(yaw: yaw_rad),
            ),
            S::WalkSurface3D.new(
              width: surf.width,
              depth: surf.depth,
              surface_y: surf.y,
              slope_z: surf.slope_z,
              step_height: 1.4_f32,
            ),
            parent: dock_ent,
          )
        end

        B::DockSolver.railing_barriers(doc).each do |bar|
          world.spawn(
            S::Transform3D.new(position: M::Vec3.new(bar.x, bar.y, bar.z)),
            P::Collider.box(bar.half_x, bar.height * 0.5_f32, bar.half_z),
            parent: dock_ent,
          )
        end
      end

      private def spawn_dock_lantern_lights(
        world : Garnet::World,
        dock_ent : Garnet::Entity,
        doc : B::DockDocument,
        bp : B::Blueprint,
      ) : Nil
        half = doc.tile_size * 0.5_f32 - 0.65_f32
        bp.floors.each do |floor|
          floor.tiles.each do |tile|
            next unless tile.tile_id == B::DockSolver::TILE_CORNER_LANTERN
            yaw = (tile.yaw_deg * ::Math::PI / 180.0).to_f32
            ca = ::Math.cos(yaw.to_f64).to_f32
            sa = ::Math.sin(yaw.to_f64).to_f32
            lx = tile.position[0] + half * ca + half * sa
            lz = tile.position[2] - half * sa + half * ca
            ly = tile.position[1] + 2.15_f32
            world.spawn(
              S::Transform3D.new(position: M::Vec3.new(lx, ly, lz)),
              S::Light3D.new(
                G::Light3D.point(
                  M::Vec3.zero,
                  9.5_f32,
                  color: Garnet::Color.new(1.0_f32, 0.84_f32, 0.54_f32, 1.0_f32),
                  intensity: 1.45_f32,
                )
              ),
              parent: dock_ent,
            )
          end
        end
      end

      private def spawn_interior_lights(
        world : Garnet::World,
        building_ent : Garnet::Entity,
        bp : B::Blueprint,
      ) : Array(Garnet::Entity)
        lights = [] of Garnet::Entity
        bp.floors.each do |floor|
          box = floor.interior_boxes.first? || next
          lx = (box.min[0] + box.max[0]) * 0.5_f32
          ly = box.min[1] + (box.max[1] - box.min[1]) * 0.65_f32
          lz = (box.min[2] + box.max[2]) * 0.5_f32
          light_ent = world.spawn(
            S::Transform3D.new(position: M::Vec3.new(lx, ly, lz)),
            S::Visibility.new(false),
            S::Light3D.new(
              G::Light3D.point(
                M::Vec3.zero,
                8.5_f32,
                color: Garnet::Color.new(1.0_f32, 0.86_f32, 0.62_f32, 1.0_f32),
                intensity: 1.75_f32,
              )
            ),
            parent: building_ent,
          )
          lights << light_ent
        end
        lights
      end

      private def update_proximity_doors_and_lights(world : Garnet::World) : Nil
        targets = collect_cutaway_targets(world)
        light_updates = [] of Tuple(Garnet::Entity, Bool)
        door_opens = [] of Garnet::Entity
        door_closes = [] of Garnet::Entity

        world.query(SpawnedEnterableTag) do |_ent, tag|
          b_ent = tag.building_entity
          next if b_ent.dead?
          bcomp = b_ent[B::Components::Building]?
          next unless bcomp

          collect_light_updates(tag, bcomp.occupied?, light_updates)
          next if !tag.auto_open_doors? || targets.empty?
          collect_door_updates(bcomp, tag.door_trigger_radius, targets, door_opens, door_closes)
        end

        light_updates.each { |(light_ent, vis)| light_ent << S::Visibility.new(vis) unless light_ent.dead? }
        door_opens.each { |door_ent| B::Components::BuildingDoor.open!(door_ent) unless door_ent.dead? }
        door_closes.each { |door_ent| B::Components::BuildingDoor.close!(door_ent) unless door_ent.dead? }
      end

      private def any_building_occupied?(world : Garnet::World) : Bool
        world.query(SpawnedEnterableTag) do |_ent, tag|
          b_ent = tag.building_entity
          next if b_ent.dead?
          return true if b_ent[B::Components::Building]?.try(&.occupied?)
        end
        false
      end

      private def update_indoor_camera_zoom(world : Garnet::World, seconds : Float32) : Nil
        target_t = any_building_occupied?(world) ? 1.0_f32 : 0.0_f32
        return if target_t == 0.0_f32 && @camera_zoom.empty?

        dt = seconds.clamp(0.0_f32, 0.1_f32)
        follow_updates = [] of Tuple(Garnet::Entity, S::CameraFollow3D)
        pp_updates = [] of Tuple(Garnet::Entity, S::PostProcess3D)
        finished = [] of UInt64

        world.query(S::CameraFollow3D) do |entity, follow|
          next if entity.dead?
          pp = entity[S::PostProcess3D]?
          state = camera_zoom_state(entity, follow, pp, target_t)
          next unless state

          state.zoom_t = step_zoom(state.zoom_t, target_t, dt)
          scale = 1.0_f32 + (@indoor_offset_scale - 1.0_f32) * state.zoom_t
          offset = state.base_offset * scale
          pitch = state.base_pitch.try { |base_pitch| base_pitch + @indoor_pitch_delta * state.zoom_t }
          state.last_offset = offset
          state.last_pitch = pitch

          follow_updates << {
            entity,
            S::CameraFollow3D.new(
              follow.target, offset, follow.look_offset, follow.smoothing,
              pitch, follow.yaw, follow.spring_arm?
            ),
          }

          if pp && (base_dof = state.base_dof)
            dof = blended_dof(base_dof, state.base_offset.length, offset.length, scale, state.zoom_t)
            state.last_dof = dof
            pp_updates << {entity, with_post_process_dof(pp, dof)}
          end

          finished << entity.id if target_t == 0.0_f32 && state.zoom_t == 0.0_f32
        end

        follow_updates.each { |(entity, follow)| entity << follow unless entity.dead? }
        pp_updates.each { |(entity, pp)| entity << pp unless entity.dead? }
        finished.each { |id| @camera_zoom.delete(id) }
      end

      private def camera_zoom_state(
        entity : Garnet::Entity,
        follow : S::CameraFollow3D,
        pp : S::PostProcess3D?,
        target_t : Float32,
      ) : CameraZoomState?
        dof = pp.try(&.depth_of_field)
        if state = @camera_zoom[entity.id]?
          sync_zoom_baseline(state, follow, dof)
          return state
        end
        return if target_t == 0.0_f32
        @camera_zoom[entity.id] = CameraZoomState.new(follow.offset, follow.pitch, dof)
      end

      private def sync_zoom_baseline(
        state : CameraZoomState,
        follow : S::CameraFollow3D,
        dof : S::DepthOfFieldConfig?,
      ) : Nil
        if follow.offset != state.last_offset
          state.base_offset = follow.offset
          state.last_offset = follow.offset
        end
        if follow.pitch != state.last_pitch
          state.base_pitch = follow.pitch
          state.last_pitch = follow.pitch
        end
        if dof != state.last_dof
          state.base_dof = dof
          state.last_dof = dof
        end
      end

      private def step_zoom(current : Float32, target : Float32, dt : Float32) : Float32
        return current if dt <= 0.0_f32
        alpha = (1.0_f32 - ::Math.exp((-@zoom_speed * dt).to_f64)).to_f32
        next_t = current + (target - current) * alpha
        return target if (target - next_t).abs < ZOOM_EPSILON
        next_t.clamp(0.0_f32, 1.0_f32)
      end

      private def blended_dof(
        base_dof : S::DepthOfFieldConfig,
        base_dist : Float32,
        cur_dist : Float32,
        scale : Float32,
        zoom_t : Float32,
      ) : S::DepthOfFieldConfig
        margin = base_dof.focus_distance - base_dist
        focus_distance = (cur_dist + margin * scale).clamp(0.5_f32, 10000.0_f32)
        range_scale = 1.0_f32 + (INDOOR_DOF_RANGE_SCALE - 1.0_f32) * zoom_t
        S::DepthOfFieldConfig.new(
          focus_distance,
          base_dof.focus_range * range_scale,
          base_dof.near_radius,
          base_dof.far_radius,
        )
      end

      private def with_post_process_dof(
        pp : S::PostProcess3D,
        dof : S::DepthOfFieldConfig,
      ) : S::PostProcess3D
        S::PostProcess3D.new(
          pp.bloom, dof, pp.tone_map, pp.color_lut, pp.antialias, pp.skybox,
          vignette: pp.vignette, skybox_tint: pp.skybox_tint,
        )
      end

      private def collect_cutaway_targets(world : Garnet::World) : Array(M::Vec3)
        targets = [] of M::Vec3
        world.query(B::Components::CutawayTarget) do |ent, _|
          targets << world_position_3d(ent)
        end
        targets
      end

      private def collect_light_updates(
        tag : SpawnedEnterableTag,
        occupied : Bool,
        light_updates : Array(Tuple(Garnet::Entity, Bool)),
      ) : Nil
        tag.light_entities.each do |light_ent|
          next if light_ent.dead?
          vis = light_ent[S::Visibility]?
          light_updates << {light_ent, occupied} if vis.nil? || vis.visible? != occupied
        end
      end

      private def collect_door_updates(
        bcomp : B::Components::Building,
        trigger_radius : Float32,
        targets : Array(M::Vec3),
        door_opens : Array(Garnet::Entity),
        door_closes : Array(Garnet::Entity),
      ) : Nil
        open_r2 = trigger_radius * trigger_radius
        close_r = trigger_radius + 1.2_f32
        close_r2 = close_r * close_r

        bcomp.door_entities.each_value do |door_ent|
          next if door_ent.dead?
          door = door_ent[B::Components::BuildingDoor]?
          next if door.nil? || door.locked?

          min_d2 = nearest_target_dist2(world_position_3d(door_ent), targets)
          if min_d2 <= open_r2 && !door.open?
            door_opens << door_ent
          elsif min_d2 >= close_r2 && door.open?
            door_closes << door_ent
          end
        end
      end

      private def nearest_target_dist2(door_pos : M::Vec3, targets : Array(M::Vec3)) : Float32
        min_d2 = Float32::INFINITY
        targets.each do |target_pos|
          next if (target_pos.y - door_pos.y).abs > 2.4_f32
          dx = target_pos.x - door_pos.x
          dz = target_pos.z - door_pos.z
          d2 = dx * dx + dz * dz
          min_d2 = d2 if d2 < min_d2
        end
        min_d2
      end

      private def world_position_3d(entity : Garnet::Entity) : M::Vec3
        chain = [] of Garnet::Entity
        cur : Garnet::Entity? = entity
        while node = cur
          chain << node
          cur = node.parent
        end
        mat = M::Mat4.identity
        chain.reverse_each { |anc| mat = mat * Garnet::Scene.local_frame_3d(anc) }
        M::Vec3.new(mat[0, 3], mat[1, 3], mat[2, 3])
      end

      private def build_entity(
        world : Garnet::World,
        entity : Garnet::Entity,
        cfg : DynamicBuilding,
        tf : S::Transform3D,
        cache : ThemeCache,
        terrain : Garnet::Scene::TerrainSampler?,
      ) : Nil
        entity << BuiltBuildingTag.new
        doc_path = cache.resolve_path(cfg.document)
        return unless File.file?(doc_path)

        doc = B::BuildingDocument.from_json(File.read(doc_path))
        compiled = cache.fetch(cfg.theme, cfg.water_y)

        # Sample live terrain height in world space and map into building-local Y
        world_mat = tf.matrix
        sampler = terrain.try do |terrain_sampler|
          ->(lx : Float32, lz : Float32) do
            wp = world_mat.transform_point(M::Vec3.new(lx, 0_f32, lz))
            if gy = terrain_sampler.sample_height(world, wp.x, wp.z)
              gy - tf.position.y
            else
              0_f32
            end
          end
        end

        built = B::BuildingSolver.build(
          doc,
          compiled.theme,
          height_sampler: sampler,
          water_y: cfg.water_y - tf.position.y
        )

        draws = [] of G::Draw3D
        if wall = built.wall_mesh
          draws << G::Draw3D.new(wall, M::Mat4.identity, material: compiled.wall_material)
        end
        if roof = built.roof_mesh
          draws << G::Draw3D.new(roof, M::Mat4.identity, material: compiled.roof_material)
        end
        if floor_m = built.floor_mesh
          draws << G::Draw3D.new(floor_m, M::Mat4.identity, material: compiled.floor_material)
        end
        entity << S::Drawables3D.new(draws) unless draws.empty?

        # Spawn socket-snapped ultra-HD micro-props as children inheriting building Transform3D
        built.props.each do |prop|
          asset_path = prop.asset.lchop("assets/")
          next unless File.file?(cache.resolve_path(File.join("assets", asset_path)))
          prop_tf = S::Transform3D.new(
            position: prop.position,
            rotation: M::Quaternion.euler(yaw: prop.rotation_y),
            scale: prop.scale
          )
          world.spawn(prop_tf, S::Model3D.new(asset: asset_path), parent: entity)
        end
      end
    end
  end
end
