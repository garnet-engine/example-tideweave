require "../sailing/rig_mesh"

module Garnet::Examples::Tideweave::Archipelago
  # Rain in a volume between the eye and the horizon. Each joint carries
  # a scatter of streaks through the volume in the current wind. A whole
  # shower uses one skinned draw with no individual particles in the ECS.
  class Shower
    alias Mat = Garnet::Math::Mat4
    LAYERS = 53
    @mesh : G::Mesh3D
    @binding : G::SkinBinding3D

    def initialize(light : Bool)
      rng = Random.new(8719)
      drops = Paraw::RigMesh.new
      LAYERS.times do |layer|
        drops.bone = layer
        (light ? 12 : 32).times do
          p = V.new(rng.rand(-19.0..19.0), rng.rand(-1.0..1.0), rng.rand(-19.0..19.0))
          tip = p + V.new(0, rng.rand(0.23..0.48), -0.15)
          drops.face(p, tip + V.new(0.014, 0, 0.009), tip - V.new(0.014, 0, 0.009), 0xd2f2ff)
        end
      end
      @mesh = drops.mesh
      @binding = drops.binding
    end

    def draw(wind, time, strength)
      angle = ::Math.atan2(wind.x, wind.z).to_f32
      matrices = Array(Mat).new(LAYERS) do |i|
        fall = (time * (16_f32 + (i % 7)) + i * 7.89_f32) % 18_f32
        Mat.translation(V.new(0, 13 - fall, (fall - 9) * 0.46_f32))
      end
      tint = Garnet::Color::WHITE.with_alpha(0.36_f32 * strength)
      material = G::Material3D.new(tint: tint, alpha: G::Alpha3D::Blend, unlit: true, casts_shadow: false)
      G::Draw3D.new(@mesh, Mat.identity.rotate_y(angle), material: material, skin: G::SkinPose3D.adopt(@binding, matrices))
    end
  end

  class Weather
    CLOUD = Garnet::Color.new(0.085, 0.155, 0.255)
    MIST  = Garnet::Color.new(0.14, 0.26, 0.34)
    @showers = {} of Bool => Shower
    @haze : G::Mesh3D?
    @rain : Garnet::Entity?

    def update(world, state, sea)
      point = state.focus
      storm = sea.waves.storm_at(point.x, point.z)
      if storm > 0 && !world.resource?(Encounter::TurnRibbon).try(&.active?)
        if sky = world.resource?(Garnet::Scene::AtmosphereController).try(&.current_interpolated)
          darken(world, sky, sea.waves, storm)
        end
        if storm > 0.10_f32 && (camera = world.first?(S::CameraFollow3D, S::Transform3D))
          center = point.lerp(camera[2].position, 0.46_f32)
          world.defer { rain(world, state.root, center, sea, storm) }
          return
        end
      end
      if drops = @rain
        drops << S::Visibility.new(false) unless drops.dead? || drops[S::Visibility]?.try(&.visible?) == false
      end
    end

    private def rain(world, root, center, sea, storm)
      return if !root || root.dead?
      drops = @rain
      if !drops || drops.dead?
        @rain = drops = world.spawn(S::Transform3D.new, parent: root)
      end
      drops << S::Visibility.new(true) if drops[S::Visibility]?.try(&.visible?) == false
      light = sea.settings.preset.low?
      shower = @showers[light] ||= Shower.new(light)
      drops << S::Transform3D.new(position: center)
      mat = G::Material3D.new(tint: MIST.with_alpha((storm - 0.10_f32) / 0.90_f32),
        alpha: G::Alpha3D::Blend, double_sided: true, unlit: true, casts_shadow: false)
      band = @haze ||= rain_band
      mist = G::Draw3D.new(band, Garnet::Math::Mat4.translation(V.new(0, -center.y, 0)), material: mat)
      drops << S::Drawables3D.adopt([mist, shower.draw(sea.waves.wind_direction, sea.sim_time, storm)])
    end

    # Distant waves and islands take the fog color. The skybox doesn't.
    # Carry the same haze up into the cloud base, thinning with height.
    private def rain_band
      band = Paraw::RigMesh.new
      layers = { {-8, 1_f32}, {4, 1_f32}, {14, 0.84_f32}, {23, 0.51_f32}, {34, 0.20_f32}, {52, 0_f32} }
      96.times do |i|
        angle = i * 2 * ::Math::PI / 96
        outwards = V.new(::Math.sin(angle), 0, ::Math.cos(angle))
        lift = 1 + 0.13 * ::Math.sin(5 * angle) + 0.08 * ::Math.cos(13 * angle)
        layers.each_with_index do |(y, alpha), j|
          a = band.point(outwards * 210_f32 + V.new(0, y * lift, 0), -outwards, 0xffffff, opacity: alpha)
          next if j.zero?
          b = (((i + 1) % 96) * layers.size + j).to_u32
          band.quad(a - 1, a, b, b - 1)
        end
      end
      band.mesh
    end

    # The atmosphere plugin applies the current mood each update. Start
    # from that preset so changing the time of day still works in a gale.
    private def darken(world, sky, wind, storm)
      world.query(S::Light3D) do |entity, light|
        next unless light.light.directional?
        sun = sky.sun_color.lerp(Garnet::Color.new(0.72, 0.86, 1), storm)
        entity << S::Light3D.new(G::Light3D.directional(sky.sun_direction, sun, sky.sun_intensity * (1 - 0.68_f32 * storm)))
      end
      world.query(S::Environment3D) do |entity, comp|
        env = comp.environment
        ambient = sky.ambient_color.lerp(Garnet::Color.new(0.31, 0.41, 0.50), storm)
        color = sky.fog_color.lerp(MIST, storm)
        density = sky.fog_density + 0.009_f32 * storm
        fog = G::Fog3D.new(color, density, sky.fog_height)
        ground = env.ground_fog.try { |layer| G::Fog3D.new(color, density * 0.78_f32, layer.height, layer.falloff) }
        entity << S::Environment3D.new(G::Environment3D.new(ambient, env.lights, fog, ground,
          diffuse_probe: env.diffuse_probe, specular_environment: env.specular_environment,
          time: env.time, wind_direction: wind.wind_direction, wind_strength: wind.wind_strength,
          interactor: env.interactor, interactor_radius: env.interactor_radius))
      end
      world.query(S::PostProcess3D) do |entity, post|
        entity << S::PostProcess3D.new(bloom: post.bloom, depth_of_field: post.depth_of_field,
          tone_map: post.tone_map, color_lut: post.color_lut, vignette: post.vignette, antialias: post.antialias,
          skybox: post.skybox, skybox_tint: sky.skybox_tint.lerp(CLOUD, storm))
      end
    end
  end
end
