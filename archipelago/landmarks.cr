require "./landscape"
require "garnet-building"

module Garnet::Examples::Tideweave::Archipelago
  struct Landmark < Garnet::Component
    getter kind : Symbol

    def initialize(@kind : Symbol)
    end
  end

  # Anchored at the authored horizontal position. Retain the original yaw
  # so a new wave slope never accumulates the previous frame's rotation.
  struct FloatOnWater < Garnet::Component
    getter radius : Float32
    getter lift : Float32
    getter heading : Garnet::Math::Quaternion

    def initialize(@radius : Float32, @lift : Float32 = 0_f32, @heading = Garnet::Math::Quaternion.new)
    end
  end

  # The parts of a tunnel or tree which can hide Koa from the camera.
  struct Canopy < Garnet::Component
    getter radius : Float32
    getter reach : Float32

    def initialize(@radius : Float32, @reach : Float32)
    end
  end

  # Separate material batches, in metres. Garnet's architectural primitives
  # have a splat stream for the building shader. Here a whole batch uses a
  # single surface and we can omit that stream.
  private class Sculpture
    alias B = Garnet::Building
    X   = V.new(1, 0, 0)
    Y   = V.new(0, 1, 0)
    Z   = V.new(0, 0, 1)
    INK = B::SplatWeights.new
    @parts = {} of Symbol => B::MeshBuilder

    private def batch(material : Symbol)
      @parts[material] ||= B::MeshBuilder.new
    end

    def draws(&material : Symbol -> G::Material3D) : S::Drawables3D
      draws = @parts.map do |surface, part|
        mesh = G::Mesh3D.new(G::Stream(Float32).new(part.positions), G::Stream(UInt32).new(part.indices),
          uvs: G::Stream(Float32).new(part.uvs), normals: G::Stream(Float32).new(part.normals))
        G::Draw3D.new(mesh, material: material.call(surface))
      end
      S::Drawables3D.new(draws)
    end

    def box(material, x, y, z, width, height, depth, *, across = X, up = Y, front = Z)
      batch(material).add_oriented_box(V.new(x, y, z), across, up, front, width.to_f32, height.to_f32, depth.to_f32,
        INK, uv_scale: 0.47_f32)
    end

    def beam(material, start, finish, width)
      batch(material).add_strut(start, finish, width.to_f32, INK)
    end

    def pole(material, x, z, low, high, foot, tip, sides = 10)
      batch(material).add_piling(x.to_f32, z.to_f32, low.to_f32, high.to_f32, foot.to_f32, tip.to_f32, INK, INK, sides: sides)
    end

    def stone(material, center, rx, ry, rz, seed)
      batch(material).add_boulder(center, rx.to_f32, ry.to_f32, rz.to_f32, INK, INK, seed.to_u64 + 1)
    end

    def face(material, a, b, c, d)
      batch(material).add_quad(a, b, c, d, {0_f32, 0_f32}, {1_f32, 0_f32}, {1_f32, 1_f32}, {0_f32, 1_f32}, INK, INK, INK, INK)
    end

    def triangle(material, a, b, c)
      batch(material).add_tri(a, b, c, {0_f32, 0_f32}, {1_f32, 0_f32}, {0.5_f32, 1_f32}, INK, INK, INK)
    end

    private def ray(angle)
      V.new(::Math.cos(angle), ::Math.sin(angle), 0)
    end

    # Rope rails dip between lashings. The central opening leads onto the
    # wider landing used by the marsh's basket weavers.
    def boardwalk
      160.times do |i|
        x = (i - 79.5) * 0.35
        box(i % 7 == 0 ? :post : :bamboo, x, -0.08, 0, 0.337, 0.16, x.abs < 4 ? 7.6 : 3.6)
      end
      {-1, 1}.each do |side|
        z = side * 1.6
        box(:post, 0, -0.25, z, 56, 0.22, 0.24)
        (-7..7).each do |post_index|
          x = post_index * 4
          next if post_index.zero?
          top = post_index.abs.odd? ? 1.25 : 1.05
          pole(:post, x, z, -4, top, 0.18, 0.13)
          pole(:cord, x, z, 0.79, 1.01, 0.165, 0.165)
          if post_index.abs % 3 == 1
            pole(:amber, x, z, top, top + 0.53, 0.24, 0.21)
            pole(:vermilion, x, z, top + 0.53, top + 0.73, 0.32, 0.04)
          end
          next if post_index == -1 || post_index == 7
          mid = V.new(x + 2, 0.59, z)
          beam(:cord, V.new(x, 0.9, z), mid, 0.064)
          beam(:cord, mid, V.new(x + 4, 0.9, z), 0.064)
          beam(:post, V.new(x, -1.65, z), V.new(x + 2, -0.3, z), 0.14)
        end
      end
    end

    private def radial(angle)
      V.new(::Math.cos(angle), 0, ::Math.sin(angle))
    end

    # Low palms rise straight from the silt. Each feathered leaf has
    # a bowed midrib and two rows of tapering, folded blades.
    def nipa
      9.times do |i|
        forward = radial(i * 2.4)
        across = forward.cross(Y)
        length = (1.55 + (i % 4) * 0.47).to_f32
        lift = 3.63_f32 - length * 0.5_f32
        a = V.new(0, -0.73, 0)
        surface = i % 3 == 0 ? :shoot : :leaf
        10.times do |k|
          t = (k + 1) * 0.1_f32
          b = forward * (length * t * t) + Y * (lift * t * (2.65_f32 - 1.65_f32 * t))
          beam(:shoot, a, b, 0.047)
          if k > 1
            width = 0.69_f32 * ::Math.sin((k - 1) * 0.32_f32)
            {-1, 1}.each do |side|
              tip = b + forward * 0.51_f32 + across * (width * side) - Y * 0.29_f32
              edge = (a + b) * 0.5_f32 + across * (width * 0.53_f32 * side) + forward * 0.16_f32
              triangle(surface, a, edge, tip)
              triangle(surface, b, tip, edge)
            end
          end
          a = b
        end
      end
    end

    def lotus
      6.times do |i|
        center = i == 0 ? V.new : radial(i * 2.4) * (0.64 + i * 0.146)
        size = 0.43_f32 + 0.076_f32 * (i % 4)
        # Leave a cleft in each fluted lily pad.
        13.times do |j|
          a = center + radial(i + j * 0.44) * size + Y * 0.065_f32
          b = center + radial(i + (j + 1) * 0.44) * size + Y * 0.065_f32
          triangle(i.odd? ? :leaf : :shoot, center, b, a)
        end
        next unless i % 3 == 0
        beam(:leaf, center, center + Y * 0.26_f32, 0.05)
        bloom = center + Y * 0.22_f32
        12.times do |k|
          dir = radial(k * ::Math::PI / 6)
          side = dir.cross(Y) * 0.11_f32
          heart = bloom + dir * 0.17_f32 + Y * 0.13_f32
          tip = bloom + dir * (k.even? ? 0.21_f32 : 0.38_f32) + Y * (k.even? ? 0.47_f32 : 0.27_f32)
          face(k.even? ? :ivory : :petal, bloom, heart + side, tip, heart - side)
        end
        stone(:lemon, bloom + Y * 0.23_f32, 0.13, 0.15, 0.13, 54)
      end
    end

    def grotto_roof
      # Basalt vault and root-bound lintel independently cut away on entry.
      8.times do |row|
        z = 11 - row * 3.4
        7.times do |col|
          x = (col - 3) * 3.5
          stone(:basalt, V.new(x, 7.4 + row * 0.57 + (col % 2), z), 3.7, 3.1 + row * 0.45, 3.3, row * 7 + col)
        end
      end
      15.times do |i|
        angle = i * ::Math::PI / 14
        p = V.new(0, 0.1, 13) + ray(angle) * 7.9_f32
        stone(i.even? ? :basalt : :lichen, p, 2.1, 2.3, 2.8, 167 + i)
        next unless i.odd?
        len = 1.4 + (i % 3) * 0.56
        beam(:bark, p + V.new(0, 1, 1.8), p + V.new(-0.7, -len, 2.1), 0.18)
        beam(:bark, p + V.new(-0.7, -len, 2.1), p + V.new(-0.4, -len - 0.65, 1.7), 0.09)
      end
    end

    def volcanic_wall
      8.times do |row|
        x = (row - 3.5) * 3
        high = 7.5 + ((row * 11 + 1) % 4)
        pole(row.even? ? :basalt : :lichen, x, 0, -2, high, 2.25, 1.54, 6)
        stone(:basalt, V.new(x, 0.4, 0.85), 2.3, 2.0, 1.8, row)
        stone(:lichen, V.new(x, high - 0.4, 0), 2.05, 1.7, 1.92, row + 44)
      end
    end

    def tide_glass
      7.times do |i|
        a = i * 2.4
        radius = i == 0 ? 0.56 : 0.29
        height = i == 0 ? 3.85 : 1.27 + i * 0.19
        base = V.new(::Math.cos(a), 0, ::Math.sin(a)) * (i == 0 ? 0_f32 : 0.91_f32)
        lean = base * 0.5_f32
        crown = base + lean + V.new(0, height, 0)
        rim = Array.new(6) { |j| V.new(::Math.cos(j * ::Math::PI / 3) * radius, 0, ::Math.sin(j * ::Math::PI / 3) * radius) }
        6.times do |j|
          lo, hi = rim[j], rim[(j + 1) % 6]
          face(j.even? ? :lagoon : :glass, base + lo, crown + lo, crown + hi, base + hi)
          triangle(j.even? ? :foam : :glass, crown + hi, crown + lo, crown + V.new(0, radius * 1.7, 0))
        end
        stone(:basalt, base, 0.57, 0.63, 0.57, 171 + i)
      end
    end

    # Lashed bamboo float, painted dayboard and a warm lantern. The
    # pennants lie along the prevailing wind and can be seen from astern.
    def channel_light
      7.times do |i|
        z = (i - 3) * 0.28
        beam(:bamboo, V.new(-1.28, 0.11, z), V.new(1.28, 0.11, z), 0.26)
      end
      {-1, 1}.each do |side|
        box(:cord, side * 0.86, 0.13, 0, 0.16, 0.34, 2.02)
        beam(:post, V.new(0, 0.21, 0.91 * side), V.new(0, 1.47, 0), 0.13)
      end
      pole(:post, 0, 0, -0.75, 4.13, 0.18, 0.09)
      pole(:ivory, 0, 0, 1.52, 2.48, 0.38, 0.35)
      pole(:vermilion, 0, 0, 1.82, 2.19, 0.4, 0.37)
      pole(:amber, 0, 0, 2.55, 3.32, 0.34, 0.32)
      pole(:vermilion, 0, 0, 3.34, 3.65, 0.56, 0.16)
      face(:vermilion, V.new(0, 3.59, 0), V.new(0.86, 3.54, 0.44),
        V.new(1.0, 4.13, 0.51), V.new(0, 4.3, 0))
      triangle(:ivory, V.new(0.86, 3.54, 0.44), V.new(1.84, 3.91, 0.64), V.new(1.0, 4.13, 0.51))
    end

    # Quayside dressed stone, ceramic edging, a bronze ladder and a
    # projecting corbel at the joint. +Z faces out toward the boats.
    def promenade
      box(:paving, 0, -2.55, 0, 9.0, 4.81, 4.18)
      box(:blue, 0, -0.46, 2.1, 9.0, 0.19, 0.08)
      box(:lime, -4.1, -1.24, 2.09, 0.75, 2.09, 0.41)
      box(:lime, 0, -0.21, 2.11, 9.0, 0.21, 0.28)
      6.times do |i|
        x = (i - 2.5) * 1.5
        box(:lime, x, -0.073, 0, 1.49, 0.146, 4.4)
        box(:blue, x, 0.002, 0.78, 1.49, 0.012, 0.14)
        box(:paving, x, 0.012, 2.03, 1.49, 0.063, 0.33)
      end
      {-0.34, 0.34}.each do |x|
        pole(:brass, x, 2.4, -2.2, 0.37, 0.053, 0.053, 7)
        beam(:brass, V.new(x, 0.36, 2.4), V.new(x, 0, 1.91), 0.095)
      end
      6.times do |i|
        box(:post, 0, -0.18 - i * 0.34, 2.39, 0.69, 0.08, 0.11)
      end
    end

    def quay
      13.times do |row|
        z = row * 2 - 12
        box(:lime, 0, -2.75, z, 5.6, 5.12, 1.994)
        4.times do |i|
          box(:paving, (i - 1.5) * 1.4, -0.10, z, 1.385, 0.20, 1.98)
        end
        {-1, 1}.each do |side|
          x = side * 2.64
          box(:blue, x, 0.008, z, 0.11, 0.02, 1.99)
          next unless row.odd?
          pole(:post, x, z, -4, 0.6, 0.21, 0.18)
          pole(:brass, x, z, 0.42, 0.58, 0.23, 0.23)
          beam(:post, V.new(x - 0.33, 0.41, z), V.new(x + 0.33, 0.41, z), 0.11)
        end
      end
    end

    # Wind-eroded beds along the Solis ridge. The bedding planes tilt
    # together, while breaks in the stone follow different joints.
    def outcrop
      spur(V.new(-1.55, 0, -0.36), 1.86_f32, 5.8_f32, 1.3_f32)
      spur(V.new(0.67, 0, 0.41), 1.95_f32, 8.1_f32, 2.4_f32)
      spur(V.new(2.37, 0, -0.57), 1.26_f32, 3.9_f32, 0.8_f32)
      stone(:sandstone, V.new(-1, 0.23, 1.58), 1.27, 1.05, 0.85, 41)
      stone(:ochre, V.new(-2.7, 0.13, 1.67), 0.83, 0.52, 0.65, 33)
    end

    private def spur(origin, radius, height, phase)
      strata = [{-0.55, 1.2}, {0.33, 1.04}, {0.38, 0.92}, {0.42, 1.0}, {0.82, 0.85}, {0.96, 0.65}, {1.0, 0.42}]
      last = [] of V
      strata.each_with_index do |(rise, width), level|
        ring = Array.new(8) do |i|
          angle = phase + i * ::Math::PI / 4 + 0.15 * ::Math.sin(i * phase)
          dir = radial(angle) * (radius * width * (1 + 0.12 * ::Math.sin(7 * angle))).to_f32
          x = dir.x + origin.x + 0.56 * rise
          V.new(x, rise * height + x * 0.27 - dir.z * 0.12, origin.z + dir.z)
        end
        unless last.empty?
          tint = level == 2 || level == 5 ? :ochre : :sandstone
          8.times do |i|
            j = (i + 1) % 8
            face(tint, last[i], ring[i], ring[j], last[j])
          end
        end
        last = ring
      end
      1.upto(6) { |i| triangle(:sandstone, last[0], last[i + 1], last[i]) }
    end

    # A four metre section of the mule road. Extend below grade so the
    # retaining wall meets the hillside on the outside of each turn.
    def parapet
      box(:paving, 0, -0.66, 0, 3.99, 2.48, 0.51)
      4.times do |i|
        box(:lime, i - 1.5, 0.54, 0, 0.99, 0.46, 0.59)
        box(:ochre, i - 1.5, 0.79, 0, 0.98, 0.12, 0.64)
      end
      box(:lime, -1.65, 0.6, 0, 0.7, 0.96, 0.71)
      box(:blue, -1.65, 1.03, 0, 0.72, 0.12, 0.72)
      box(:lime, -1.65, 1.17, 0, 0.81, 0.16, 0.81)
    end

    # Limestone voussoirs around a true open span, with a projecting keystone.
    def arcade(bays : Int32)
      (0..bays).each do |i|
        x = (i - bays * 0.5) * 9.6
        box(:lime, x, 1.1, 0, 1.65, 7.4, 2.1)
        box(:paving, x, 0.26, 0, 2.12, 1.48, 2.56)
        box(:blue, x, 4.28, 0, 1.81, 0.26, 2.25)
        box(:paving, x, 4.65, 0, 2.18, 0.49, 2.51)
      end
      bays.times do |bay|
        x = (bay - (bays - 1) * 0.5) * 9.6
        15.times do |i|
          unit = ::Math::PI / 15
          low, high = ray(i * unit), ray((i + 1) * unit)
          near = V.new(x, 4.8, i == 7 ? 1.26 : 1.03)
          depth = V.new(0, 0, near.z * -2)
          inner = i == 7 ? 3.44_f32 : 3.77_f32
          a = near + low * inner
          b = near + high * inner
          c = near + high * 4.8_f32
          d = near + low * 4.8_f32
          shade = i == 7 ? :brick : i.odd? ? :lime : :paving
          face(shade, a, d, c, b)
          face(shade, a + depth, b + depth, c + depth, d + depth)
          face(shade, a, b, b + depth, a + depth)
          top_a = V.new(d.x, 9.65, 1.0)
          top_b = V.new(c.x, 9.65, 1.0)
          back = V.new(0, 0, -2.0)
          face(:lime, d, top_a, top_b, c)
          face(:lime, c + depth, top_b + back, top_a + back, d + depth)
        end
      end
      width = 9.6 * bays + 1.7
      box(:paving, 0, 9.68, 0, width, 0.32, 2.4)
      box(bays > 1 ? :lagoon : :roof, 0, 9.87, 0, width, 0.06, 1.65)
      {-1, 1}.each do |side|
        box(:lime, 0, 10, side, width, 0.58, 0.4)
        box(:brick, 0, 10.35, side, width + 0.22, 0.17, 0.53)
      end
      return if bays > 1
      {-2, 0, 2}.each do |x|
        y = x == 0 ? 6.1 : 5.6
        pole(:post, x, 0, y, 8.2, 0.07, 0.07)
        pole(:brass, x, 0, y - 0.87, y, 0.69, 0.29, 14)
        pole(:brick, x, 0, y - 1, y - 0.84, 0.77, 0.71, 14)
        stone(:brass, V.new(x, y - 1, 0), 0.18, 0.29, 0.18, x + 20)
      end
    end

    # Inlaid compass rose in a surround of cut limestone and blue glaze.
    def mosaic
      center = Y * 0.027_f32
      48.times do |i|
        angle = ::Math::PI / 24
        a = radial(i * angle)
        b = radial((i + 1) * angle)
        finish = (i % 6).zero? ? :brick : :blue
        triangle(:lime, center, center + b * 3.2_f32, center + a * 3.2_f32)
        face(finish, center + a * 3.2_f32, center + b * 3.2_f32, center + b * 3.49_f32, center + a * 3.49_f32)
        face(i.odd? ? :paving : :lime, center + a * 3.49_f32, center + b * 3.49_f32, center + b * 4.16_f32, center + a * 4.16_f32)
      end
      center += Y * 0.017_f32
      8.times do |i|
        angle = i * ::Math::PI / 4
        tip = center + radial(angle) * (i.even? ? 3.12_f32 : 2.26_f32)
        a = center + radial(angle - ::Math::PI / 8)
        b = center + radial(angle + ::Math::PI / 8)
        triangle(:blue, center, tip, a)
        triangle(i.even? ? :brass : :brick, center, b, tip)
      end
    end

    def cistern
      24.times do |i|
        a = i * ::Math::PI / 12
        along = V.new(::Math.cos(a), 0, ::Math.sin(a))
        normal = along.cross(Y)
        p = normal * 3.21_f32
        box(:lime, p.x, 0.16, p.z, 0.85, 1.14, 0.47, across: along, front: normal)
        box(i.even? ? :blue : :paving, p.x, 0.78, p.z, 0.87, 0.16, 0.58, across: along, front: normal)
        b = (i + 1) * ::Math::PI / 12
        triangle(:lagoon, V.new(0, 0.55, 0), V.new(-::Math.sin(b) * 3.2, 0.55, ::Math.cos(b) * 3.2), p + V.new(0, 0.55, 0))
      end
      pole(:paving, 0, 0, 0, 2.72, 0.62, 0.4)
      pole(:blue, 0, 0, 2.34, 2.75, 0.45, 1.66, 18)
      pole(:lagoon, 0, 0, 2.64, 2.76, 1.6, 0.02, 18)
      pole(:brass, 0, 0, 2.75, 3.54, 0.34, 0.1)
      8.times do |i|
        a = i * ::Math::PI / 4
        dir = V.new(::Math.cos(a), 0, ::Math.sin(a))
        last = dir * 1.6_f32 + Y * 2.74_f32
        5.times do |j|
          point = dir * (1.6_f32 + (j + 1) * 0.17_f32) + Y * (2.74_f32 - 0.09_f32 * (j + 1) ** 2)
          beam(:foam, last, point, 0.055)
          last = point
        end
      end
    end

    def stall
      {-1, 1}.each do |i|
        {-1, 1}.each { |j| pole(:post, i * 2.5, j * 1.45, -0.3, 3.04, 0.11, 0.09) }
        beam(:post, V.new(i * 2.5, 3, -1.5), V.new(i * 2.5, 3, 1.5), 0.18)
      end
      12.times do |i|
        x = (i - 5.5) * 0.5
        stripe = i.even? ? :coral : :canvas
        {-1, 1}.each do |side|
          face(stripe, V.new(x - 0.25, 3.73, 0), V.new(x + 0.25, 3.73, 0),
            V.new(x + 0.25, 2.92, side * 1.95), V.new(x - 0.25, 2.92, side * 1.95))
          triangle(stripe, V.new(x - 0.25, 2.92, side * 1.95), V.new(x + 0.25, 2.92, side * 1.95),
            V.new(x, 2.54, side * 1.95))
        end
      end
      box(:post, 0, 0.48, 0.87, 4.73, 0.98, 1.24)
      5.times do |i|
        x = (i - 2) * 0.92
        box(:bamboo, x, 1.01, 0.87, 0.86, 0.35, 1.15)
        9.times do |j|
          stone(i.even? ? :lemon : :orange, V.new(x + (j % 3 - 1) * 0.24, 1.22, 0.87 + (j // 3 - 1) * 0.29),
            0.145, 0.16, 0.14, i * 9 + j)
        end
      end
    end

    def windmill
      pole(:lime, 0, 0, -1.7, 10.6, 3.83, 2.66, 24)
      pole(:paving, 0, 0, -1.75, 0.64, 4.07, 3.96, 24)
      pole(:blue, 0, 0, 9.8, 10.14, 2.85, 2.86, 24)
      pole(:post, 0, 0, 10.54, 10.84, 3.08, 3.08, 24)
      pole(:roof, 0, 0, 10.84, 13.82, 3.37, 0.11, 24)
      pole(:brass, 0, 0, 13.68, 14.47, 0.19, 0.05)
      box(:post, 0, 1.47, 3.69, 1.75, 2.94, 0.32)
      box(:blue, 0, 1.44, 3.75, 1.49, 2.88, 0.3)
      box(:paving, 0, 3.03, 3.66, 2.1, 0.27, 0.79)
      6.times do |i|
        a = i * ::Math::PI / 3
        u = V.new(::Math.cos(a), 0, ::Math.sin(a))
        v = u.cross(Y)
        p = v * 3.28_f32
        box(:blue, p.x, 5.1, p.z, 0.86, 1.42, 0.3, across: u, front: v)
        box(:paving, p.x, 4.36, p.z, 1.26, 0.2, 0.56, across: u, front: v)
      end
      beam(:post, V.new(0, 8.72, 2.3), V.new(0, 8.72, 4.1), 0.38)
    end

    def sails
      8.times do |i|
        u = ray(i * ::Math::PI / 4)
        v = u.cross(Z)
        beam(:post, V.new, u * 7.56_f32, 0.13)
        beam(:cord, u * 7.56_f32, ray((i + 1) * ::Math::PI / 4) * 7.56_f32, 0.04)
        face(:canvas, u * 1.7_f32, u * 7.36_f32, u * 6.97_f32 + v * 1.96_f32 + Z * 0.27_f32,
          u * 2.25_f32 + v * 0.48_f32)
        beam(:brick, u * 6.81_f32, u * 6.44_f32 + v * 1.84_f32 + Z * 0.25_f32, 0.12)
      end
      stone(:brass, V.new, 0.58, 0.58, 0.46, 1)
    end

    def cord
      {-1, 1}.each do |side|
        pole(:post, side * 0.82, 0, -0.48, 2.66, 0.115, 0.08)
        pole(:cord, side * 0.82, 0, 2, 2.31, 0.13, 0.13)
      end
      beam(:post, V.new(-1.09, 2.16, 0), V.new(1.09, 2.16, 0), 0.12)
      7.times do |i|
        x = (i - 3) * 0.195
        length = (i - 3).abs * 0.14 + 0.55
        pole(i.odd? ? :cord : :vermilion, x, 0, length, 2.16, 0.026, 0.026, 6)
        {length, 1.44 + 0.08 * (i % 3)}.each do |y|
          stone(i.odd? ? :foam : :amber, V.new(x, y, 0), 0.088, 0.12, 0.088, i)
        end
      end
    end
  end

  # Cell workers share immutable model batches. A region owns this cache
  # and releases its handles with the last cells when sailing offshore.
  class Landmarks
    @models = {} of Symbol => S::Drawables3D
    @materials = {} of Symbol => G::Material3D
    @textures = {} of String => G::Texture
    @lock = Mutex.new

    def fetch(kind : Symbol) : S::Drawables3D
      @lock.synchronize { @models[kind] ||= build(kind) }
    end

    private def build(kind)
      mesh = Sculpture.new
      case kind
      when :promenade     then mesh.promenade
      when :quay          then mesh.quay
      when :channel_light then mesh.channel_light
      when :boardwalk     then mesh.boardwalk
      when :nipa          then mesh.nipa
      when :lotus         then mesh.lotus
      when :mosaic        then mesh.mosaic
      when :volcanic_wall then mesh.volcanic_wall
      when :grotto_roof   then mesh.grotto_roof
      when :tide_glass    then mesh.tide_glass
      else
        carve_solis(mesh, kind)
      end
      mesh.draws { |surface| @materials[surface] ||= material(surface) }
    end

    private def carve_solis(mesh, kind)
      case kind
      when :parapet      then mesh.parapet
      when :outcrop      then mesh.outcrop
      when :aqueduct     then mesh.arcade(3)
      when :bell_arch    then mesh.arcade(1)
      when :cistern      then mesh.cistern
      when :citrus_stall then mesh.stall
      when :windmill     then mesh.windmill
      when :canvas_sails then mesh.sails
      when :cord         then mesh.cord
      else                    raise ArgumentError.new("Unknown landmark #{kind}")
      end
    end

    private def texture(id : String, linear = false) : G::Texture
      @textures[id] ||= begin
        path = File.join(ROOT, "assets", "#{id}.png")
        space = linear ? G::ColorSpace::Linear : G::ColorSpace::SRGB
        G::Texture.load(Garnet::Content::FileSource.new(path), G::STBDecoder.new(color_space: space), mipmaps: true)
      end
    end

    # Albedo texture, tint and emissive color, indexed by surface name.
    SURFACES = {
      :lime      => {"limestone_plaza", 0xfff6e6, 0x000000},
      :paving    => {"limestone_plaza", 0xecc8a5, 0x000000},
      :brick     => {"terracotta_tiles", 0xffd59b, 0x000000},
      :roof      => {"terracotta_roof", 0xffffff, 0x000000},
      :sandstone => {"coral_cliff", 0xfff4df, 0x000000},
      :ochre     => {"coral_cliff", 0xeaab74, 0x000000},
      :basalt    => {"coral_cliff", 0x655877, 0x000000},
      :lichen    => {"coral_cliff", 0x52736c, 0x000000},
      :bark      => {"bark_banyan", 0xcc996f, 0x000000},
      :bamboo    => {"bamboo_plank", 0xfff5cd, 0x000000},
      :post      => {"bamboo_post", 0xcb926a, 0x000000},
      :coral     => {"awning_coral", 0xffffff, 0x000000},
      :canvas    => {"sailcloth", 0xfff8da, 0x000000},
      :leaf      => {nil, 0x217758, 0x000000},
      :shoot     => {nil, 0x80b343, 0x000000},
      :petal     => {nil, 0xff83a9, 0x3f0e28},
      :ivory     => {nil, 0xffefe5, 0x553128},
      :cord      => {nil, 0xf1c076, 0x000000},
      :vermilion => {nil, 0xce4930, 0x000000},
      :brass     => {nil, 0xd99337, 0x000000},
      :blue      => {nil, 0x1a679c, 0x000000},
      :lagoon    => {nil, 0x158ca8, 0x032933},
      :glass     => {nil, 0x38dada, 0x128b9f},
      :foam      => {nil, 0xb7feff, 0x59a8b8},
      :amber     => {nil, 0xf9ab49, 0xf48626},
      :lemon     => {nil, 0xffd237, 0x643703},
      :orange    => {nil, 0xf8801d, 0x481802},
    } of Symbol => Tuple(String?, Int32, Int32)

    private def material(name : Symbol)
      id, color, glow = SURFACES[name]
      G::Materials3D.stylized_lit(id.try { |file| texture(file) },
        normal_height_map: id.try { |file| texture("#{file}_normal", true) },
        tint: srgb(color), emission: srgb(glow), water_y: SEA,
        specular_strength: name == :brass || name == :glass ? 0.82 : 0.19)
    end

    private def srgb(hex)
      Garnet::Color.srgb((hex >> 16) / 255_f32, ((hex >> 8) & 255) / 255_f32, (hex & 255) / 255_f32)
    end
  end
end
