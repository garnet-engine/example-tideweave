require "garnet-graphics"
require "garnet-math"
require "garnet-scene/world3d"
require "./shaders_gen/ocean_water"
require "./ocean_gpu"
require "./sea_state"

module Garnet::Examples::Tideweave
  # Realistic, hardware-scalable ocean fluid dynamics system for Tideweave,
  # ported from the hybrid SWE + photon-caustics + 3D splash solver in
  # `fluid3d` and adapted for open-ocean boat sailing with `Garnet::Physics3D`.
  #
  # Architecture:
  #   1. `WaveField` — directional Gerstner ocean swell evaluated
  #      identically on CPU (zero-latency Rapier buoyancy) and GPU (`oceanWaterVertex`).
  #   2. `ShallowWaterGrid` — Sliding local 2D conservative SWE grid (`h`, `ux`, `uz`, `foam`)
  #      following the boat/camera for real Kelvin wakes, hull ripples, dock reflections,
  #      and optional refracted photon caustics.
  #   3. `SplashSystem` — 3D splash crowns (Rayleigh-Plateau fingering), delayed
  #      Worthington jets, bow-wave spray sheets, underwater bubbles, and two-way
  #      droplet re-absorption spawning secondary SWE micro-ripples.
  #   4. `QualityPreset` / `QualitySettings` — Cleanly toggles each expensive layer
  #      independently (`Low`, `Medium`, `High`, `Ultra`) without altering core
  #      ocean buoyancy gameplay.
  module Ocean
    alias G = Garnet::Graphics
    alias M = Garnet::Math
    alias S = Garnet::Scene::Components

    OCEAN_VERTEX_PROGRAM   = G::Vertex3D.new(Shaders::OceanWater::OCEAN_WATER_VERTEX, Shaders::OceanWater::OceanWaterParameters)
    OCEAN_FRAGMENT_PROGRAM = G::Fragment3D.new(Shaders::OceanWater::OCEAN_WATER_FRAGMENT, Shaders::OceanWater::OceanWaterParameters)

    # Hardware-scalable water quality presets. Every layer above `Low` is
    # independently toggleable without affecting base Gerstner buoyancy.
    enum QualityPreset
      Low
      Medium
      High
      Ultra

      def next : self
        case self
        when Low    then Medium
        when Medium then High
        when High   then Ultra
        else             Low
        end
      end

      def label : String
        case self
        when Low    then "Low (Gerstner Swell)"
        when Medium then "Medium (SWE Wakes + Spray)"
        when High   then "High (SWE + Photon Caustics + Re-absorption)"
        else             "Ultra (High-Res SWE + Full Crowns & Jets)"
        end
      end
    end

    # Independent feature switches for scaling fluid compute to hardware tier.
    struct QualitySettings
      property preset : QualityPreset
      property? swe_enabled : Bool
      property swe_grid_size : Int32
      property gpu_swe_grid_size : Int32
      property swe_window_size : Float32
      property? photon_caustics : Bool
      property caustic_size : Int32
      property gpu_caustic_size : Int32
      property? splash_particles : Bool
      property max_splash_particles : Int32
      property? splash_reabsorption : Bool
      property mesh_subdivisions : Int32

      def initialize(
        @preset : QualityPreset,
        @swe_enabled : Bool,
        @swe_grid_size : Int32,
        @gpu_swe_grid_size : Int32,
        @swe_window_size : Float32,
        @photon_caustics : Bool,
        @caustic_size : Int32,
        @gpu_caustic_size : Int32,
        @splash_particles : Bool,
        @max_splash_particles : Int32,
        @splash_reabsorption : Bool,
        @mesh_subdivisions : Int32,
      )
      end

      def self.for_preset(preset : QualityPreset) : self
        case preset
        when QualityPreset::Low
          new(
            preset: preset,
            swe_enabled: false,
            swe_grid_size: 0,
            gpu_swe_grid_size: 0,
            swe_window_size: 28.0_f32,
            photon_caustics: false,
            caustic_size: 0,
            gpu_caustic_size: 0,
            splash_particles: false,
            max_splash_particles: 0,
            splash_reabsorption: false,
            mesh_subdivisions: 48,
          )
        when QualityPreset::Medium
          new(
            preset: preset,
            swe_enabled: true,
            swe_grid_size: 64,
            gpu_swe_grid_size: 128,
            swe_window_size: 40.0_f32,
            photon_caustics: false,
            caustic_size: 0,
            gpu_caustic_size: 0,
            splash_particles: true,
            max_splash_particles: 384,
            splash_reabsorption: false,
            mesh_subdivisions: 64,
          )
        when QualityPreset::High
          new(
            preset: preset,
            swe_enabled: true,
            swe_grid_size: 96,
            gpu_swe_grid_size: 192,
            swe_window_size: 48.0_f32,
            photon_caustics: true,
            caustic_size: 64,
            gpu_caustic_size: 128,
            splash_particles: true,
            max_splash_particles: 1536,
            splash_reabsorption: true,
            mesh_subdivisions: 84,
          )
        else
          new(
            preset: QualityPreset::Ultra,
            swe_enabled: true,
            swe_grid_size: 128,
            gpu_swe_grid_size: 256,
            swe_window_size: 56.0_f32,
            photon_caustics: true,
            caustic_size: 96,
            gpu_caustic_size: 256,
            splash_particles: true,
            max_splash_particles: 3072,
            splash_reabsorption: true,
            mesh_subdivisions: 104,
          )
        end
      end

      # Selects a sensible default preset based on renderer capabilities.
      def self.for_features(features : G::RendererFeatures?) : self
        if features && features.compute?
          for_preset(QualityPreset::High)
        else
          for_preset(QualityPreset::Medium)
        end
      end
    end

    # Water state sampled at a world XZ coordinate (combined Gerstner + SWE).
    struct WaterSample
      getter height : Float32
      getter grad_x : Float32
      getter grad_z : Float32
      getter vel_x : Float32
      getter vel_z : Float32

      def initialize(@height : Float32 = 0_f32, @grad_x : Float32 = 0_f32, @grad_z : Float32 = 0_f32,
                     @vel_x : Float32 = 0_f32, @vel_z : Float32 = 0_f32)
      end

      def normal : M::Vec3
        inv = 1.0_f32 / ::Math.sqrt((@grad_x * @grad_x + 1.0_f32 + @grad_z * @grad_z).to_f64).to_f32
        M::Vec3.new(-@grad_x * inv, inv, -@grad_z * inv)
      end
    end

    # One impulse injected by a moving hull pontoon or submerged rigid body into the SWE grid.
    struct WaterImpulse
      getter x : Float32
      getter z : Float32
      getter vx : Float32
      getter vy : Float32
      getter vz : Float32
      getter radius : Float32
      getter strength : Float32

      def initialize(@x : Float32, @z : Float32, @vx : Float32, @vy : Float32, @vz : Float32,
                     @radius : Float32, @strength : Float32)
      end
    end

    # Six coastal trains and a longer offshore swell matching `shaders/ocean_water.slang`.
    # Evaluates identically on CPU (for zero-stall Rapier buoyancy) and GPU.
    class WaveField
      struct Train
        getter dir_x : Float32
        getter dir_z : Float32
        getter wavelength : Float32
        getter amplitude : Float32
        getter phase : Float32
        getter? offshore : Bool

        def initialize(@dir_x : Float32, @dir_z : Float32, @wavelength : Float32, @amplitude : Float32, @phase : Float32,
                       @offshore : Bool = false)
        end
      end

      # Identical constants to `evaluateGerstner` in `shaders/ocean_water.slang`.
      TRAINS = StaticArray[
        Train.new(0.848_f32, 0.530_f32, 34.0_f32, 0.34_f32, 0.4_f32),
        Train.new(0.423_f32, 0.906_f32, 22.5_f32, 0.24_f32, 1.9_f32),
        Train.new(-0.545_f32, 0.839_f32, 15.0_f32, 0.16_f32, 3.3_f32),
        Train.new(0.940_f32, -0.342_f32, 10.5_f32, 0.10_f32, 0.8_f32),
        Train.new(-0.866_f32, 0.500_f32, 7.2_f32, 0.06_f32, 2.5_f32),
        Train.new(0.259_f32, -0.966_f32, 4.8_f32, 0.035_f32, 4.7_f32),
        Train.new(0.600_f32, -0.800_f32, 57.0_f32, 0.33_f32, 2.1_f32, offshore: true),
      ]

      GRAVITY =      9.81_f32
      TWO_PI  = 6.2831853_f32

      property base_y : Float32
      property wave_scale : Float32
      property swell_amplitude : Float32
      property swell_speed : Float32
      property choppiness : Float32
      property shore_center_x : Float32
      property shore_center_z : Float32
      property calm_radius : Float32
      property open_sea_radius : Float32
      property wind_dir_x : Float32
      property wind_dir_z : Float32
      property wind_strength : Float32
      property squall = Squall.new
      property shelf : Shelf?
      property other_shelf : Shelf?

      def initialize(
        @base_y = -0.32_f32,
        @wave_scale = 1.0_f32,
        @swell_amplitude = 0.72_f32,
        @swell_speed = 0.92_f32,
        @choppiness = 0.75_f32,
        @shore_center_x = -2.0_f32,
        @shore_center_z = 2.0_f32,
        @calm_radius = 18.0_f32,
        @open_sea_radius = 52.0_f32,
        @wind_dir_x = 0.78_f32,
        @wind_dir_z = 0.625_f32,
        @wind_strength = 1.15_f32,
      )
      end

      def wind_direction : M::Vec3
        len = ::Math.sqrt((@wind_dir_x * @wind_dir_x + @wind_dir_z * @wind_dir_z).to_f64).to_f32
        return M::Vec3.new(1_f32, 0_f32, 0_f32) if len < 1e-5_f32
        M::Vec3.new(@wind_dir_x / len, 0_f32, @wind_dir_z / len)
      end

      # A trade wind blows across the channel. Bands of pressure travel
      # over the chart and repeat continuously at the tide clock wrap.
      def weather(x : Float32, z : Float32, seconds : Float64) : Nil
        turn = 2 * ::Math::PI
        t = seconds / Tide::PERIOD
        veer = 0.33 * ::Math.sin(turn * (7 * t - x / 845 - z / 1630)) +
               0.13 * ::Math.sin(turn * (11 * t + x / 620))
        # Headlands shelter the last approach, where the channel narrows.
        if @shelf
          open = exposure(x, z)
          veer *= 0.12 + 0.88 * open
        end
        @wind_dir_x = ::Math.sin(veer).to_f32
        @wind_dir_z = ::Math.cos(veer).to_f32
        gust = ::Math.sin(turn * (19 * t - z / 420 + x / 790))
        ripple = ::Math.sin(turn * (63 * t + x / 290 + z / 130))
        @squall = Squall.new(seconds)
        @wind_strength = (1.12 + 0.14 * gust + 0.065 * ripple + 0.70 * storm_at(x, z)).to_f32
      end

      def storm_at(x : Float32, z : Float32) : Float32
        @squall.strength(x, z, exposure(x, z))
      end

      def offshore_distance(x : Float32, z : Float32) : Float32
        first = @shelf || return 0_f32
        distance = first.distance(x, z)
        second = @other_shelf || return distance
        {distance, second.distance(x, z)}.min
      end

      private def smooth(t)
        v = t.clamp(0_f32, 1_f32)
        v * v * (3_f32 - 2_f32 * v)
      end

      def exposure(x : Float32, z : Float32) : Float32
        smooth((offshore_distance(x, z) - 22_f32) / 300_f32)
      end

      # Coastal swell factor matching oceanSwellMask in ocean_water.slang.
      def swell_mask(x : Float32, z : Float32, distance : Float32 = offshore_distance(x, z)) : Float32
        calm_r = {@calm_radius, 1.0_f32}.max
        open_r = {@open_sea_radius, calm_r + 1.0_f32}.max
        dx = x - @shore_center_x
        dz = z - @shore_center_z
        d = ::Math.sqrt((dx * dx + dz * dz).to_f64).to_f32
        harbor = 0.28_f32 + 0.72_f32 * smooth((d - calm_r) / (open_r - calm_r))
        inland = 0.27_f32 + 0.73_f32 * smooth((distance + 40_f32) / 40_f32)
        {harbor, inland}.min
      end

      # Samples world-space height, surface gradient `(dh/dx, dh/dz)` and
      # horizontal orbital velocity `(vx, vz)` at `(x, z)` and simulation *time*.
      def sample(x : Float32, z : Float32, time : Float32) : WaterSample
        distance = offshore_distance(x, z)
        open = smooth((distance - 22_f32) / 300_f32)
        storm = @squall.strength(x, z, open)
        return swell(x, z, time, distance, open, storm) if storm <= 0_f32
        breaker = Breaker.new(x, z, time, storm)
        base = swell(x - Breaker::DX * breaker.shift, z - Breaker::DZ * breaker.shift, time, distance, open, storm)
        WaterSample.new(base.height + breaker.height,
          base.grad_x + Breaker::DX * breaker.slope + Breaker::DZ * breaker.lateral,
          base.grad_z + Breaker::DZ * breaker.slope - Breaker::DX * breaker.lateral,
          base.vel_x + Breaker::DX * breaker.orbital,
          base.vel_z + Breaker::DZ * breaker.orbital)
      end

      private def swell(x, z, time, distance, open, storm)
        amp_scale = {@swell_amplitude, 0.0_f32}.max * {@wave_scale, 0.2_f32}.max *
                    swell_mask(x, z, distance) * (1_f32 + 0.92_f32 * open + 0.55_f32 * storm)
        speed_scale = {@swell_speed, 0.1_f32}.max
        q = ((@choppiness + storm * 0.7_f32) * 0.24_f32).clamp(0.0_f32, 0.42_f32)

        # One fixed-point inversion step compensates for Gerstner horizontal shift
        # so CPU vertical queries align accurately with GPU displaced vertices.
        eval_x = x
        eval_z = z
        if q > 0.001_f32 && amp_scale > 0.001_f32
          shift_x = 0.0_f32
          shift_z = 0.0_f32
          TRAINS.each do |train|
            next if train.offshore? && open == 0
            k = TWO_PI / train.wavelength
            c = ::Math.sqrt((GRAVITY / k).to_f64).to_f32 * speed_scale
            amp = train.amplitude * amp_scale * (train.offshore? ? open : 1_f32)
            f = k * (train.dir_x * x + train.dir_z * z) - k * c * time + train.phase
            cs = ::Math.cos(f.to_f64).to_f32
            shift_x += train.dir_x * (q * amp * cs)
            shift_z += train.dir_z * (q * amp * cs)
          end
          eval_x = x - shift_x
          eval_z = z - shift_z
        end

        h = @base_y
        gx = 0.0_f32
        gz = 0.0_f32
        vx = 0.0_f32
        vz = 0.0_f32

        TRAINS.each do |train|
          next if train.offshore? && open == 0
          k = TWO_PI / train.wavelength
          c = ::Math.sqrt((GRAVITY / k).to_f64).to_f32 * speed_scale
          omega = k * c
          amp = train.amplitude * amp_scale * (train.offshore? ? open : 1_f32)
          f = k * (train.dir_x * eval_x + train.dir_z * eval_z) - omega * time + train.phase
          s = ::Math.sin(f.to_f64).to_f32
          cs = ::Math.cos(f.to_f64).to_f32

          h += amp * s
          slope = k * amp * cs
          gx += train.dir_x * slope
          gz += train.dir_z * slope
          # Orbital wave current: crests push forward along wave direction, troughs draw back.
          orb = omega * amp * s * 0.45_f32
          vx += train.dir_x * orb
          vz += train.dir_z * orb
        end

        WaterSample.new(h, gx, gz, vx, vz)
      end
    end

    # Sliding local 2D conservative Shallow-Water Equations (SWE) solver ported
    # from `examples/fluid3d/flip3d.plr` (lines 183-421) and extended with:
    #   - cell-snapped toroidal scrolling to follow a sailing boat seamlessly,
    #   - boundary absorption sponge so wakes radiate cleanly out to sea,
    #   - terrain/shoreline obstacle reflection mask,
    #   - refracted photon-splatted caustics over bathymetry.
    class ShallowWaterGrid
      getter grid_n : Int32
      getter caustic_n : Int32
      getter world_size : Float32
      getter origin_x : Float32
      getter origin_z : Float32
      getter height : Slice(Float32)
      getter ux : Slice(Float32)
      getter uz : Slice(Float32)
      getter foam : Slice(Float32)
      getter reabsorb_dh : Slice(Float32)
      getter caustics : Slice(Float32)

      @height_tmp : Slice(Float32)
      @ux_tmp : Slice(Float32)
      @uz_tmp : Slice(Float32)
      @foam_tmp : Slice(Float32)
      @obstacle : Slice(UInt8)
      @seabed_depth : Slice(Float32)
      @caustics_raw : Slice(Float32)
      @surface_bytes : Bytes
      @caustics_bytes : Bytes
      @surface_stream : G::StreamingTexture
      @caustics_stream : G::StreamingTexture? = nil
      @dirty_surface = true
      @dirty_caustics = true

      def initialize(@grid_n : Int32 = 96, @world_size : Float32 = 30.0_f32, @caustic_n : Int32 = 64,
                     center_x : Float32 = 0.0_f32, center_z : Float32 = 24.0_f32)
        @grid_n = @grid_n.clamp(16, 256)
        @caustic_n = @caustic_n > 0 ? @caustic_n.clamp(16, 256) : 0
        @world_size = {@world_size, 4.0_f32}.max
        @origin_x = snap_origin(center_x - @world_size * 0.5_f32)
        @origin_z = snap_origin(center_z - @world_size * 0.5_f32)

        total = @grid_n * @grid_n
        @height = Slice(Float32).new(total, 0.0_f32)
        @ux = Slice(Float32).new(total, 0.0_f32)
        @uz = Slice(Float32).new(total, 0.0_f32)
        @foam = Slice(Float32).new(total, 0.0_f32)
        @height_tmp = Slice(Float32).new(total, 0.0_f32)
        @ux_tmp = Slice(Float32).new(total, 0.0_f32)
        @uz_tmp = Slice(Float32).new(total, 0.0_f32)
        @foam_tmp = Slice(Float32).new(total, 0.0_f32)
        @reabsorb_dh = Slice(Float32).new(total, 0.0_f32)
        @obstacle = Slice(UInt8).new(total, 0_u8)
        @seabed_depth = Slice(Float32).new(total, 1.8_f32)

        c_total = {@caustic_n * @caustic_n, 1}.max
        @caustics_raw = Slice(Float32).new(c_total, 1.0_f32)
        @caustics = Slice(Float32).new(c_total, 1.0_f32)
        @surface_bytes = Bytes.new(total * 4)
        @caustics_bytes = Bytes.new(c_total * 4)
        @surface_stream = G::StreamingTexture.new(@grid_n, @grid_n, color_space: G::ColorSpace::Linear)
        @caustics_stream = @caustic_n > 0 ? G::StreamingTexture.new(@caustic_n, @caustic_n, color_space: G::ColorSpace::Linear) : nil
        reset_packed_defaults
        @surface_stream.update(@surface_bytes)
        @caustics_stream.try &.update(@caustics_bytes)
      end

      def cell_size : Float32
        @world_size / @grid_n.to_f32
      end

      def clear : Nil
        @height.fill(0.0_f32)
        @ux.fill(0.0_f32)
        @uz.fill(0.0_f32)
        @foam.fill(0.0_f32)
        @reabsorb_dh.fill(0.0_f32)
        @caustics.fill(1.0_f32)
        @dirty_surface = true
        @dirty_caustics = true
      end

      # Shifts the local SWE window by whole cells so it tracks `(target_x, target_z)`
      # without introducing interpolation blur to active wakes.
      def recenter(target_x : Float32, target_z : Float32) : Bool
        desired_ox = snap_origin(target_x - @world_size * 0.5_f32)
        desired_oz = snap_origin(target_z - @world_size * 0.5_f32)
        dx_cells = ((desired_ox - @origin_x) / cell_size).round.to_i
        dz_cells = ((desired_oz - @origin_z) / cell_size).round.to_i
        return false if dx_cells == 0 && dz_cells == 0

        @origin_x = desired_ox
        @origin_z = desired_oz

        if dx_cells.abs >= @grid_n || dz_cells.abs >= @grid_n
          clear
          return true
        end

        shift_field(@height, @height_tmp, dx_cells, dz_cells)
        shift_field(@ux, @ux_tmp, dx_cells, dz_cells)
        shift_field(@uz, @uz_tmp, dx_cells, dz_cells)
        shift_field(@foam, @foam_tmp, dx_cells, dz_cells)
        @reabsorb_dh.fill(0.0_f32)
        @dirty_surface = true
        true
      end

      # Updates shore obstacle mask and seabed depth from the scene's terrain sampler.
      def update_bathymetry(water_y : Float32, & : Float32, Float32 -> Float32?) : Nil
        n = @grid_n
        cs = cell_size
        n.times do |grid_z|
          wz = @origin_z + (grid_z.to_f32 + 0.5_f32) * cs
          row = grid_z * n
          n.times do |grid_x|
            wx = @origin_x + (grid_x.to_f32 + 0.5_f32) * cs
            idx = row + grid_x
            if ty = yield wx, wz
              depth = water_y - ty
              if depth <= -0.05_f32
                @obstacle[idx] = 1_u8
                @seabed_depth[idx] = 0.25_f32
              else
                @obstacle[idx] = 0_u8
                @seabed_depth[idx] = depth.clamp(0.30_f32, 4.5_f32)
              end
            else
              @obstacle[idx] = 0_u8
              @seabed_depth[idx] = 2.0_f32
            end
          end
        end
      end

      # Accumulates a re-absorbed 3D droplet micro-ripple into the SWE grid
      # (CPU counterpart of `eval_reabsorb_impulse` + `sumBy` in `flip3d.plr:524-557`).
      def add_reabsorb_ripple(wx : Float32, wz : Float32, dh : Float32) : Nil
        fx = (wx - @origin_x) / cell_size
        fz = (wz - @origin_z) / cell_size
        ix = fx.floor.to_i
        iz = fz.floor.to_i
        return if ix < 1 || ix >= @grid_n - 1 || iz < 1 || iz >= @grid_n - 1
        idx = iz * @grid_n + ix
        @reabsorb_dh[idx] = (@reabsorb_dh[idx] + dh).clamp(-0.08_f32, 0.08_f32)
      end

      # Advances the conservative SWE grid and advected seafoam by *dt* seconds.
      def step(
        dt : Float32,
        impulses : Indexable(WaterImpulse),
        *,
        boat_inv : M::Mat4? = nil,
        boat_hull : StaticArray(Float32, 4) = StaticArray[3.65_f32, 0.62_f32, -0.32_f32, 0.0_f32],
        boat_vel : M::Vec3 = M::Vec3.new,
      ) : Nil
        return if dt <= 0.0_f32
        dt = dt.clamp(0.0005_f32, 0.05_f32)
        n = @grid_n
        cs = cell_size
        dt_scale = dt * 60.0_f32

        # 1. Inject rigid-body / hull-pontoon impulses into height, velocity, and foam
        #    (ported from `eval_one_swe_force` in `flip3d.plr:183-207`).
        impulses.each do |imp|
          next if imp.strength <= 0.0001_f32
          r = {imp.radius, cs * 0.85_f32}.max
          r2 = r * r
          max_dist = ::Math.sqrt((r2 * 6.5_f32).to_f64).to_f32
          min_gx = (((imp.x - max_dist - @origin_x) / cs).floor.to_i).clamp(1, n - 2)
          max_gx = (((imp.x + max_dist - @origin_x) / cs).ceil.to_i).clamp(1, n - 2)
          min_gz = (((imp.z - max_dist - @origin_z) / cs).floor.to_i).clamp(1, n - 2)
          max_gz = (((imp.z + max_dist - @origin_z) / cs).ceil.to_i).clamp(1, n - 2)
          next if min_gx > max_gx || min_gz > max_gz

          spd = ::Math.sqrt((imp.vx * imp.vx + imp.vz * imp.vz).to_f64).to_f32 + imp.vy.abs.to_f32
          (min_gz..max_gz).each do |grid_z|
            wz = @origin_z + (grid_z.to_f32 + 0.5_f32) * cs
            dz = wz - imp.z
            dz2 = dz * dz
            row = grid_z * n
            (min_gx..max_gx).each do |grid_x|
              idx = row + grid_x
              next if @obstacle[idx] != 0_u8
              wx = @origin_x + (grid_x.to_f32 + 0.5_f32) * cs
              dx = wx - imp.x
              d2 = dx * dx + dz2
              next if d2 > r2 * 6.5_f32

              q = d2 / r2
              g = ::Math.exp((-q * 1.55_f32).to_f64).to_f32
              inv_d = 1.0_f32 / ::Math.sqrt((d2 + r2 * 0.25_f32).to_f64).to_f32
              radial_push = (-imp.vy) * g * 0.18_f32 * imp.strength
              drag_x = (imp.vx * g * 0.20_f32 + dx * inv_d * radial_push) * imp.strength
              drag_z = (imp.vz * g * 0.20_f32 + dz * inv_d * radial_push) * imp.strength
              dot_v = (dx * imp.vx + dz * imp.vz) * inv_d
              dh = (imp.vy * (1.0_f32 - 0.70_f32 * q) * 0.014_f32 + dot_v * 0.005_f32) * g * imp.strength
              foam_add = ((spd - 1.1_f32) * g * 0.20_f32 * imp.strength).clamp(0.0_f32, 0.42_f32)

              @height[idx] = (@height[idx] + dh.clamp(-0.055_f32, 0.055_f32) * dt_scale).clamp(-0.45_f32, 0.45_f32)
              @ux[idx] = (@ux[idx] + drag_x.clamp(-1.2_f32, 1.2_f32) * dt_scale).clamp(-2.6_f32, 2.6_f32)
              @uz[idx] = (@uz[idx] + drag_z.clamp(-1.2_f32, 1.2_f32) * dt_scale).clamp(-2.6_f32, 2.6_f32)
              @foam[idx] = (@foam[idx] + foam_add * 0.16_f32 * dt_scale).clamp(0.0_f32, 0.78_f32)
            end
          end
        end

        # 1b. Physical Archimedes + hydrodynamic boat hull & outrigger displacement
        #     (CPU parity with `ocean_swe.slang` `sweImpulseAndFoam`).
        if boat_inv && boat_hull[3] > 0.01_f32
          apply_boat_hull_displacement(n, cs, dt_scale, boat_inv, boat_hull, boat_vel)
        end

        # 2. Apply smoothed secondary micro-ripples from re-absorbed 3D droplets.
        apply_reabsorb_ripples(n)

        # 3. Advect, diffuse, and decay organic seafoam along SWE currents
        #    (ported from `flip3d.plr:317-338`).
        step_foam(n, dt, dt_scale)

        # 4. CFL-safe adaptive SWE substeps (wave speed c = sqrt(g * depth)).
        c_max = ::Math.sqrt(11.5 * 3.0).to_f32
        max_dt_sub = (0.34_f32 * cs / c_max).clamp(0.0025_f32, 0.012_f32)
        n_sub = ((dt / max_dt_sub).to_i + 1).clamp(1, 8)
        dt_sub = dt / n_sub.to_f32
        n_sub.times { step_swe_substep(dt_sub) }

        @dirty_surface = true
      end

      # Samples ambient SWE water around a body's perimeter ring (radius ~1.4r)
      # rather than the single cell underneath it, preventing self-induced buoyancy
      # oscillation (ported from `sample_water_ring_host` in `flip3d.plr:616-652`).
      def sample_ring(wx : Float32, wz : Float32, radius : Float32) : WaterSample
        return WaterSample.new unless inside_inner?(wx, wz)
        sr = (radius * 1.40_f32).clamp(cell_size * 0.8_f32, 1.8_f32)
        sd = sr * 0.70710678_f32

        h_xp = sample_cell(@height, wx + sr, wz)
        h_xm = sample_cell(@height, wx - sr, wz)
        h_zp = sample_cell(@height, wx, wz + sr)
        h_zm = sample_cell(@height, wx, wz - sr)
        h_pp = sample_cell(@height, wx + sd, wz + sd)
        h_pm = sample_cell(@height, wx + sd, wz - sd)
        h_mp = sample_cell(@height, wx - sd, wz + sd)
        h_mm = sample_cell(@height, wx - sd, wz - sd)
        h_avg = (h_xp + h_xm + h_zp + h_zm + h_pp + h_pm + h_mp + h_mm) * 0.125_f32

        inv_2sr = 0.5_f32 / sr
        gx = (h_xp - h_xm) * inv_2sr
        gz = (h_zp - h_zm) * inv_2sr

        ux_avg = (
          sample_cell(@ux, wx + sr, wz) +
          sample_cell(@ux, wx - sr, wz) +
          sample_cell(@ux, wx, wz + sr) +
          sample_cell(@ux, wx, wz - sr)
        ) * 0.25_f32
        uz_avg = (
          sample_cell(@uz, wx + sr, wz) +
          sample_cell(@uz, wx - sr, wz) +
          sample_cell(@uz, wx, wz + sr) +
          sample_cell(@uz, wx, wz - sr)
        ) * 0.25_f32

        fade = edge_fade(wx, wz)
        WaterSample.new(h_avg * fade, gx * fade, gz * fade, ux_avg * fade, uz_avg * fade)
      end

      # Samples SWE height directly at `(wx, wz)`.
      def sample_height(wx : Float32, wz : Float32) : Float32
        return 0.0_f32 unless inside_inner?(wx, wz)
        sample_cell(@height, wx, wz) * edge_fade(wx, wz)
      end

      # Computes refracted photon-splatted caustics (ported from `build_caustics_gpu`
      # in `flip3d.plr:370-421`), using actual seabed depth per SWE cell.
      def build_photon_caustics(sun_dir : M::Vec3) : Nil
        cn = @caustic_n
        return if cn <= 0
        n = @grid_n
        cs = cell_size
        inv_2dx = 0.5_f32 / cs
        @caustics_raw.fill(0.0_f32)

        # Incident ray points from sun toward water (negative sun direction).
        slen = ::Math.sqrt((sun_dir.x * sun_dir.x + sun_dir.y * sun_dir.y + sun_dir.z * sun_dir.z).to_f64).to_f32
        ix = slen > 1e-4_f32 ? -sun_dir.x / slen : -0.5388_f32
        iy = slen > 1e-4_f32 ? -sun_dir.y.abs.to_f32 / slen : -0.7837_f32
        iz = slen > 1e-4_f32 ? -sun_dir.z / slen : 0.3135_f32
        eta = 0.75_f32
        ratio = cn.to_f32 / n.to_f32
        energy = ratio * ratio
        inv_size = 1.0_f32 / @world_size
        cf = cn.to_f32

        (1...(n - 1)).each do |grid_z|
          row = grid_z * n
          wz = @origin_z + (grid_z.to_f32 + 0.5_f32) * cs
          (1...(n - 1)).each do |grid_x|
            idx = row + grid_x
            next if @obstacle[idx] != 0_u8
            wx = @origin_x + (grid_x.to_f32 + 0.5_f32) * cs
            dhdx = (@height[idx + 1] - @height[idx - 1]) * inv_2dx * 2.2_f32
            dhdz = (@height[idx + n] - @height[idx - n]) * inv_2dx * 2.2_f32
            inv_len = 1.0_f32 / ::Math.sqrt((dhdx * dhdx + 1.0_f32 + dhdz * dhdz).to_f64).to_f32
            nx = -dhdx * inv_len
            ny = inv_len
            nz = -dhdz * inv_len

            cosi = (-(ix * nx + iy * ny + iz * nz)).clamp(0.0_f32, 1.0_f32)
            k = 1.0_f32 - eta * eta * (1.0_f32 - cosi * cosi)
            factor = eta * cosi - ::Math.sqrt({k, 0.0001_f32}.max.to_f64).to_f32
            tx = ix * eta + nx * factor
            ty = iy * eta + ny * factor
            tz = iz * eta + nz * factor
            next unless ty < -0.05_f32

            depth = @seabed_depth[idx] + @height[idx]
            t_fl = -depth / ty
            fx = wx + tx * t_fl
            fz = wz + tz * t_fl
            u = (fx - @origin_x) * inv_size
            v = (fz - @origin_z) * inv_size
            next if u < 0.0_f32 || u >= 1.0_f32 || v < 0.0_f32 || v >= 1.0_f32

            cx = (u * cf).to_i.clamp(0, cn - 1)
            cz = (v * cf).to_i.clamp(0, cn - 1)
            @caustics_raw[cz * cn + cx] += energy
          end
        end

        # 3x3 isotropic kernel filter matching `flip3d.plr:416-420`.
        cn.times do |caustic_z|
          zm = {caustic_z - 1, 0}.max
          zp = {caustic_z + 1, cn - 1}.min
          row = caustic_z * cn
          row_m = zm * cn
          row_p = zp * cn
          cn.times do |caustic_x|
            xm = {caustic_x - 1, 0}.max
            xp = {caustic_x + 1, cn - 1}.min
            axial = (@caustics_raw[row_m + caustic_x] + @caustics_raw[row + xm] + @caustics_raw[row + xp] + @caustics_raw[row_p + caustic_x]) * 0.12_f32
            diag = (@caustics_raw[row_m + xm] + @caustics_raw[row_m + xp] + @caustics_raw[row_p + xm] + @caustics_raw[row_p + xp]) * 0.05_f32
            @caustics[row + caustic_x] = (@caustics_raw[row + caustic_x] * 0.32_f32 + axial + diag).clamp(0.22_f32, 3.6_f32)
          end
        end
        @dirty_caustics = true
      end

      # Packs `(h, nx, nz, foam)` into a reusable `StreamingTexture` for `ocean_water.slang`'s `normalMap`.
      def surface_texture : G::Texture
        if @dirty_surface
          pack_surface_bytes
          @surface_stream.update(@surface_bytes)
          @dirty_surface = false
        end
        @surface_stream.texture
      end

      # Packs photon caustics into a reusable `StreamingTexture` for `ocean_water.slang`'s `occlusionMap`.
      def caustics_texture : G::Texture?
        stream = @caustics_stream
        return unless stream
        if @dirty_caustics
          pack_caustics_bytes
          stream.update(@caustics_bytes)
          @dirty_caustics = false
        end
        stream.texture
      end

      private def reset_packed_defaults : Nil
        n = @grid_n * @grid_n
        n.times do |i|
          o = i * 4
          @surface_bytes[o] = 128_u8
          @surface_bytes[o + 1] = 128_u8
          @surface_bytes[o + 2] = 128_u8
          @surface_bytes[o + 3] = 0_u8
        end
        cn = {@caustic_n * @caustic_n, 1}.max
        cn.times do |i|
          o = i * 4
          @caustics_bytes[o] = 80_u8
          @caustics_bytes[o + 1] = 80_u8
          @caustics_bytes[o + 2] = 80_u8
          @caustics_bytes[o + 3] = 255_u8
        end
      end

      private def pack_surface_bytes : Nil
        n = @grid_n
        inv_2dx = 0.5_f32 / cell_size
        n.times do |grid_z|
          zm = {grid_z - 1, 0}.max
          zp = {grid_z + 1, n - 1}.min
          row = grid_z * n
          row_m = zm * n
          row_p = zp * n
          n.times do |grid_x|
            xm = {grid_x - 1, 0}.max
            xp = {grid_x + 1, n - 1}.min
            idx = row + grid_x
            h = @height[idx]
            dhdx = (@height[row + xp] - @height[row + xm]) * inv_2dx
            dhdz = (@height[row_p + grid_x] - @height[row_m + grid_x]) * inv_2dx
            inv_len = 1.0_f32 / ::Math.sqrt((dhdx * dhdx + 1.0_f32 + dhdz * dhdz).to_f64).to_f32
            nx = -dhdx * inv_len
            nz = -dhdz * inv_len
            foam = @foam[idx]

            o = idx * 4
            @surface_bytes[o] = (((h / 0.85_f32) * 0.5_f32 + 0.5_f32).clamp(0.0_f32, 1.0_f32) * 255.0_f32).to_u8
            @surface_bytes[o + 1] = ((nx * 0.5_f32 + 0.5_f32).clamp(0.0_f32, 1.0_f32) * 255.0_f32).to_u8
            @surface_bytes[o + 2] = ((nz * 0.5_f32 + 0.5_f32).clamp(0.0_f32, 1.0_f32) * 255.0_f32).to_u8
            @surface_bytes[o + 3] = (foam.clamp(0.0_f32, 1.0_f32) * 255.0_f32).to_u8
          end
        end
      end

      private def pack_caustics_bytes : Nil
        cn = @caustic_n
        return if cn <= 0
        total = cn * cn
        total.times do |i|
          v = ((@caustics[i] / 3.2_f32).clamp(0.0_f32, 1.0_f32) * 255.0_f32).to_u8
          o = i * 4
          @caustics_bytes[o] = v
          @caustics_bytes[o + 1] = v
          @caustics_bytes[o + 2] = v
          @caustics_bytes[o + 3] = 255_u8
        end
      end

      private def snap_origin(val : Float32) : Float32
        cs = cell_size
        (val / cs).floor * cs
      end

      private def shift_field(src : Slice(Float32), dst : Slice(Float32), dx : Int32, dz : Int32) : Nil
        n = @grid_n
        dst.fill(0.0_f32)
        n.times do |grid_z|
          sz = grid_z + dz
          next if sz < 0 || sz >= n
          dst_row = grid_z * n
          src_row = sz * n
          n.times do |grid_x|
            sx = grid_x + dx
            next if sx < 0 || sx >= n
            dst[dst_row + grid_x] = src[src_row + sx]
          end
        end
        src.copy_from(dst)
      end

      private def apply_reabsorb_ripples(n : Int32) : Nil
        has_any = false
        @reabsorb_dh.each do |val|
          if val != 0.0_f32
            has_any = true
            break
          end
        end
        return unless has_any

        (1...(n - 1)).each do |grid_z|
          row = grid_z * n
          (1...(n - 1)).each do |grid_x|
            idx = row + grid_x
            next if @obstacle[idx] != 0_u8
            c = @reabsorb_dh[idx]
            nbr = (@reabsorb_dh[idx - n] + @reabsorb_dh[idx - 1] + @reabsorb_dh[idx + 1] + @reabsorb_dh[idx + n]) * 0.16_f32
            dh = (c * 0.36_f32 + nbr).clamp(-0.04_f32, 0.04_f32)
            next if dh.abs.to_f32 < 1e-6_f32
            @height[idx] = (@height[idx] + dh).clamp(-0.48_f32, 0.55_f32)
            @foam[idx] = (@foam[idx] + (dh.abs.to_f32 * 5.0_f32).clamp(0.0_f32, 0.35_f32)).clamp(0.0_f32, 0.95_f32)
          end
        end
        @reabsorb_dh.fill(0.0_f32)
      end

      private def step_foam(n : Int32, dt : Float32, dt_scale : Float32) : Nil
        f_blur = (0.055_f32 * dt_scale).clamp(0.0_f32, 0.14_f32)
        f_keep = 1.0_f32 - f_blur
        f_adv = (0.24_f32 * dt / cell_size).clamp(0.0_f32, 0.45_f32)
        f_decay = ::Math.exp((-0.80_f32 * dt).to_f64).to_f32

        n.times do |grid_z|
          zm = {grid_z - 1, 0}.max
          zp = {grid_z + 1, n - 1}.min
          row = grid_z * n
          row_m = zm * n
          row_p = zp * n
          n.times do |grid_x|
            xm = {grid_x - 1, 0}.max
            xp = {grid_x + 1, n - 1}.min
            idx = row + grid_x
            if @obstacle[idx] != 0_u8
              @foam_tmp[idx] = 0.0_f32
              next
            end
            fc = @foam[idx]
            nbr = (@foam[row_m + grid_x] + @foam[row + xm] + @foam[row + xp] + @foam[row_p + grid_x]) * 0.25_f32
            blurred = fc * f_keep + nbr * f_blur
            dfdx = (@foam[row + xp] - @foam[row + xm]) * 0.5_f32
            dfdz = (@foam[row_p + grid_x] - @foam[row_m + grid_x]) * 0.5_f32
            adv = (@ux[idx] * dfdx + @uz[idx] * dfdz) * f_adv
            @foam_tmp[idx] = ((blurred - adv).clamp(0.0_f32, 1.0_f32) * f_decay).clamp(0.0_f32, 0.92_f32)
          end
        end
        @foam.copy_from(@foam_tmp)
      end

      private def step_swe_substep(dt_sub : Float32) : Nil
        n = @grid_n
        inv_2dx = 0.5_f32 / cell_size
        g = 11.5_f32
        sub_ratio = dt_sub / 0.004_f32
        u_smooth = (0.024_f32 * sub_ratio).clamp(0.0_f32, 0.048_f32)
        u_keep = 1.0_f32 - u_smooth
        u_damp = ::Math.exp((-0.22_f32 * dt_sub).to_f64).to_f32
        h_sm = (0.008_f32 * sub_ratio).clamp(0.0_f32, 0.016_f32)
        h_keep = 1.0_f32 - h_sm
        h_damp = ::Math.exp((-0.10_f32 * dt_sub).to_f64).to_f32

        # Phase 1: Update horizontal momentum (ux, uz) from height gradient.
        n.times do |grid_z|
          zm = {grid_z - 1, 0}.max
          zp = {grid_z + 1, n - 1}.min
          row = grid_z * n
          row_m = zm * n
          row_p = zp * n
          n.times do |grid_x|
            idx = row + grid_x
            if grid_x == 0 || grid_x == n - 1 || grid_z == 0 || grid_z == n - 1 || @obstacle[idx] != 0_u8
              @ux_tmp[idx] = 0.0_f32
              @uz_tmp[idx] = 0.0_f32
              next
            end
            xm = grid_x - 1
            xp = grid_x + 1
            dhdx = ((@height[row_m + xp] + 2.0_f32 * @height[row + xp] + @height[row_p + xp]) -
                    (@height[row_m + xm] + 2.0_f32 * @height[row + xm] + @height[row_p + xm])) * 0.25_f32
            dhdz = ((@height[row_p + xm] + 2.0_f32 * @height[row_p + grid_x] + @height[row_p + xp]) -
                    (@height[row_m + xm] + 2.0_f32 * @height[row_m + grid_x] + @height[row_m + xp])) * 0.25_f32

            ux_nbr = (@ux[row_m + grid_x] + @ux[row + xm] + @ux[row + xp] + @ux[row_p + grid_x]) * 0.25_f32
            uz_nbr = (@uz[row_m + grid_x] + @uz[row + xm] + @uz[row + xp] + @uz[row_p + grid_x]) * 0.25_f32
            ux_s = @ux[idx] * u_keep + ux_nbr * u_smooth
            uz_s = @uz[idx] * u_keep + uz_nbr * u_smooth

            sponge = boundary_sponge(grid_x, grid_z, n)
            @ux_tmp[idx] = ((ux_s - g * dhdx * inv_2dx * dt_sub) * u_damp * sponge).clamp(-5.6_f32, 5.6_f32)
            @uz_tmp[idx] = ((uz_s - g * dhdz * inv_2dx * dt_sub) * u_damp * sponge).clamp(-5.6_f32, 5.6_f32)
          end
        end
        @ux.copy_from(@ux_tmp)
        @uz.copy_from(@uz_tmp)

        # Phase 2: Update surface height from velocity divergence.
        n.times do |grid_z|
          zm = {grid_z - 1, 0}.max
          zp = {grid_z + 1, n - 1}.min
          row = grid_z * n
          row_m = zm * n
          row_p = zp * n
          n.times do |grid_x|
            idx = row + grid_x
            if @obstacle[idx] != 0_u8
              @height_tmp[idx] = 0.0_f32
              next
            end
            xm = {grid_x - 1, 0}.max
            xp = {grid_x + 1, n - 1}.min
            duxdx = ((@ux[row_m + xp] + 2.0_f32 * @ux[row + xp] + @ux[row_p + xp]) -
                     (@ux[row_m + xm] + 2.0_f32 * @ux[row + xm] + @ux[row_p + xm])) * 0.25_f32
            duzdz = ((@uz[row_p + xm] + 2.0_f32 * @uz[row_p + grid_x] + @uz[row_p + xp]) -
                     (@uz[row_m + xm] + 2.0_f32 * @uz[row_m + grid_x] + @uz[row_m + xp])) * 0.25_f32

            nbr = (@height[row_m + grid_x] + @height[row + xm] + @height[row + xp] + @height[row_p + grid_x]) * 0.20_f32 +
                  (@height[row_m + xm] + @height[row_m + xp] + @height[row_p + xm] + @height[row_p + xp]) * 0.05_f32
            h_s = @height[idx] * h_keep + nbr * h_sm
            div_u = (duxdx + duzdz) * inv_2dx
            depth = (2.35_f32 + h_s).clamp(0.45_f32, 3.2_f32)
            sponge = boundary_sponge(grid_x, grid_z, n)
            @height_tmp[idx] = ((h_s - depth * div_u * dt_sub) * h_damp * sponge).clamp(-0.82_f32, 0.82_f32)
          end
        end
        @height.copy_from(@height_tmp)
      end

      private def apply_boat_hull_displacement(
        n : Int32,
        cs : Float32,
        dt_scale : Float32,
        inv : M::Mat4,
        hull : StaticArray(Float32, 4),
        vel : M::Vec3,
      ) : Nil
        submersion = hull[3].clamp(0.0_f32, 1.0_f32)
        half_len = {hull[0], 0.5_f32}.max
        half_wid = {hull[1], 0.1_f32}.max
        boat_y = hull[2] + 0.25_f32

        r00 = inv[0, 0]; r01 = inv[0, 1]; r02 = inv[0, 2]; r03 = inv[0, 3]
        r20 = inv[2, 0]; r21 = inv[2, 1]; r22 = inv[2, 2]; r23 = inv[2, 3]

        local_vx = r00 * vel.x + r01 * vel.y + r02 * vel.z
        local_vz = r20 * vel.x + r21 * vel.y + r22 * vel.z
        fwd_spd = {-local_vz, 0.0_f32}.max
        h_spd = ::Math.sqrt((vel.x * vel.x + vel.z * vel.z).to_f64).to_f32

        (1...(n - 1)).each do |grid_z|
          wz = @origin_z + (grid_z.to_f32 + 0.5_f32) * cs
          row = grid_z * n
          (1...(n - 1)).each do |grid_x|
            idx = row + grid_x
            next if @obstacle[idx] != 0_u8
            wx = @origin_x + (grid_x.to_f32 + 0.5_f32) * cs
            lx = r00 * wx + r01 * boat_y + r02 * wz + r03
            lz = r20 * wx + r21 * boat_y + r22 * wz + r23
            next if lz.abs > half_len + 1.5_f32 || lx.abs > 3.2_f32

            dh, fx, fz, foam_add = eval_hull_cell_displacement(
              idx, lx, lz, half_len, half_wid, submersion,
              local_vx, fwd_spd, h_spd, r00, r02, -r20, -r22
            )
            next if dh.abs.to_f32 < 1e-6_f32 && fx.abs < 1e-6_f32 && fz.abs < 1e-6_f32 && foam_add < 1e-6_f32
            @height[idx] = (@height[idx] + dh.clamp(-0.055_f32, 0.055_f32) * dt_scale).clamp(-0.45_f32, 0.45_f32)
            @ux[idx] = (@ux[idx] + fx.clamp(-1.2_f32, 1.2_f32) * dt_scale).clamp(-2.6_f32, 2.6_f32)
            @uz[idx] = (@uz[idx] + fz.clamp(-1.2_f32, 1.2_f32) * dt_scale).clamp(-2.6_f32, 2.6_f32)
            @foam[idx] = (@foam[idx] + foam_add * 0.16_f32 * dt_scale).clamp(0.0_f32, 0.78_f32)
          end
        end
      end

      private def eval_hull_cell_displacement(
        idx : Int32,
        lx : Float32,
        lz : Float32,
        half_len : Float32,
        half_wid : Float32,
        submersion : Float32,
        local_vx : Float32,
        fwd_spd : Float32,
        h_spd : Float32,
        right_x : Float32,
        right_z : Float32,
        fwd_x : Float32,
        fwd_z : Float32,
      ) : Tuple(Float32, Float32, Float32, Float32)
        dh = 0.0_f32
        fx = 0.0_f32
        fz = 0.0_f32
        foam_add = 0.0_f32
        abs_z = lz.abs.to_f32
        abs_x = lx.abs.to_f32

        if abs_z < half_len + 1.4_f32 && abs_x < half_wid + 1.8_f32
          cdh, cfx, cfz, cfoam = eval_canoe_cell_displacement(
            idx, lx, lz, abs_z, half_len, half_wid, submersion,
            local_vx, fwd_spd, h_spd, right_x, right_z, fwd_x, fwd_z
          )
          dh += cdh; fx += cfx; fz += cfz; foam_add += cfoam
        end

        out_dist_x = (abs_x - 2.30_f32).abs.to_f32
        if out_dist_x < 0.75_f32 && abs_z < 2.65_f32
          kdh, kfx, kfz, kfoam = eval_katig_cell_displacement(
            idx, lx, abs_z, out_dist_x, submersion, fwd_spd, h_spd, right_x, right_z
          )
          dh += kdh; fx += kfx; fz += kfz; foam_add += kfoam
        end

        {dh, fx, fz, foam_add}
      end

      private def eval_canoe_cell_displacement(
        idx : Int32,
        lx : Float32,
        lz : Float32,
        abs_z : Float32,
        half_len : Float32,
        half_wid : Float32,
        submersion : Float32,
        local_vx : Float32,
        fwd_spd : Float32,
        h_spd : Float32,
        right_x : Float32,
        right_z : Float32,
        fwd_x : Float32,
        fwd_z : Float32,
      ) : Tuple(Float32, Float32, Float32, Float32)
        dh = 0.0_f32
        fx = 0.0_f32
        fz = 0.0_f32
        foam_add = 0.0_f32
        tz = (abs_z / half_len).clamp(0.0_f32, 1.0_f32)
        canoe_w = (half_wid * ({1.0_f32 - tz * tz, 0.0_f32}.max.to_f64 ** 0.42)).to_f32
        side = lx >= 0.0_f32 ? 1.0_f32 : -1.0_f32

        abs_x = lx.abs.to_f32
        inside_x = 1.0_f32 - smoothstep_f(canoe_w * 0.35_f32, canoe_w + 0.35_f32, abs_x)
        inside_z = 1.0_f32 - smoothstep_f(half_len * 0.65_f32, half_len + 0.35_f32, abs_z)
        hull_mask = inside_x * inside_z * submersion
        if hull_mask > 0.001_f32
          dh += (-0.14_f32 * hull_mask - @height[idx]) * 0.09_f32 * hull_mask
          target_out = (fwd_spd * 0.14_f32 + local_vx.abs.to_f32 * 0.12_f32).clamp(0.0_f32, 0.75_f32) * hull_mask
          fx += (right_x * side * target_out - @ux[idx]) * 0.22_f32 * hull_mask
          fz += (right_z * side * target_out - @uz[idx]) * 0.22_f32 * hull_mask
        end

        outside_x = abs_x - canoe_w
        if outside_x > -0.10_f32 && outside_x < 1.55_f32
          ox = {outside_x - 0.25_f32, 0.0_f32}.max / 0.65_f32
          collar_x = ::Math.exp((-ox * ox).to_f64).to_f32
          collar_z = 1.0_f32 - smoothstep_f(half_len * 0.70_f32, half_len + 0.95_f32, abs_z)
          collar = collar_x * collar_z * submersion
          bz = (lz + half_len * 0.80_f32) / 1.45_f32
          bow_zone = ::Math.exp((-bz * bz).to_f64).to_f32
          target_bow_h = (fwd_spd * 0.018_f32).clamp(0.0_f32, 0.11_f32) * bow_zone * collar
          dh += {target_bow_h - @height[idx], 0.0_f32}.max * 0.16_f32 * bow_zone * collar
          target_jet = (fwd_spd * 0.12_f32).clamp(0.0_f32, 0.60_f32) * bow_zone * collar
          jet_x = (right_x * side * 0.82_f32 + fwd_x * 0.52_f32) * target_jet
          jet_z = (right_z * side * 0.82_f32 + fwd_z * 0.52_f32) * target_jet
          fx += (jet_x - @ux[idx]) * 0.16_f32 * bow_zone * collar
          fz += (jet_z - @uz[idx]) * 0.16_f32 * bow_zone * collar
          move_foam = {fwd_spd - 0.80_f32, 0.0_f32}.max * 0.14_f32
          foam_add += (move_foam * collar * bow_zone).clamp(0.0_f32, 0.48_f32)
        end

        {dh, fx, fz, foam_add}
      end

      private def eval_katig_cell_displacement(
        idx : Int32,
        lx : Float32,
        abs_z : Float32,
        out_dist_x : Float32,
        submersion : Float32,
        fwd_spd : Float32,
        h_spd : Float32,
        right_x : Float32,
        right_z : Float32,
      ) : Tuple(Float32, Float32, Float32, Float32)
        k_mask = (1.0_f32 - smoothstep_f(0.10_f32, 0.34_f32, out_dist_x)) *
                 (1.0_f32 - smoothstep_f(1.90_f32, 2.45_f32, abs_z)) * submersion
        return {0.0_f32, 0.0_f32, 0.0_f32, 0.0_f32} if k_mask <= 0.001_f32
        k_sign = (lx.abs >= 2.30_f32 ? 1.0_f32 : -1.0_f32) * (lx >= 0.0_f32 ? 1.0_f32 : -1.0_f32)
        dh = (-0.06_f32 * k_mask - @height[idx]) * 0.08_f32 * k_mask
        k_out = (fwd_spd * 0.09_f32).clamp(0.0_f32, 0.45_f32) * k_mask
        fx = (right_x * k_sign * k_out - @ux[idx]) * 0.16_f32 * k_mask
        fz = (right_z * k_sign * k_out - @uz[idx]) * 0.16_f32 * k_mask
        foam_add = ({h_spd - 1.0_f32, 0.0_f32}.max * 0.10_f32 * k_mask).clamp(0.0_f32, 0.28_f32)
        {dh, fx, fz, foam_add}
      end

      private def smoothstep_f(edge0 : Float32, edge1 : Float32, x : Float32) : Float32
        t = ((x - edge0) / {edge1 - edge0, 1e-5_f32}.max).clamp(0.0_f32, 1.0_f32)
        t * t * (3.0_f32 - 2.0_f32 * t)
      end

      private def boundary_sponge(gx : Int32, gz : Int32, n : Int32) : Float32
        margin = {gx, gz, n - 1 - gx, n - 1 - gz}.min
        return 1.0_f32 if margin >= 4
        0.78_f32 + 0.055_f32 * margin.to_f32
      end

      private def inside_inner?(wx : Float32, wz : Float32) : Bool
        wx >= @origin_x + cell_size && wx <= @origin_x + @world_size - cell_size &&
          wz >= @origin_z + cell_size && wz <= @origin_z + @world_size - cell_size
      end

      private def edge_fade(wx : Float32, wz : Float32) : Float32
        u = (wx - @origin_x) / @world_size
        v = (wz - @origin_z) / @world_size
        edge = {u, 1.0_f32 - u, v, 1.0_f32 - v}.min
        t = ((edge - 0.02_f32) / 0.12_f32).clamp(0.0_f32, 1.0_f32)
        t * t * (3.0_f32 - 2.0_f32 * t)
      end

      private def sample_cell(buf : Slice(Float32), wx : Float32, wz : Float32) : Float32
        fx = ((wx - @origin_x) / cell_size - 0.5_f32).clamp(0.0_f32, (@grid_n - 1).to_f32)
        fz = ((wz - @origin_z) / cell_size - 0.5_f32).clamp(0.0_f32, (@grid_n - 1).to_f32)
        ix = fx.to_i.clamp(0, @grid_n - 1)
        iz = fz.to_i.clamp(0, @grid_n - 1)
        buf[iz * @grid_n + ix]
      end
    end

    # 3D liquid splash particle (kind: 0=dead, 1=crown/jet/bow droplet, 2=underwater bubble).
    struct SplashParticle
      property x : Float32
      property y : Float32
      property z : Float32
      property vx : Float32
      property vy : Float32
      property vz : Float32
      property life : Float32
      property max_life : Float32
      property size : Float32
      property kind : UInt8

      def initialize(
        @x = 0.0_f32, @y = -10.0_f32, @z = 0.0_f32,
        @vx = 0.0_f32, @vy = 0.0_f32, @vz = 0.0_f32,
        @life = 0.0_f32, @max_life = 0.5_f32, @size = 0.12_f32, @kind = 0_u8,
      )
      end
    end

    # Scheduled rebounding Worthington jet emitted as a plunge cavity collapses.
    struct PendingJet
      property timer : Float32
      property x : Float32
      property z : Float32
      property energy : Float32

      def initialize(@timer : Float32, @x : Float32, @z : Float32, @energy : Float32)
      end
    end

    # 3D Splash Crowns, Worthington Jets, Bow-Wave Spray & Two-Way Re-Absorption
    # ported from `examples/fluid3d/flip3d.plr` (lines 478-562 & 675-811).
    class SplashSystem
      getter particles : Slice(SplashParticle)
      getter active_count : Int32 = 0
      getter reabsorbed_count : Int32 = 0
      getter last_reabsorbs = [] of Tuple(Float32, Float32, Float32)

      @cursor : Int32 = 0
      @rng : Random
      @pending_jets = [] of PendingJet

      def initialize(capacity : Int32 = 1536, seed : UInt64 = 20260420_u64)
        cap = {capacity, 1}.max
        @particles = Slice(SplashParticle).new(cap) { SplashParticle.new }
        @rng = Random.new(seed)
      end

      def capacity : Int32
        @particles.size
      end

      def resize(new_capacity : Int32) : Nil
        cap = {new_capacity, 1}.max
        return if cap == @particles.size
        @particles = Slice(SplashParticle).new(cap) { SplashParticle.new }
        @cursor = 0
        @active_count = 0
        @pending_jets.clear
      end

      def clear : Nil
        @particles.size.times { |i| @particles[i] = SplashParticle.new }
        @cursor = 0
        @active_count = 0
        @reabsorbed_count = 0
        @pending_jets.clear
      end

      # Schedules a delayed rebounding Worthington jet (matching `jet_timer = 216ms` in `flip3d.plr:925`).
      def schedule_worthington_jet(x : Float32, z : Float32, energy : Float32, delay : Float32 = 0.216_f32) : Nil
        @pending_jets << PendingJet.new(delay, x, z, energy)
      end

      # Emits a 360-degree 3D liquid splash crown with Rayleigh-Plateau rim fingering
      # plus rising underwater air bubbles (ported from `emit_splash_crown` in `flip3d.plr:683-740`).
      def emit_splash_crown(cx : Float32, cy : Float32, cz : Float32, radius : Float32,
                            energy : Float32, bvx : Float32, bvz : Float32, density : Float32) : Nil
        return if @particles.size <= 1
        scale = (@particles.size.to_f32 / 1536.0_f32).clamp(0.25_f32, 1.8_f32)
        base_count = if energy > 2.6_f32
                       140
                     elsif energy > 1.6_f32
                       84
                     elsif energy > 0.9_f32
                       44
                     else
                       20
                     end
        count = (base_count * scale).to_i.clamp(8, 220)
        cf = count.to_f32

        count.times do |k|
          frac = k.to_f32 / cf
          ang = frac * 6.2831853_f32 + (@rng.rand.to_f32 - 0.5_f32) * 0.09_f32
          lobe = 0.5_f32 + 0.5_f32 * ::Math.sin((ang * 9.0_f32 + cx * 3.5_f32).to_f64).to_f32
          fine = 0.5_f32 + 0.5_f32 * ::Math.cos((ang * 13.0_f32 - cz * 4.2_f32).to_f64).to_f32
          finger = 0.86_f32 + 0.34_f32 * lobe + 0.18_f32 * fine
          tier = @rng.rand.to_f32
          flare = tier > 0.72_f32 ? finger : (0.88_f32 + 0.16_f32 * lobe)
          e_scale = (energy * 0.46_f32).clamp(0.42_f32, 1.95_f32)
          out_spd = (0.75_f32 + tier * 1.35_f32) * e_scale * flare
          up_spd = (1.15_f32 + tier * 2.95_f32) * e_scale * flare
          rad_spawn = radius * (1.04_f32 + tier * 0.24_f32)
          life = 0.48_f32 + tier * 0.52_f32 + @rng.rand.to_f32 * 0.28_f32
          ca = ::Math.cos(ang.to_f64).to_f32
          sa = ::Math.sin(ang.to_f64).to_f32

          emit(SplashParticle.new(
            x: cx + ca * rad_spawn,
            y: cy + 0.02_f32 + tier * 0.10_f32,
            z: cz + sa * rad_spawn,
            vx: ca * out_spd + bvx * 0.30_f32,
            vy: up_spd,
            vz: sa * out_spd + bvz * 0.30_f32,
            life: life,
            max_life: life,
            size: 0.10_f32 + (1.0_f32 - tier) * 0.12_f32,
            kind: 1_u8,
          ))
        end

        nbub = density > 1.3_f32 ? 18 : 6
        nbub.times do
          ang = @rng.rand.to_f32 * 6.2831853_f32
          rr = radius * (0.28_f32 + @rng.rand.to_f32 * 0.62_f32)
          life = 0.85_f32 + @rng.rand.to_f32 * 1.05_f32
          emit(SplashParticle.new(
            x: cx + ::Math.cos(ang.to_f64).to_f32 * rr,
            y: cy - radius * (0.35_f32 + @rng.rand.to_f32 * 0.55_f32),
            z: cz + ::Math.sin(ang.to_f64).to_f32 * rr,
            vx: 0.0_f32,
            vy: 0.40_f32 + @rng.rand.to_f32 * 0.48_f32,
            vz: 0.0_f32,
            life: life,
            max_life: life,
            size: 0.07_f32 + @rng.rand.to_f32 * 0.05_f32,
            kind: 2_u8,
          ))
        end
      end

      # Emits a towering tapered central Worthington jet (`flip3d.plr:743-773`).
      def emit_worthington_jet(cx : Float32, cy : Float32, cz : Float32, energy : Float32) : Nil
        return if @particles.size <= 1
        scale = (@particles.size.to_f32 / 1536.0_f32).clamp(0.25_f32, 1.8_f32)
        count = ((energy > 2.2_f32 ? 96 : 56) * scale).to_i.clamp(16, 150)
        cf = count.to_f32
        e_scale = (energy * 0.48_f32).clamp(0.65_f32, 1.75_f32)

        count.times do |k|
          h_frac = k.to_f32 / cf
          ang = @rng.rand.to_f32 * 6.2831853_f32
          rad_max = 0.22_f32 * (1.0_f32 - h_frac * 0.58_f32) + 0.04_f32
          rr = ::Math.sqrt(@rng.rand).to_f32 * rad_max
          up_spd = (1.35_f32 + h_frac * 3.45_f32) * e_scale
          spread = (0.06_f32 + h_frac * 0.18_f32) * e_scale
          life = 0.65_f32 + h_frac * 0.45_f32 + @rng.rand.to_f32 * 0.25_f32
          ca = ::Math.cos(ang.to_f64).to_f32
          sa = ::Math.sin(ang.to_f64).to_f32

          emit(SplashParticle.new(
            x: cx + ca * rr,
            y: cy + 0.02_f32 + h_frac * 0.14_f32,
            z: cz + sa * rr,
            vx: ca * spread,
            vy: up_spd,
            vz: sa * spread,
            life: life,
            max_life: life,
            size: 0.11_f32 + (1.0_f32 - h_frac) * 0.10_f32,
            kind: 1_u8,
          ))
        end
      end

      # Emits a curling 3D bow-wave spray sheet off the front-sides of a moving hull
      # (`flip3d.plr:776-811`).
      def emit_bow_spray(cx : Float32, cy : Float32, cz : Float32, vx : Float32, vz : Float32, radius : Float32) : Nil
        return if @particles.size <= 1
        spd = ::Math.sqrt((vx * vx + vz * vz).to_f64).to_f32
        return if spd < 1.1_f32
        fx = vx / spd
        fz = vz / spd
        px = -fz
        pz = fx
        scale = (@particles.size.to_f32 / 1536.0_f32).clamp(0.25_f32, 1.6_f32)
        base_n = spd > 5.0_f32 ? 14 : (spd > 2.8_f32 ? 8 : 4)
        count = (base_n * scale).to_i.clamp(2, 24)

        count.times do
          side = @rng.rand > 0.5 ? 1.0_f32 : -1.0_f32
          fan = 0.45_f32 + @rng.rand.to_f32 * 0.85_f32
          out_x = fx * 0.32_f32 + px * side * fan
          out_z = fz * 0.32_f32 + pz * side * fan
          vel_s = (spd * 0.42_f32).clamp(0.55_f32, 2.8_f32) * (0.65_f32 + @rng.rand.to_f32 * 0.65_f32)
          life = 0.38_f32 + @rng.rand.to_f32 * 0.45_f32

          emit(SplashParticle.new(
            x: cx + fx * radius * 0.65_f32 + px * side * radius * (0.35_f32 + @rng.rand.to_f32 * 0.45_f32),
            y: cy + 0.04_f32 + @rng.rand.to_f32 * 0.08_f32,
            z: cz + fz * radius * 0.65_f32 + pz * side * radius * (0.35_f32 + @rng.rand.to_f32 * 0.45_f32),
            vx: out_x * vel_s,
            vy: (1.05_f32 + @rng.rand.to_f32 * 1.55_f32) * (spd * 0.28_f32).clamp(0.55_f32, 1.85_f32),
            vz: out_z * vel_s,
            life: life,
            max_life: life,
            size: 0.08_f32 + @rng.rand.to_f32 * 0.08_f32,
            kind: 1_u8,
          ))
        end
      end

      # Advances all active 3D splash & bubble particles and optionally scatters
      # landing droplets back into `swe` as secondary micro-ripples.
      def step(dt : Float32, sim_time : Float32, waves : WaveField, swe : ShallowWaterGrid?, *, reabsorb : Bool = true) : Nil
        return if dt <= 0.0_f32
        advance_pending_jets(dt, sim_time, waves, swe)

        drag_y = ::Math.exp((-0.24_f32 * dt).to_f64).to_f32
        drag_h = ::Math.exp((-0.42_f32 * dt).to_f64).to_f32
        active = 0
        reabsorbed = 0
        @last_reabsorbs.clear

        @particles.size.times do |i|
          particle = @particles[i]
          next if particle.kind == 0_u8
          surface_y = waves.sample(particle.x, particle.z, sim_time).height +
                      (swe ? swe.sample_height(particle.x, particle.z) : 0.0_f32)
          if particle.kind == 2_u8
            updated = advance_bubble(particle, dt, surface_y)
            @particles[i] = updated
            active += 1 if updated.kind != 0_u8
          else
            updated, did_reabsorb = advance_droplet(particle, dt, drag_h, drag_y, surface_y, swe, reabsorb)
            @particles[i] = updated
            active += 1 if updated.kind != 0_u8
            reabsorbed += 1 if did_reabsorb
          end
        end

        @active_count = active
        @reabsorbed_count = reabsorbed
      end

      private def advance_pending_jets(dt : Float32, sim_time : Float32, waves : WaveField, swe : ShallowWaterGrid?) : Nil
        return if @pending_jets.empty?
        remaining = [] of PendingJet
        @pending_jets.each do |jet|
          rem = jet.timer - dt
          if rem <= 0.0_f32
            wy = waves.sample(jet.x, jet.z, sim_time).height + (swe ? swe.sample_height(jet.x, jet.z) : 0.0_f32)
            emit_worthington_jet(jet.x, wy, jet.z, jet.energy)
          else
            remaining << PendingJet.new(rem, jet.x, jet.z, jet.energy)
          end
        end
        @pending_jets = remaining
      end

      private def advance_bubble(particle : SplashParticle, dt : Float32, surface_y : Float32) : SplashParticle
        nl = particle.life - dt
        ny = particle.y + particle.vy * dt
        return SplashParticle.new if nl <= 0.0_f32 || ny >= surface_y - 0.02_f32
        wob = ::Math.sin((nl * 15.0_f32 + particle.x * 8.0_f32).to_f64).to_f32 * 0.14_f32 * dt
        particle.x += wob
        particle.y = ny
        particle.z -= wob
        particle.life = nl
        particle
      end

      private def advance_droplet(particle : SplashParticle, dt : Float32, drag_h : Float32, drag_y : Float32,
                                  surface_y : Float32, swe : ShallowWaterGrid?, reabsorb : Bool) : Tuple(SplashParticle, Bool)
        nl = particle.life - dt
        nvy = (particle.vy - 9.81_f32 * dt) * drag_y
        nvx = particle.vx * drag_h
        nvz = particle.vz * drag_h
        nx = particle.x + nvx * dt
        ny = particle.y + nvy * dt
        nz = particle.z + nvz * dt

        if nl <= 0.0_f32 || (ny < surface_y - 0.02_f32 && nvy < 0.0_f32)
          did_reabsorb = false
          if reabsorb && ny < surface_y - 0.02_f32 && nvy < -0.35_f32
            dh = (nvy * 0.0045_f32).clamp(-0.022_f32, 0.0_f32)
            swe.add_reabsorb_ripple(particle.x, particle.z, dh) if swe
            @last_reabsorbs << {particle.x, particle.z, dh}
            did_reabsorb = true
          end
          {SplashParticle.new, did_reabsorb}
        else
          particle.x = nx
          particle.y = ny
          particle.z = nz
          particle.vx = nvx
          particle.vy = nvy
          particle.vz = nvz
          particle.life = nl
          {particle, false}
        end
      end

      # Batches all active 3D liquid droplets & bubbles into one translucent `Mesh3D`
      # of camera-facing spray billboards (runs on every backend without CPU framebuffer blits).
      def build_mesh(cam_right : M::Vec3, cam_up : M::Vec3) : G::Mesh3D?
        return if @active_count == 0
        positions = Array(Float32).new(@active_count * 12)
        normals = Array(Float32).new(@active_count * 12)
        uvs = Array(Float32).new(@active_count * 8)
        colors = Array(Float32).new(@active_count * 16)
        indices = Array(UInt32).new(@active_count * 6)

        rx = cam_right.x; ry = cam_right.y; rz = cam_right.z
        ux = cam_up.x; uy = cam_up.y; uz = cam_up.z
        vbase = 0_u32

        @particles.each do |particle|
          next if particle.kind == 0_u8
          fade = (particle.life / {particle.max_life, 0.01_f32}.max).clamp(0.0_f32, 1.0_f32)
          s = particle.size * 0.46_f32 * (0.50_f32 + 0.50_f32 * fade)
          # Stretch falling/rising liquid droplets slightly along velocity for crisp spray beads.
          sy_scale = particle.kind == 1_u8 ? (1.0_f32 + (particle.vy.abs.to_f32 * 0.16_f32).clamp(0.0_f32, 0.85_f32)) : 1.0_f32
          sh = s * sy_scale

          x0 = particle.x - rx * s - ux * sh; y0 = particle.y - ry * s - uy * sh; z0 = particle.z - rz * s - uz * sh
          x1 = particle.x + rx * s - ux * sh; y1 = particle.y + ry * s - uy * sh; z1 = particle.z + rz * s - uz * sh
          x2 = particle.x + rx * s + ux * sh; y2 = particle.y + ry * s + uy * sh; z2 = particle.z + rz * s + uz * sh
          x3 = particle.x - rx * s + ux * sh; y3 = particle.y - ry * s + uy * sh; z3 = particle.z - rz * s + uz * sh

          positions << x0 << y0 << z0 << x1 << y1 << z1 << x2 << y2 << z2 << x3 << y3 << z3
          4.times { normals << 0.0_f32 << 1.0_f32 << 0.0_f32 }
          uvs << 0.0_f32 << 0.0_f32 << 1.0_f32 << 0.0_f32 << 1.0_f32 << 1.0_f32 << 0.0_f32 << 1.0_f32

          cr, cg, cb, ca = if particle.kind == 2_u8
                             {0.76_f32, 0.95_f32, 1.0_f32, fade * 0.35_f32}
                           else
                             {0.84_f32, 0.96_f32, 1.0_f32, (0.16_f32 + 0.44_f32 * fade).clamp(0.0_f32, 0.62_f32)}
                           end
          4.times { colors << cr << cg << cb << ca }

          indices << vbase << (vbase + 1_u32) << (vbase + 2_u32)
          indices << vbase << (vbase + 2_u32) << (vbase + 3_u32)
          vbase += 4_u32
        end

        return if indices.empty?
        G::Mesh3D.new(
          G::Stream(Float32).new(positions),
          G::Stream(UInt32).new(indices),
          uvs: G::Stream(Float32).new(uvs),
          normals: G::Stream(Float32).new(normals),
          colors: G::Stream(Float32).new(colors),
        )
      end

      private def emit(sp : SplashParticle) : Nil
        @particles[@cursor] = sp
        @cursor = (@cursor + 1) % @particles.size
      end
    end

    # Builds a non-uniform radial-density ocean mesh: ultra-fine quads near the
    # center (around the sailing boat/camera) smoothly stretching out to cover
    # the full bay width/depth without wasting vertices on the distant horizon.
    module LodMeshBuilder
      # A fixed central patch resolves the same waves regardless of camera
      # range. Only the geometric skirt grows when the horizon moves out.
      private def self.axis(width, core, rings)
        half = width * 0.5_f32
        inner = {72_f32, half * 0.75_f32}.min
        Array(Float32).new(core + rings * 2 + 1) do |i|
          offset = i - rings - core * 0.5_f32
          beyond = offset.abs.to_f32 - core * 0.5_f32
          if beyond > 0
            limit = beyond == rings ? half : inner * (half / inner) ** (beyond / rings)
            offset < 0 ? -limit : limit
          else
            t = offset * 2_f32 / core
            t * (0.16_f32 + t * t * (0.50_f32 + 0.34_f32 * t * t)) * inner
          end
        end
      end

      def self.build(width : Float32, depth : Float32, subdivisions : Int32) : G::Mesh3D
        core = subdivisions.clamp(16, 160)
        rings = (core // 4).clamp(12, 32)
        sub = core + 2 * rings
        cols = sub + 1
        positions = Array(Float32).new(cols * cols * 3)
        normals = Array(Float32).new(cols * cols * 3)
        uvs = Array(Float32).new(cols * cols * 2)
        indices = Array(UInt32).new(sub * sub * 6)
        xs = axis(width, core, rings)
        zs = axis(depth, core, rings)

        zs.each do |local_z|
          v = local_z / depth + 0.5_f32
          xs.each do |local_x|
            positions << local_x << 0.0_f32 << local_z
            normals << 0.0_f32 << 1.0_f32 << 0.0_f32
            uvs << (local_x / width + 0.5_f32) << v
          end
        end

        sub.times do |row_z|
          sub.times do |col_x|
            i0 = (row_z * cols + col_x).to_u32
            i1 = i0 + 1_u32
            i2 = i0 + cols.to_u32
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

    # Central ECS resource holding the live ocean simulation state, quality tier,
    # SWE grid, splash particles, and shared query helpers for Rapier buoyancy.
    class Simulation
      getter settings : QualitySettings
      getter waves : WaveField
      getter tide = Tide.new
      getter? tidal = false
      getter datum : Float32 = -0.32_f32
      @sampled_datum : Float32 = -0.32_f32
      getter swe : ShallowWaterGrid?
      getter gpu_swe : GpuSweSolver? = nil
      getter splashes : SplashSystem
      getter sim_time : Float32 = 0.0_f32
      getter focus_x : Float32 = 0.0_f32
      getter focus_z : Float32 = 24.0_f32
      getter pending_impulses = [] of WaterImpulse
      getter gpu_pending_impulses = [] of WaterImpulse
      getter gpu_pending_reabsorbs = [] of Tuple(Float32, Float32, Float32)
      property gpu_pending_dt : Float32 = 0.0_f32
      property? gpu_compute_active : Bool = false
      property? bathy_dirty : Bool = true
      property? battle_water_mode : Bool = false
      property? mesh_dirty : Bool = true
      property boat_inv_matrix : M::Mat4? = nil
      property boat_hull_dims : StaticArray(Float32, 4) = StaticArray[3.65_f32, 0.62_f32, 1.15_f32, 0.0_f32]
      property boat_velocity : M::Vec3 = M::Vec3.new
      property boat_world_y : Float32 = -0.32_f32
      property boat_submersion : Float32 = 0.0_f32

      def initialize(preset : QualityPreset = QualityPreset::High)
        @settings = QualitySettings.for_preset(preset)
        @waves = WaveField.new
        @swe = @settings.swe_enabled? ? ShallowWaterGrid.new(@settings.swe_grid_size, @settings.swe_window_size, @settings.caustic_size) : nil
        @splashes = SplashSystem.new(@settings.splash_particles? ? @settings.max_splash_particles : 1)
      end

      def apply_preset(preset : QualityPreset) : Nil
        apply_settings(QualitySettings.for_preset(preset))
      end

      def cycle_preset : QualityPreset
        nxt = @settings.preset.next
        apply_preset(nxt)
        nxt
      end

      def apply_settings(new_settings : QualitySettings) : Nil
        old = @settings
        @settings = new_settings
        reconfigure_swe(old, new_settings)
        reconfigure_splashes(new_settings)
        @mesh_dirty = true if old.mesh_subdivisions != new_settings.mesh_subdivisions
      end

      private def reconfigure_swe(old : QualitySettings, new_settings : QualitySettings) : Nil
        if !new_settings.swe_enabled? || new_settings.swe_grid_size <= 0
          @swe = nil
          return
        end
        needs_rebuild = @swe.nil? || old.swe_grid_size != new_settings.swe_grid_size ||
                        old.caustic_size != new_settings.caustic_size ||
                        (old.swe_window_size - new_settings.swe_window_size).abs > 0.01_f32
        return unless needs_rebuild
        @swe = ShallowWaterGrid.new(
          new_settings.swe_grid_size,
          new_settings.swe_window_size,
          new_settings.photon_caustics? ? new_settings.caustic_size : 0,
          center_x: @focus_x,
          center_z: @focus_z,
        )
        @gpu_swe = nil
        @bathy_dirty = true
      end

      # Ensures the GPU compute SWE solver matches current quality settings when
      # a modern compute renderer is active; clears it when disabled.
      def ensure_gpu_swe(enabled : Bool) : GpuSweSolver?
        if !enabled || !@settings.swe_enabled? || @settings.gpu_swe_grid_size <= 0
          @gpu_compute_active = false
          @gpu_swe = nil
          return
        end
        @gpu_compute_active = true
        target_n = @settings.gpu_swe_grid_size
        target_cn = @settings.photon_caustics? ? @settings.gpu_caustic_size : 0
        existing = @gpu_swe
        if existing.nil? || existing.grid_n != target_n || existing.caustic_n != target_cn ||
           (existing.world_size - @settings.swe_window_size).abs > 0.01_f32
          built = GpuSweSolver.new(
            target_n,
            @settings.swe_window_size,
            target_cn,
            center_x: @focus_x,
            center_z: @focus_z,
          )
          @gpu_swe = built
          @bathy_dirty = true
          built
        else
          existing
        end
      end

      private def reconfigure_splashes(new_settings : QualitySettings) : Nil
        if !new_settings.splash_particles? || new_settings.max_splash_particles <= 0
          @splashes.resize(1)
          @splashes.clear
        elsif new_settings.max_splash_particles != @splashes.capacity
          @splashes.resize(new_settings.max_splash_particles)
        end
      end

      def queue_impulse(impulse : WaterImpulse) : Nil
        @pending_impulses << impulse
      end

      def set_focus(x : Float32, z : Float32) : Nil
        @focus_x = x
        @focus_z = z
        if gpu = @gpu_swe
          @bathy_dirty = true if gpu.recenter(x, z)
        elsif swe = @swe
          @bathy_dirty = true if swe.recenter(x, z)
        end
      end

      # Samples combined macro Gerstner swell + local SWE ring sample for buoyancy.
      def sample_for_body(wx : Float32, wz : Float32, radius : Float32) : WaterSample
        base = @waves.sample(wx, wz, @sim_time)
        if swe = @swe
          local = swe.sample_ring(wx, wz, radius)
          WaterSample.new(
            base.height + local.height,
            base.grad_x + local.grad_x,
            base.grad_z + local.grad_z,
            base.vel_x + local.vel_x,
            base.vel_z + local.vel_z,
          )
        else
          base
        end
      end

      # Steps the ocean clock, splash particles (+ secondary re-absorption),
      # and CPU SWE solver (when GPU compute SWE is not active).
      def step(dt : Float32, sun_dir : M::Vec3 = M::Vec3.new(-0.84_f32, 0.46_f32, 0.28_f32)) : Nil
        return if dt <= 0.0_f32
        @sim_time += dt
        if @tidal && !@battle_water_mode
          @tide.advance(dt)
          follow_tide
        end
        swe = @gpu_compute_active ? nil : @swe
        step_splashes(dt, swe)
        step_swe_or_queue_gpu(dt, swe, sun_dir)
        @pending_impulses.clear
      end

      private def step_splashes(dt : Float32, swe : ShallowWaterGrid?) : Nil
        return unless @settings.splash_particles?
        @splashes.step(dt, @sim_time, @waves, swe, reabsorb: @settings.splash_reabsorption?)
        if @gpu_compute_active && @settings.splash_reabsorption?
          @splashes.last_reabsorbs.each { |drop| @gpu_pending_reabsorbs << drop }
        end
      end

      private def step_swe_or_queue_gpu(dt : Float32, swe : ShallowWaterGrid?, sun_dir : M::Vec3) : Nil
        if @gpu_compute_active
          @gpu_pending_dt = (@gpu_pending_dt + dt).clamp(0.0_f32, 0.05_f32)
          @pending_impulses.each { |imp| @gpu_pending_impulses << imp }
        elsif swe
          subm = @boat_inv_matrix ? @boat_submersion : 0.0_f32
          hull = StaticArray[@boat_hull_dims[0], @boat_hull_dims[1], @boat_world_y, subm]
          swe.step(dt, @pending_impulses, boat_inv: @boat_inv_matrix, boat_hull: hull, boat_vel: @boat_velocity)
          swe.build_photon_caustics(sun_dir) if @settings.photon_caustics? && swe.caustic_n > 0
        end
      end

      def restore_tide(seconds : Float64) : Nil
        @tide.seek(seconds)
        @sim_time = @tide.seconds.to_f32
        follow_tide if @tidal
      end

      private def follow_tide : Nil
        @waves.base_y = @datum + @tide.height
        @waves.weather(@focus_x, @focus_z, @tide.seconds)
        # Keep the surface continuous. Re-sample the expensive depth grid
        # in small increments without clearing wakes, foam or splashes.
        if (@waves.base_y - @sampled_datum).abs >= 0.025_f32
          @sampled_datum = @waves.base_y
          @bathy_dirty = true
        end
      end

      def configure_scene(scene_id : String, water_y : Float32) : Nil
        @datum = @sampled_datum = @waves.base_y = water_y
        @waves.shelf = @waves.other_shelf = nil
        @tidal = scene_id == Archipelago::ID
        @waves.squall = Squall.new unless @tidal
        follow_tide if @tidal
        if scene_id.includes?("solis")
          @waves.shore_center_x = 0.0_f32
          @waves.shore_center_z = -18.0_f32
          @waves.calm_radius = 22.0_f32
          @waves.open_sea_radius = 60.0_f32
          @waves.swell_amplitude = 0.82_f32
        else
          @waves.shore_center_x = -2.0_f32
          @waves.shore_center_z = 2.0_f32
          @waves.calm_radius = 18.0_f32
          @waves.open_sea_radius = 52.0_f32
          @waves.swell_amplitude = 0.72_f32
        end
        @swe.try &.clear
        @gpu_swe.try &.clear
        @gpu_pending_impulses.clear
        @gpu_pending_reabsorbs.clear
        @gpu_pending_dt = 0.0_f32
        @splashes.clear
        @bathy_dirty = true
      end
    end

    # ECS plugin replacing Tideweave's flat `WaterPlane3D` material with the
    # Gerstner + SWE + photon-caustics ocean surface and batched 3D splashes.
    class Plugin
      include Garnet::Plugin

      @water_mesh : G::Mesh3D? = nil
      @water_mesh_size : Tuple(Float32, Float32, Int32)? = nil
      @splash_entity : Garnet::Entity? = nil
      @splash_material : G::Material3D
      @scene = Garnet::Scene.new
      @last_scene_id : String? = nil

      def initialize(@initial_preset : QualityPreset = QualityPreset::High)
        @splash_material = G::Material3D.new(
          tint: Garnet::Color::WHITE,
          texture: build_droplet_texture,
          sampler: G::Sampler3D.new(G::Filter::Linear, G::Wrap3D::Clamp, G::Wrap3D::Clamp),
          alpha: G::Alpha3D::Blend,
          unlit: true,
          double_sided: true,
          casts_shadow: false,
          depth_write: false,
        )
      end

      # Builds a soft radial circular water-droplet sprite so 3D splash particles render
      # as delicate round mist/droplet beads rather than hard square quads.
      private def build_droplet_texture : G::Texture
        size = 32
        bytes = Bytes.new(size * size * 4)
        half = (size - 1) * 0.5_f32
        size.times do |row_y|
          dy = (row_y.to_f32 - half) / half
          size.times do |col_x|
            dx = (col_x.to_f32 - half) / half
            r = ::Math.sqrt((dx * dx + dy * dy).to_f64).to_f32
            alpha = ((1.0_f32 - r).clamp(0.0_f32, 1.0_f32) ** 1.85).to_f32
            core = ((1.0_f32 - r * 1.4_f32).clamp(0.0_f32, 1.0_f32) ** 2.0).to_f32
            o = (row_y * size + col_x) * 4
            bytes[o] = ((0.85_f32 + 0.15_f32 * core) * 255.0_f32).to_u8
            bytes[o + 1] = ((0.95_f32 + 0.05_f32 * core) * 255.0_f32).to_u8
            bytes[o + 2] = 255_u8
            bytes[o + 3] = (alpha * 255.0_f32).to_u8
          end
        end
        G::Texture.new(G::Image.new(size, size, bytes))
      end

      def build(world : Garnet::World) : Nil
        world.resource(Simulation) { Simulation.new(@initial_preset) }

        # Step ocean simulation in FixedUpdate right after physics impulses are queued.
        world.schedule.add(:fixed_update, order: 5, name: "tideweave.ocean.step") do |world_ref, step_dt|
          ocean = world_ref.resource(Simulation)
          sync_scene_bounds(world_ref, ocean)
          sun = find_sun_direction(world_ref)
          ocean.step(step_dt, sun)
        end

        # Upgrade `WaterPlane3D` drawables with our custom Ocean Slang material + LOD mesh,
        # dispatch GPU compute SWE/caustics when supported, and batch 3D splash droplets.
        world.schedule.add(:prepare_render, order: -35, name: "tideweave.ocean.render") do |world_ref, _|
          ocean = world_ref.resource(Simulation)
          renderer = compute_renderer(world_ref)
          ocean.ensure_gpu_swe(!renderer.nil?)
          update_bathymetry_if_needed(world_ref, ocean)
          dispatch_gpu_swe(world_ref, ocean, renderer) if renderer
          sync_water_drawables(world_ref, ocean)
          sync_splash_drawable(world_ref, ocean)
        end
      end

      def close(world : Garnet::World) : Nil
        @water_mesh = nil
        @water_mesh_size = nil
        @splash_entity = nil
      end

      private def root_visible?(entity : Garnet::Entity) : Bool
        cur : Garnet::Entity? = entity
        while node = cur
          return false if node.dead? || node[S::Visibility]?.try(&.visible?) == false
          cur = node.parent
        end
        true
      end

      private def sync_scene_bounds(world : Garnet::World, sim : Simulation) : Nil
        scene_id = world.resource?(Garnet::SceneData::SceneManager).try(&.active_id) || "tideweave.baloa_cove"
        # The archipelago water plane moves with the tide. Never use its
        # previous world position as the next frame's mean sea level.
        water_y = Archipelago::SEA
        unless scene_id == Archipelago::ID
          water_y = sim.datum
          world.query(S::WaterPlane3D, S::Transform3D) do |entity, _, _|
            next unless root_visible?(entity)
            water_y = @scene.world_position_3d(entity).y
            break
          end
        end
        if scene_id != @last_scene_id || (sim.datum - water_y).abs > 0.001_f32
          @last_scene_id = scene_id
          sim.configure_scene(scene_id, water_y)
        end
        if (map = world.resource?(Archipelago::State)) && map.active? && !sim.battle_water_mode?
          # Shift the calm water envelope while both ports are far beyond
          # its open-sea radius. Preserve wave phase and the moving wake.
          port = map.island
          map.shelter(sim.waves)
          sim.waves.shore_center_x = port.x.to_f32
          sim.waves.shore_center_z = port.z + 9_f32
          sim.waves.calm_radius = 28_f32
          sim.waves.open_sea_radius = 79_f32
        end
      end

      private def compute_renderer(world : Garnet::World) : G::DrawingRenderer?
        {% if Garnet.has_constant?(:App) && Garnet::App.has_constant?(:Presenter) %}
          renderer = world.resource?(Garnet::App::Presenter).try(&.drawing_renderer)
          return nil unless renderer
          feats = renderer.features
          (feats.compute? && feats.storage_images?) ? renderer : nil
        {% else %}
          nil
        {% end %}
      end

      private def dispatch_gpu_swe(world : Garnet::World, sim : Simulation, renderer : G::DrawingRenderer) : Nil
        gpu = sim.gpu_swe || return
        dt = sim.gpu_pending_dt > 0.0_f32 ? sim.gpu_pending_dt : (1.0_f32 / 60.0_f32)
        sun = find_sun_direction(world)
        hull = StaticArray[sim.boat_hull_dims[0], sim.boat_hull_dims[1], sim.boat_world_y, sim.boat_inv_matrix ? sim.boat_submersion : 0.0_f32]
        gpu.step(
          renderer,
          dt,
          sim.gpu_pending_impulses,
          sim.gpu_pending_reabsorbs,
          sun,
          caustics: sim.settings.photon_caustics?,
          boat_inv: sim.boat_inv_matrix,
          boat_hull: hull,
          boat_vel: sim.boat_velocity,
        )
        sim.gpu_pending_impulses.clear
        sim.gpu_pending_reabsorbs.clear
        sim.gpu_pending_dt = 0.0_f32
      end

      # Resolve scene transforms once per recenter, then intersect the SWE
      # window with the terrain. A seam can touch two or four patches.
      def self.seabed_window(world : Garnet::World, terrain : Garnet::Scene::TerrainSampler,
                             x : Float32, z : Float32, size : Float32) : Garnet::Scene::TerrainSnapshot
        snapshot = terrain.snapshot(world)
        snapshot.patches.select! do |patch|
          half_w, half_d = patch.terrain.width / 2, patch.terrain.depth / 2
          patch.origin.x + half_w >= x && patch.origin.x - half_w <= x + size &&
            patch.origin.z + half_d >= z && patch.origin.z - half_d <= z + size
        end
        snapshot
      end

      private def update_bathymetry_if_needed(world : Garnet::World, sim : Simulation) : Nil
        return unless sim.bathy_dirty?
        terrain = world.resource?(Garnet::Scene::TerrainSampler)
        if terrain && (grid = sim.gpu_swe || sim.swe)
          bed = Plugin.seabed_window(world, terrain, grid.origin_x, grid.origin_z, grid.world_size)
          grid.update_bathymetry(sim.waves.base_y) { |x, row_z| bed.sample_height(x, row_z) }
        end
        sim.bathy_dirty = false
      end

      private def sync_reflection_level(world, level)
        root = world.resource?(Archipelago::State).try(&.root) || return
        reflection = root[S::PlanarReflection3D]? || return
        return if (reflection.plane.offset + level).abs <= 0.002_f32
        root << S::PlanarReflection3D.new(G::ClipPlane3D.above_y(level),
          reflection.width, reflection.height, reflection.clear)
      end

      private def sync_water_drawables(world : Garnet::World, sim : Simulation) : Nil
        settings = sim.settings
        swe_sampler = G::Sampler3D.new(G::Filter::Linear, G::Wrap3D::Clamp, G::Wrap3D::Clamp)
        normal_map, caustic_map, swe_region = resolve_swe_bindings(sim, swe_sampler)
        snapped_x = sim.battle_water_mode? ? 0.0_f32 : sim.focus_x.round
        snapped_z = sim.battle_water_mode? ? -26.0_f32 : sim.focus_z.round
        tidal = sim.tidal? && !sim.battle_water_mode?
        sync_reflection_level(world, sim.waves.base_y) if tidal

        world.query(S::WaterPlane3D, S::Transform3D) do |entity, water, transform|
          next unless root_visible?(entity)
          # Keep the ultra-dense (~24cm) LOD ocean mesh centered on the active boat/camera focus
          # (snapped in 1m steps to eliminate vertex swimming) so SWE & hull displacement deform real 3D geometry!
          level = tidal ? sim.waves.base_y : transform.position.y
          if transform.position.x != snapped_x || transform.position.z != snapped_z || (transform.position.y - level).abs > 0.0005_f32
            entity << transform.copy_with(position: M::Vec3.new(snapped_x, level, snapped_z))
          end
          mesh = ensure_water_mesh(water, settings, sim)
          material = build_water_material(water, sim, normal_map, caustic_map, swe_region)
          entity << S::Drawables3D.new([G::Draw3D.new(mesh, material: material)])
        end
      end

      private def resolve_swe_bindings(sim : Simulation, swe_sampler : G::Sampler3D) : Tuple(G::MaterialMap3D?, G::MaterialMap3D?, StaticArray(Float32, 4))
        if gpu = sim.gpu_swe
          n_map = G::MaterialMap3D.new(gpu.surface_texture, swe_sampler)
          c_tex = sim.settings.photon_caustics? ? gpu.caustics_texture : nil
          c_map = c_tex ? G::MaterialMap3D.new(c_tex, swe_sampler) : nil
          {n_map, c_map, StaticArray[gpu.origin_x, gpu.origin_z, gpu.world_size, 1.0_f32]}
        elsif swe = sim.swe
          n_map = G::MaterialMap3D.new(swe.surface_texture, swe_sampler)
          c_tex = sim.settings.photon_caustics? ? swe.caustics_texture : nil
          c_map = c_tex ? G::MaterialMap3D.new(c_tex, swe_sampler) : nil
          {n_map, c_map, StaticArray[swe.origin_x, swe.origin_z, swe.world_size, 1.0_f32]}
        else
          {nil, nil, StaticArray[0.0_f32, 0.0_f32, 1.0_f32, 0.0_f32]}
        end
      end

      private def ensure_water_mesh(water : S::WaterPlane3D, settings : QualitySettings, sim : Simulation) : G::Mesh3D
        mesh_w = {water.width, 380.0_f32}.max
        mesh_d = {water.depth, 380.0_f32}.max
        key = {mesh_w, mesh_d, settings.mesh_subdivisions}
        existing = @water_mesh
        if existing.nil? || @water_mesh_size != key || sim.mesh_dirty?
          built = LodMeshBuilder.build(mesh_w, mesh_d, settings.mesh_subdivisions)
          @water_mesh = built
          @water_mesh_size = key
          sim.mesh_dirty = false
          built
        else
          existing
        end
      end

      private def build_water_material(
        water : S::WaterPlane3D,
        sim : Simulation,
        normal_map : G::MaterialMap3D?,
        caustic_map : G::MaterialMap3D?,
        swe_region : StaticArray(Float32, 4),
      ) : G::Material3D
        waves = sim.waves
        params = Shaders::OceanWater::OceanWaterParameters.new
        params.wave_scale = water.wave_scale
        params.foam_distance = water.foam_distance
        params.reflection_strength = sim.settings.preset.low? ? 0_f32 : water.reflection_strength
        params.clarity = water.clarity
        params.swe_region = swe_region
        params.shelf = waves.shelf.try(&.uniforms) || StaticArray(Float32, 4).new(0_f32)
        params.other_shelf = waves.other_shelf.try(&.uniforms) || StaticArray(Float32, 4).new(0_f32)
        params.squall = waves.squall.uniforms
        params.swell_params = StaticArray[
          waves.swell_amplitude,
          waves.swell_speed,
          caustic_map ? 1.0_f32 : 0.0_f32,
          waves.choppiness,
        ]
        params.shore_focus = StaticArray[
          waves.shore_center_x,
          waves.shore_center_z,
          waves.calm_radius,
          waves.open_sea_radius,
        ]
        params.wind_and_time = StaticArray[
          waves.wind_dir_x,
          waves.wind_dir_z,
          waves.wind_strength,
          sim.sim_time,
        ]
        if inv = sim.boat_inv_matrix
          params.boat_inv_row0 = StaticArray[inv[0, 0], inv[0, 1], inv[0, 2], inv[0, 3]]
          params.boat_inv_row1 = StaticArray[inv[1, 0], inv[1, 1], inv[1, 2], inv[1, 3]]
          params.boat_inv_row2 = StaticArray[inv[2, 0], inv[2, 1], inv[2, 2], inv[2, 3]]
          params.boat_hull = StaticArray[sim.boat_hull_dims[0], sim.boat_hull_dims[1], sim.boat_hull_dims[2], 1.0_f32]
        else
          params.boat_inv_row0 = StaticArray[1.0_f32, 0.0_f32, 0.0_f32, 0.0_f32]
          params.boat_inv_row1 = StaticArray[0.0_f32, 1.0_f32, 0.0_f32, 0.0_f32]
          params.boat_inv_row2 = StaticArray[0.0_f32, 0.0_f32, 1.0_f32, 0.0_f32]
          params.boat_hull = StaticArray[3.65_f32, 0.60_f32, 1.15_f32, 0.0_f32]
        end

        phys = G::PhysicalMaterial3D.new(
          0.0_f32,
          0.08_f32,
          water.deep_color,
          normal_map: normal_map,
          occlusion_map: caustic_map,
        )
        G::Material3D.new(
          water.shallow_color,
          nil,
          G::Sampler3D.new(G::Filter::Linear, G::Wrap3D::Clamp, G::Wrap3D::Clamp),
          G::Alpha3D::Blend,
          0.5_f32,
          false,
          true,
          program: OCEAN_FRAGMENT_PROGRAM,
          vertex: OCEAN_VERTEX_PROGRAM,
          parameters: G::ShaderParameters.new(params),
          casts_shadow: false,
          physical: phys,
          reads_scene_depth: true,
          depth_write: false,
          receives_planar_reflection: true,
        )
      end

      private def sync_splash_drawable(world : Garnet::World, sim : Simulation) : Nil
        if !sim.settings.splash_particles? || sim.splashes.active_count == 0
          if sp = @splash_entity
            sp.delete(S::Drawables3D) unless sp.dead?
          end
          return
        end

        cam_right, cam_up = camera_basis(world)
        mesh = sim.splashes.build_mesh(cam_right, cam_up)
        return unless mesh

        ent = @splash_entity
        if ent.nil? || ent.dead?
          root = scene_root(world)
          ent = root ? world.spawn(S::Transform3D.new, parent: root) : world.spawn(S::Transform3D.new)
          @splash_entity = ent
        end
        ent << S::Drawables3D.new([G::Draw3D.new(mesh, material: @splash_material)])
      end

      private def scene_root(world : Garnet::World) : Garnet::Entity?
        world.query(S::Scene3DRoot) do |entity, _|
          return entity if root_visible?(entity)
        end
        nil
      end

      private def find_sun_direction(world : Garnet::World) : M::Vec3
        world.query(S::Environment3D) do |entity, env|
          next unless root_visible?(entity)
          env.environment.lights.each do |light|
            if light.directional?
              return light.vector
            end
          end
        end
        M::Vec3.new(-0.84_f32, 0.46_f32, 0.28_f32)
      end

      private def camera_basis(world : Garnet::World) : Tuple(M::Vec3, M::Vec3)
        world.query(S::ScreenCamera3D, S::Transform3D) do |entity, cam, _|
          next unless cam.active? && root_visible?(entity)
          mat = @scene.world_transform_3d(entity)
          right = M::Vec3.new(mat[0], mat[1], mat[2])
          up = M::Vec3.new(mat[4], mat[5], mat[6])
          rlen = right.length
          ulen = up.length
          return {
            rlen > 1e-4_f32 ? right / rlen : M::Vec3.new(1_f32, 0_f32, 0_f32),
            ulen > 1e-4_f32 ? up / ulen : M::Vec3.new(0_f32, 1_f32, 0_f32),
          }
        end
        {M::Vec3.new(1_f32, 0_f32, 0_f32), M::Vec3.new(0_f32, 1_f32, 0_f32)}
      end
    end
  end
end
