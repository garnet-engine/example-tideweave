require "garnet-graphics"
require "garnet-math"

module Garnet::Examples::Tideweave::Paraw
  alias V = Garnet::Math::Vec3
  alias Mat = Garnet::Math::Mat4
  alias Q = Garnet::Math::Quaternion
  alias G = Garnet::Graphics
  alias S = Garnet::Scene::Components
  X = V.new(1, 0, 0)
  Y = V.new(0, 1, 0)
  Z = V.new(0, 0, 1)

  # Vertex paint and joint-local pieces. Build once and keep the vertex
  # and index streams resident while the skin palette changes each frame.
  class RigMesh
    @points = [] of Float32
    @normals = [] of Float32
    @colors = [] of Float32
    @indices = [] of UInt32
    @joints = [] of UInt32
    @weights = [] of Float32
    property bone = 0
    @paint = {} of Int32 => Garnet::Color

    def mesh
      G::Mesh3D.new(G::Stream(Float32).new(@points), G::Stream(UInt32).new(@indices),
        normals: G::Stream(Float32).new(@normals), colors: G::Stream(Float32).new(@colors))
    end

    def binding
      G::SkinBinding3D.new(@joints, @weights)
    end

    def point(p, normal, rgb : Int32, bone = @bone, other = bone, blend = 0_f32, *, opacity = 1_f32)
      color = @paint[rgb] ||= Garnet::Color.srgb((rgb >> 16) / 255_f32, ((rgb >> 8) & 255) / 255_f32, (rgb & 255) / 255_f32)
      idx = (@points.size // 3).to_u32
      @points << p.x << p.y << p.z
      @normals << normal.x << normal.y << normal.z
      @colors << color.red << color.green << color.blue << opacity
      @joints << bone.to_u32 << other.to_u32 << 0_u32 << 0_u32
      @weights << (1_f32 - blend) << blend << 0_f32 << 0_f32
      idx
    end

    def triangle(a, b, c)
      @indices << a << b << c
    end

    def quad(a, b, c, d)
      @indices << a << b << c << a << c << d
    end

    def face(a, b, c, rgb)
      normal = (b - a).cross(c - a).normalized? || return
      @indices << point(a, normal, rgb) << point(b, normal, rgb) << point(c, normal, rgb)
    end

    def box(center, width, height, depth, rgb)
      x, y, z = X * (width.to_f32 / 2), Y * (height.to_f32 / 2), Z * (depth.to_f32 / 2)
      { {x, y, z}, {y, z, x}, {z, x, y} }.each do |(a, b, outward)|
        {-1_f32, 1_f32}.each do |side|
          c = center + outward * side
          u = a * side
          n = outward.normalized * side
          quad(point(c - u - b, n, rgb), point(c + u - b, n, rgb),
            point(c + u + b, n, rgb), point(c - u + b, n, rgb))
        end
      end
    end

    def spar(a : V, b : V, start, finish, rgb, sides = 8)
      dir = (b - a).normalized? || return
      right = dir.cross(dir.y.abs > 0.93 ? Z : Y).normalized
      front = dir.cross(right)
      top = point(b, dir, rgb)
      base = point(a, dir * -1_f32, rgb)
      sides.times do |i|
        phi = i * 2 * ::Math::PI / sides
        n = right * ::Math.cos(phi).to_f32 + front * ::Math.sin(phi).to_f32
        point(a + n * start.to_f32, n, rgb)
        point(b + n * finish.to_f32, n, rgb)
      end
      sides.times do |i|
        k = base + 1 + (2 * i).to_u32
        j = i == sides - 1 ? base + 1 : k + 2
        quad(k, j, j + 1, k + 1)
        @indices << base << j << k << top << (k + 1) << (j + 1)
      end
    end

    def oval(center, rx, ry, rz, rgb, sides = 10)
      radius = V.new(rx, ry, rz)
      7.times do |j|
        pitch = (j / 6.0 - 0.5) * ::Math::PI
        sides.times do |i|
          yaw = i * 2 * ::Math::PI / sides
          v = V.new(::Math.cos(pitch) * ::Math.sin(yaw), ::Math.sin(pitch), ::Math.cos(pitch) * ::Math.cos(yaw))
          p = point(center + v * radius, (v / radius).normalized, rgb)
          next if j.zero?
          low = p - sides.to_u32
          right = i == sides - 1 ? low - (sides - 1).to_u32 : low + 1
          quad(low, right, right + sides.to_u32, p)
        end
      end
    end

    # Align a unit Y-axis spar or rope to its two endpoints.
    def self.between(a : V, b : V) : Mat
      delta = b - a
      dir = delta.normalized? || Y
      rotation = dir.y < -0.99999 ? Q.new(1, 0, 0, 0) : Q.new(dir.z, 0, -dir.x, 1 + dir.y)
      Mat.translation(a) * rotation.matrix * Mat.identity.scale(1, {delta.length, 0.0001_f32}.max, 1)
    end
  end
end
