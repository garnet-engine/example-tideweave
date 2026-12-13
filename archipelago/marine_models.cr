require "./landscape"

module Garnet::Examples::Tideweave::Archipelago
  # The nose points along local -Z. Each body is one metre long in bind
  # space. A vertex follows the two nearest vertebrae, including the fins.
  # Poses share their vertex streams across the entire school.
  class MarineModel
    alias Mat = Garnet::Math::Mat4
    alias Q = Garnet::Math::Quaternion
    BONES =        8
    POSES =       40
    private TAIL  = 0x142f43
    private GOLD  = 0xffbd32
    private WHITE = 0xf1faf6
    private INK   = 0x081827

    @vertices = [] of Float32
    @normals = [] of Float32
    @colors = [] of Float32
    @indices = [] of UInt32
    @joints = [] of UInt32
    @weights = [] of Float32
    @poses = [] of S::Drawables3D

    def initialize(@shark : Bool)
      body
      fins
      details
      mesh = G::Mesh3D.new(G::Stream(Float32).new(@vertices), G::Stream(UInt32).new(@indices),
        normals: G::Stream(Float32).new(@normals), colors: G::Stream(Float32).new(@colors))
      binding = G::SkinBinding3D.new(@joints, @weights)
      gloss = G::PhysicalMaterial3D.new(metallic: @shark ? 0.02 : 0.22, roughness: @shark ? 0.48 : 0.27)
      material = G::Material3D.new(physical: gloss, casts_shadow: false)
      POSES.times do |frame|
        skin = G::SkinPose3D.adopt(binding, spine((2 * ::Math::PI * frame / POSES).to_f32))
        draw = G::Draw3D.new(mesh, material: material, skin: skin)
        @poses << S::Drawables3D.new([draw])
      end
    end

    def pose(cycle : Float32) : S::Drawables3D
      @poses[(cycle * POSES).to_i % POSES]
    end

    # Travelling curvature, with most of the lateral stroke in the narrow
    # caudal peduncle. Compose local rotations so the tail cannot stretch.
    private def spine(phase)
      chain = Mat.identity
      Array(Mat).new(BONES) do |i|
        amount = {0.016, 0.012, 0.015, 0.034, 0.088, 0.17, 0.29, 0.21}[i]
        yaw = amount * ::Math.sin(phase - i * 0.79)
        pivot = V.new(0, 0, i.to_f32 / (BONES - 1) - 0.5)
        chain = chain * Mat.translation(pivot) * Q.euler(yaw: yaw).matrix * Mat.translation(pivot * -1_f32)
      end
    end

    private def vertex(p, n, rgb)
      first = (@vertices.size // 3).to_u32
      @vertices << p.x << p.y << p.z
      @normals << n.x << n.y << n.z
      color = Garnet::Color.srgb(((rgb >> 16) & 255) / 255_f32, ((rgb >> 8) & 255) / 255_f32, (rgb & 255) / 255_f32)
      @colors << color.red << color.green << color.blue << 1_f32
      along = ((p.z + 0.5_f32) * (BONES - 1)).clamp(0_f32, (BONES - 1).to_f32)
      joint = {along.to_i, BONES - 2}.min
      t = along - joint
      @joints << joint.to_u32 << (joint + 1).to_u32 << 0_u32 << 0_u32
      @weights << (1_f32 - t) << t << 0_f32 << 0_f32
      first
    end

    private def gradient(height)
      if @shark
        return 0x234054 if height > 0.66
        return 0x456374 if height > 0.25
        return 0x7095a2 if height > -0.24
        return 0xe5ece1
      end
      return 0x007b9c if height > 0.64
      return 0x28cfd0 if height > 0.16
      return 0xffdc67 if height > -0.05
      WHITE
    end

    private def body
      # Station, half beam, and vertical radius. Lower the shark's snout
      # and taper to a slender tail before the fork.
      sections = [
        {-0.5, 0.002, 0.002}, {-0.478, 0.032, 0.017}, {-0.425, 0.056, 0.040},
        {-0.34, 0.078, 0.069}, {-0.22, 0.089, 0.088}, {-0.09, 0.084, 0.091},
        {0.05, 0.070, 0.076}, {0.18, 0.047, 0.051}, {0.28, 0.025, 0.032},
        {0.346, 0.014, 0.022}, {0.378, 0.004, 0.005},
      ]
      sides = @shark ? 16 : 12
      sections.each_with_index do |(z, beam, height), j|
        before = sections[{0, j - 1}.max]
        after = sections[{sections.size - 1, j + 1}.min]
        slope = (before[2] - after[2]) / (after[0] - before[0])
        sides.times do |i|
          phi = i * 2 * ::Math::PI / sides
          x = ::Math.cos(phi)
          y = ::Math.sin(phi)
          rise = @shark ? 1_f32 : 1.38_f32
          p = V.new(beam * x, height * y * rise - (z < -0.42 ? 0.009 : 0), z)
          k = vertex(p, V.new(x, y / rise, slope).normalized, gradient(y))
          next if j.zero?
          left = k - sides.to_u32
          right = i + 1 == sides ? left - (sides - 1).to_u32 : left + 1
          @indices << left << right << k << k << right << (right + sides.to_u32)
        end
      end
    end

    private def face(a, b, c, color, tip = nil)
      normal = (b - a).cross(c - a).normalized
      @indices << vertex(a, normal, color) << vertex(b, normal, color) << vertex(c, normal, tip || color)
    end

    private def fins
      dark = @shark ? TAIL : 0x139db2
      tip = @shark ? INK : GOLD
      fin = @shark ? 0x416475 : GOLD
      # Swept dorsal with a black cap and a second small dorsal aft.
      base = V.new(0, 0.069, -0.151)
      heel = V.new(0, 0.064, 0.065)
      peak = V.new(0, @shark ? 0.246 : 0.165, 0.015)
      elbow = V.new(0, 0.144, 0.013)
      face(base, heel, elbow, dark)
      face(base, elbow, peak, dark, tip)
      face(V.new(0, 0.035, 0.213), V.new(0, 0.019, 0.312), V.new(0, 0.074, 0.286), dark, tip)
      # Asymmetric caudal lobes on the shark, yellow fork on the shoal.
      fork = V.new(0, 0.009, 0.405)
      top = V.new(0, @shark ? 0.18 : 0.14, 0.50)
      point = V.new(0, -0.115, @shark ? 0.416 : 0.50)
      face(V.new(0, 0.022, 0.32), fork, top, fin, tip)
      face(V.new(0, -0.022, 0.32), point, fork, fin)
      face(V.new(0, 0.022, 0.32), V.new(0, -0.022, 0.32), fork, fin)
      {-1, 1}.each do |side|
        wing = V.new(side * (@shark ? 0.263 : 0.175), -0.038, -0.003)
        nose = V.new(side * 0.061, -0.008, -0.276)
        heel = V.new(side * 0.064, -0.033, -0.089)
        face(nose, heel, wing, fin, tip)
        face(V.new(side * 0.036, -0.045, 0.069), V.new(side * 0.039, -0.028, 0.15),
          V.new(side * 0.106, -0.082, 0.191), fin, tip)
      end
    end

    private def details
      {-1, 1}.each do |side|
        eye = V.new(side * 0.067, 0.013, -0.395)
        8.times do |i|
          p = i * ::Math::PI / 4
          r = @shark ? 0.009 : 0.023
          a = V.new(0, r * ::Math.cos(p), r * ::Math.sin(p))
          b = V.new(0, r * ::Math.cos(p + ::Math::PI / 4), r * ::Math.sin(p + ::Math::PI / 4))
          face(eye, eye + a, eye + b, INK)
        end
        next unless @shark
        5.times do |i|
          z = -0.32 + i * 0.014
          x = side * (0.082 + i * 0.0015)
          face(V.new(x, 0.028, z), V.new(x, -0.028, z + 0.008), V.new(x, 0.002, z + 0.010), TAIL)
        end
      end
    end
  end
end
