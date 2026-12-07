require "garnet-graphics"
require "garnet-math"
require "./shaders_gen/ocean_swe"

module Garnet::Examples::Tideweave
  module Ocean
    # GPU Compute 2D Shallow-Water Equations + Refracted Photon-Splatted Caustics
    # solver running on Metal, Vulkan, Direct3D 12, and OpenGL 4.3+.
    #
    # Writes packed `(h, nx, nz, foam)` and refracted caustics directly into
    # GPU-resident `StorageImage` textures exposed zero-copy via `#to_texture`
    # to `ocean_water.slang` (`oceanWaterVertex` + `oceanWaterFragment`).
    class GpuSweSolver
      alias G = Garnet::Graphics
      alias M = Garnet::Math
      alias S = Shaders::OceanSwe

      WG = {8, 8, 1}

      SHIFT_SHADER    = G::ComputeShader.new(S::SWE_SHIFT, workgroup_size: WG)
      IMPULSE_SHADER  = G::ComputeShader.new(S::SWE_IMPULSE_AND_FOAM, workgroup_size: WG)
      MOMENTUM_SHADER = G::ComputeShader.new(S::SWE_MOMENTUM, workgroup_size: WG)
      HEIGHT_SHADER   = G::ComputeShader.new(S::SWE_HEIGHT_AND_PACK, workgroup_size: WG)
      C_CLEAR_SHADER  = G::ComputeShader.new(S::SWE_CAUSTICS_CLEAR, workgroup_size: WG)
      C_SCAT_SHADER   = G::ComputeShader.new(S::SWE_CAUSTICS_SCATTER, workgroup_size: WG)
      C_BLUR_SHADER   = G::ComputeShader.new(S::SWE_CAUSTICS_BLUR, workgroup_size: WG)

      MAX_IMPULSES   = 64
      IMPULSE_STRIDE = 32 # 2 x float4
      STATE_STRIDE   = 16 # float4(h, ux, uz, foam)
      BATHY_STRIDE   =  8 # float2(depth, obstacle)

      getter grid_n : Int32
      getter caustic_n : Int32
      getter world_size : Float32
      getter origin_x : Float32
      getter origin_z : Float32
      getter surface_texture : G::Texture
      getter caustics_texture : G::Texture?

      @state_a : G::StorageBuffer
      @state_b : G::StorageBuffer
      @bathy_buf : G::StorageBuffer
      @caustic_bins : G::StorageBuffer
      @surface_image : G::StorageImage
      @caustics_image : G::StorageImage?
      @pending_shift_x : Int32 = 0
      @pending_shift_z : Int32 = 0
      @impulse_bytes : Bytes
      @boat_inv_matrix : M::Mat4? = nil
      @boat_hull_dims : StaticArray(Float32, 4) = StaticArray[3.65_f32, 0.62_f32, -0.32_f32, 0.0_f32]
      @boat_vel : M::Vec3 = M::Vec3.new

      def initialize(@grid_n : Int32 = 192, @world_size : Float32 = 30.0_f32, @caustic_n : Int32 = 128,
                     center_x : Float32 = 0.0_f32, center_z : Float32 = 24.0_f32)
        @grid_n = @grid_n.clamp(32, 256)
        @caustic_n = @caustic_n > 0 ? @caustic_n.clamp(32, 256) : 0
        @world_size = {@world_size, 4.0_f32}.max
        @origin_x = snap_origin(center_x - @world_size * 0.5_f32)
        @origin_z = snap_origin(center_z - @world_size * 0.5_f32)

        total = @grid_n * @grid_n
        @state_a = G::StorageBuffer.empty(total, STATE_STRIDE, writable: true)
        @state_b = G::StorageBuffer.empty(total, STATE_STRIDE, writable: true)
        @bathy_buf = default_bathy_buffer(total)

        c_total = {@caustic_n * @caustic_n, 1}.max
        @caustic_bins = G::StorageBuffer.empty(c_total, 4, writable: true)

        @surface_image = G::StorageImage.new(@grid_n, @grid_n, G::ColorFormat::RGBA16F)
        @surface_texture = @surface_image.to_texture

        if @caustic_n > 0
          img = G::StorageImage.new(@caustic_n, @caustic_n, G::ColorFormat::RGBA16F)
          @caustics_image = img
          @caustics_texture = img.to_texture
        else
          @caustics_image = nil
          @caustics_texture = nil
        end

        @impulse_bytes = Bytes.new(MAX_IMPULSES * IMPULSE_STRIDE)
      end

      def cell_size : Float32
        @world_size / @grid_n.to_f32
      end

      def clear : Nil
        total = @grid_n * @grid_n
        @state_a = G::StorageBuffer.empty(total, STATE_STRIDE, writable: true)
        @state_b = G::StorageBuffer.empty(total, STATE_STRIDE, writable: true)
        @pending_shift_x = 0
        @pending_shift_z = 0
      end

      # Records whole-cell toroidal scrolling; applied on GPU before the next SWE step.
      def recenter(target_x : Float32, target_z : Float32) : Bool
        desired_ox = snap_origin(target_x - @world_size * 0.5_f32)
        desired_oz = snap_origin(target_z - @world_size * 0.5_f32)
        dx_cells = ((desired_ox - @origin_x) / cell_size).round.to_i
        dz_cells = ((desired_oz - @origin_z) / cell_size).round.to_i
        return false if dx_cells == 0 && dz_cells == 0

        @origin_x = desired_ox
        @origin_z = desired_oz
        @pending_shift_x += dx_cells
        @pending_shift_z += dz_cells
        true
      end

      # Rebuilds the GPU bathymetry buffer (`float2(seabedDepth, obstacle)`) on window snap.
      def update_bathymetry(water_y : Float32, & : Float32, Float32 -> Float32?) : Nil
        n = @grid_n
        cs = cell_size
        bytes = Bytes.new(n * n * BATHY_STRIDE)
        n.times do |grid_z|
          wz = @origin_z + (grid_z.to_f32 + 0.5_f32) * cs
          row = grid_z * n
          n.times do |grid_x|
            wx = @origin_x + (grid_x.to_f32 + 0.5_f32) * cs
            depth = 2.0_f32
            obstacle = 0.0_f32
            if ty = yield wx, wz
              d = water_y - ty
              if d <= -0.05_f32
                depth = 0.25_f32
                obstacle = 1.0_f32
              else
                depth = d.clamp(0.30_f32, 4.5_f32)
              end
            end
            off = (row + grid_x) * BATHY_STRIDE
            IO::ByteFormat::LittleEndian.encode(depth, bytes[off, 4])
            IO::ByteFormat::LittleEndian.encode(obstacle, bytes[off + 4, 4])
          end
        end
        @bathy_buf = G::StorageBuffer.new(bytes, stride: BATHY_STRIDE, writable: false)
      end

      # Dispatches GPU compute passes for toroidal shift, impulses + foam advection,
      # CFL-safe SWE momentum/height substeps (+ direct surface pack), and optional
      # atomic Snell-law photon caustics.
      def step(
        renderer : G::DrawingRenderer,
        dt : Float32,
        impulses : Indexable(WaterImpulse),
        reabsorbs : Indexable(Tuple(Float32, Float32, Float32)),
        sun_dir : M::Vec3,
        *,
        caustics : Bool = true,
        boat_inv : M::Mat4? = nil,
        boat_hull : StaticArray(Float32, 4) = StaticArray[3.65_f32, 0.62_f32, -0.32_f32, 0.0_f32],
        boat_vel : M::Vec3 = M::Vec3.new,
      ) : Nil
        dt = dt.clamp(0.001_f32, 0.05_f32)
        @boat_inv_matrix = boat_inv
        @boat_hull_dims = boat_hull
        @boat_vel = boat_vel
        groups = G::ComputePass.groups_for(@grid_n, 8)

        dispatch_pending_shift(renderer, groups, dt, sun_dir)
        imp_count = pack_impulses(impulses, reabsorbs)
        dispatch_impulse_and_foam(renderer, groups, dt, imp_count, sun_dir)
        dispatch_swe_substeps(renderer, groups, dt, sun_dir)
        dispatch_caustics(renderer, groups, dt, sun_dir) if caustics && @caustic_n > 0 && @caustics_image
      end

      private def dispatch_pending_shift(renderer : G::DrawingRenderer, groups : Int32, dt : Float32, sun_dir : M::Vec3) : Nil
        return if @pending_shift_x == 0 && @pending_shift_z == 0
        if @pending_shift_x.abs >= @grid_n || @pending_shift_z.abs >= @grid_n
          clear
          return
        end
        params = build_params(0_u32, 0_u32, dt, 0.0_f32, @pending_shift_x.to_f32, @pending_shift_z.to_f32, sun_dir)
        renderer.dispatch_compute(G::ComputePass.new(
          SHIFT_SHADER, groups, groups, 1,
          [
            G::ComputeBinding.new(0, params.bytes),
            G::ComputeBinding.new(1, @state_a),
            G::ComputeBinding.new(2, @state_b),
          ],
          label: "ocean.swe.shift",
        ))
        swap_state
        @pending_shift_x = 0
        @pending_shift_z = 0
      end

      private def dispatch_impulse_and_foam(renderer : G::DrawingRenderer, groups : Int32, dt : Float32,
                                            imp_count : Int32, sun_dir : M::Vec3) : Nil
        params = build_params(imp_count.to_u32, 0_u32, dt, 0.0_f32, 0.0_f32, 0.0_f32, sun_dir)
        slice_len = {imp_count, 1}.max * IMPULSE_STRIDE
        renderer.dispatch_compute(G::ComputePass.new(
          IMPULSE_SHADER, groups, groups, 1,
          [
            G::ComputeBinding.new(0, params.bytes),
            G::ComputeBinding.new(1, @state_a),
            G::ComputeBinding.new(2, @state_b),
            G::ComputeBinding.new(3, @bathy_buf),
            G::ComputeBinding.new(4, @impulse_bytes[0, slice_len]),
          ],
          label: "ocean.swe.impulse_foam",
        ))
        swap_state
      end

      private def dispatch_swe_substeps(renderer : G::DrawingRenderer, groups : Int32, dt : Float32, sun_dir : M::Vec3) : Nil
        c_max = ::Math.sqrt(11.5 * 3.0).to_f32
        max_dt_sub = (0.34_f32 * cell_size / c_max).clamp(0.0025_f32, 0.012_f32)
        n_sub = ((dt / max_dt_sub).to_i + 1).clamp(1, 8)
        dt_sub = dt / n_sub.to_f32

        n_sub.times do |sub_idx|
          flags = (sub_idx == n_sub - 1) ? 1_u32 : 0_u32
          params = build_params(0_u32, flags, dt, dt_sub, 0.0_f32, 0.0_f32, sun_dir)

          renderer.dispatch_compute(G::ComputePass.new(
            MOMENTUM_SHADER, groups, groups, 1,
            [
              G::ComputeBinding.new(0, params.bytes),
              G::ComputeBinding.new(1, @state_a),
              G::ComputeBinding.new(2, @state_b),
              G::ComputeBinding.new(3, @bathy_buf),
            ],
            label: "ocean.swe.momentum",
          ))
          swap_state

          renderer.dispatch_compute(G::ComputePass.new(
            HEIGHT_SHADER, groups, groups, 1,
            [
              G::ComputeBinding.new(0, params.bytes),
              G::ComputeBinding.new(1, @state_a),
              G::ComputeBinding.new(2, @state_b),
              G::ComputeBinding.new(3, @bathy_buf),
              G::ComputeBinding.new(5, @surface_image),
            ],
            label: "ocean.swe.height",
          ))
          swap_state
        end
      end

      private def dispatch_caustics(renderer : G::DrawingRenderer, swe_groups : Int32, dt : Float32, sun_dir : M::Vec3) : Nil
        img = @caustics_image || return
        c_groups = G::ComputePass.groups_for(@caustic_n, 8)
        params = build_params(0_u32, 0_u32, dt, 0.0_f32, 0.0_f32, 0.0_f32, sun_dir)

        renderer.dispatch_compute(G::ComputePass.new(
          C_CLEAR_SHADER, c_groups, c_groups, 1,
          [
            G::ComputeBinding.new(0, params.bytes),
            G::ComputeBinding.new(6, @caustic_bins),
          ],
          label: "ocean.caustics.clear",
        ))
        renderer.dispatch_compute(G::ComputePass.new(
          C_SCAT_SHADER, swe_groups, swe_groups, 1,
          [
            G::ComputeBinding.new(0, params.bytes),
            G::ComputeBinding.new(1, @state_a),
            G::ComputeBinding.new(3, @bathy_buf),
            G::ComputeBinding.new(6, @caustic_bins),
          ],
          label: "ocean.caustics.scatter",
        ))
        renderer.dispatch_compute(G::ComputePass.new(
          C_BLUR_SHADER, c_groups, c_groups, 1,
          [
            G::ComputeBinding.new(0, params.bytes),
            G::ComputeBinding.new(5, img),
            G::ComputeBinding.new(6, @caustic_bins),
          ],
          label: "ocean.caustics.blur",
        ))
      end

      private def pack_impulses(impulses : Indexable(WaterImpulse),
                                reabsorbs : Indexable(Tuple(Float32, Float32, Float32))) : Int32
        count = 0
        impulses.each do |imp|
          break if count >= MAX_IMPULSES
          write_impulse(count, imp.x, imp.z, imp.radius, imp.strength, imp.vx, imp.vy, imp.vz, 0.0_f32)
          count += 1
        end
        reabsorbs.each do |drop|
          break if count >= MAX_IMPULSES
          write_impulse(count, drop[0], drop[1], cell_size * 1.4_f32, 1.0_f32, 0.0_f32, drop[2], 0.0_f32, 1.0_f32)
          count += 1
        end
        write_impulse(0, 0.0_f32, 0.0_f32, 0.5_f32, 0.0_f32, 0.0_f32, 0.0_f32, 0.0_f32, 0.0_f32) if count == 0
        count
      end

      private def write_impulse(index : Int32, x : Float32, z : Float32, radius : Float32, strength : Float32,
                                vx : Float32, vy : Float32, vz : Float32, mode : Float32) : Nil
        off = index * IMPULSE_STRIDE
        IO::ByteFormat::LittleEndian.encode(x, @impulse_bytes[off, 4])
        IO::ByteFormat::LittleEndian.encode(z, @impulse_bytes[off + 4, 4])
        IO::ByteFormat::LittleEndian.encode(radius, @impulse_bytes[off + 8, 4])
        IO::ByteFormat::LittleEndian.encode(strength, @impulse_bytes[off + 12, 4])
        IO::ByteFormat::LittleEndian.encode(vx, @impulse_bytes[off + 16, 4])
        IO::ByteFormat::LittleEndian.encode(vy, @impulse_bytes[off + 20, 4])
        IO::ByteFormat::LittleEndian.encode(vz, @impulse_bytes[off + 24, 4])
        IO::ByteFormat::LittleEndian.encode(mode, @impulse_bytes[off + 28, 4])
      end

      private def build_params(imp_count : UInt32, flags : UInt32, dt : Float32, dt_sub : Float32,
                               shift_dx : Float32, shift_dz : Float32, sun_dir : M::Vec3) : S::SweParams
        params = S::SweParams.new
        params.grid = StaticArray[@grid_n.to_u32, @caustic_n.to_u32, imp_count, flags]
        params.window = StaticArray[@origin_x, @origin_z, @world_size, dt]
        params.step_params = StaticArray[dt_sub, shift_dx, shift_dz, 0.0_f32]
        params.sun_dir = StaticArray[sun_dir.x, sun_dir.y, sun_dir.z, 0.0_f32]
        if inv = @boat_inv_matrix
          params.boat_inv_row0 = StaticArray[inv[0, 0], inv[0, 1], inv[0, 2], inv[0, 3]]
          params.boat_inv_row1 = StaticArray[inv[1, 0], inv[1, 1], inv[1, 2], inv[1, 3]]
          params.boat_inv_row2 = StaticArray[inv[2, 0], inv[2, 1], inv[2, 2], inv[2, 3]]
          params.boat_hull = @boat_hull_dims
          params.boat_vel = StaticArray[@boat_vel.x, @boat_vel.y, @boat_vel.z, 0.0_f32]
        else
          params.boat_inv_row0 = StaticArray[1.0_f32, 0.0_f32, 0.0_f32, 0.0_f32]
          params.boat_inv_row1 = StaticArray[0.0_f32, 1.0_f32, 0.0_f32, 0.0_f32]
          params.boat_inv_row2 = StaticArray[0.0_f32, 0.0_f32, 1.0_f32, 0.0_f32]
          params.boat_hull = StaticArray[3.65_f32, 0.62_f32, -0.32_f32, 0.0_f32]
          params.boat_vel = StaticArray[0.0_f32, 0.0_f32, 0.0_f32, 0.0_f32]
        end
        params
      end

      private def swap_state : Nil
        tmp = @state_a
        @state_a = @state_b
        @state_b = tmp
      end

      private def snap_origin(val : Float32) : Float32
        cs = cell_size
        (val / cs).floor * cs
      end

      private def default_bathy_buffer(total : Int32) : G::StorageBuffer
        bytes = Bytes.new(total * BATHY_STRIDE)
        total.times do |idx|
          off = idx * BATHY_STRIDE
          IO::ByteFormat::LittleEndian.encode(2.0_f32, bytes[off, 4])
          IO::ByteFormat::LittleEndian.encode(0.0_f32, bytes[off + 4, 4])
        end
        G::StorageBuffer.new(bytes, stride: BATHY_STRIDE, writable: false)
      end
    end
  end
end
