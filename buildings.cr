require "garnet-building"
require "garnet-graphics-stb"
require "garnet-scene-data/runtime"
require "garnet-scene/world3d"

module Garnet::Examples::Tideweave
  # Runtime integration of `garnet-building` for Tideweave's coastal districts.
  #
  # Entities carrying `tideweave.dynamic_building` compile their `.building.json`
  # + `.btheme.json` once on scene load using live `TerrainSampler` heights and
  # ocean water elevation, emitting:
  #   - Batched `Drawables3D` (`wall`, `roof`, `floor`) shaded by
  #     `Garnet::Graphics::Materials3D.building_splat` (4-layer height-lerped PBR).
  #   - Child `Model3D` entities for every socket-snapped ultra-HD micro-prop
  #     (doors, shuttered windows, carved railings, awnings, finials, lanterns,
  #     pillars, banners) inheriting the building's `Transform3D` and automatic LODs.
  module Buildings
    alias B = Garnet::Building
    alias G = Garnet::Graphics
    alias M = Garnet::Math
    alias S = Garnet::Scene::Components

    BALOA_WATER_Y = -0.32_f32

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

      def initialize(@project_dir : String = __DIR__)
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
        return nil if rel.empty?
        path = resolve_path(rel)
        return nil unless File.file?(path)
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

    # ECS plugin compiling `DynamicBuilding` entities once terrain is ready.
    class Plugin
      include Garnet::Plugin

      def build(world : Garnet::World) : Nil
        cache = world.resource(ThemeCache) { ThemeCache.new(__DIR__) }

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
            build_entity(ecs, entity, cfg, transform, cache, terrain)
          end
        end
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
