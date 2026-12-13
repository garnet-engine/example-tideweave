require "./landscape"

module Garnet::Examples::Tideweave::Archipelago
  # The chart samples the gameplay height function independently of the
  # resident terrain tiles. A single small texture can outlive both regions.
  class Projection
    WIDTH  = 1024
    HEIGHT =  432
    getter scale : Float32
    @left : Float32
    @top : Float32

    def initialize
      left = ISLANDS.min_of { |i| i.x + i.min_x }
      right = ISLANDS.max_of { |i| i.x + i.max_x }
      top = ISLANDS.min_of { |i| i.z + i.min_z }
      bottom = ISLANDS.max_of { |i| i.z + i.max_z }
      @scale = {(WIDTH - 48).to_f32 / (right - left), (HEIGHT - 42).to_f32 / (bottom - top)}.min
      @left = (left + right) * 0.5_f32 - WIDTH / (2 * @scale)
      @top = (top + bottom) * 0.5_f32 - HEIGHT / (2 * @scale)
    end

    def project(pos : V)
      {(pos.x - @left) * @scale, (pos.z - @top) * @scale}
    end

    def paint : G::Image
      data = Bytes.new(WIDTH * HEIGHT * 4)
      # Rasterize one island at a time within its own bounding box. No
      # world-sized height map or list of all decoded ports stays resident.
      heights = Slice(Float32).new(WIDTH * HEIGHT, -5_f32)
      ISLANDS.each { |isle| stamp(heights, isle) }
      # North-west raking light and subtle hypsometric bands.
      previous = Array.new(WIDTH, -5_f32)
      HEIGHT.times do |row|
        west = -5_f32
        WIDTH.times do |col|
          h = heights[row * WIDTH + col]
          north = previous[col]
          color = palette(h)
          shade = if h <= SEA
                    row % 36 == 0 || col % 36 == 0 ? 6 : 0
                  else
                    light = ((2 * h - north - west) * 5).to_i.clamp(-28, 27)
                    contour = (h / 9).floor != (west / 9).floor || (h / 9).floor != (north / 9).floor
                    light - (contour ? 14 : 0)
                  end
          i = (row * WIDTH + col) * 4
          data[i] = ((color >> 16) + shade).clamp(0, 255).to_u8
          data[i + 1] = (((color >> 8) & 255) + shade).clamp(0, 255).to_u8
          data[i + 2] = ((color & 255) + shade).clamp(0, 255).to_u8
          data[i + 3] = 255_u8
          previous[col] = west = h
        end
      end
      G::Image.new(WIDTH, HEIGHT, data)
    end

    private def stamp(heights, island)
      left, top = project(island.world(V.new(island.min_x, 0, island.min_z)))
      right, bottom = project(island.world(V.new(island.max_x, 0, island.max_z)))
      return if left.ceil >= right.ceil || top.ceil >= bottom.ceil
      surface = Landscape.new(island)
      top.ceil.to_i.upto(bottom.ceil.to_i - 1) do |row|
        z = @top + row / @scale - island.z
        left.ceil.to_i.upto(right.ceil.to_i - 1) do |col|
          x = @left + col / @scale - island.x
          index = row * WIDTH + col
          heights[index] = {heights[index], surface.height(x, z)}.max
        end
      end
    end

    private def depth_color(h)
      case
      when h < -4.9 then 0x102e43
      when h < -3.8 then 0x143e53
      when h < -2.5 then 0x18566a
      when h < -1.3 then 0x1e7485
      else               0x5fafb8
      end
    end

    private def palette(h)
      return depth_color(h) if h <= SEA
      case
      when h < 1.3 then 0xefd48b
      when h < 4   then 0xabc87a
      when h < 13  then 0x529d70
      when h < 29  then 0x377e60
      when h < 43  then 0x629452
      when h < 56  then 0x9d9b59
      when h < 78  then 0xc5945e
      when h < 105 then 0xdab489
      else              0xecd7ab
      end
    end
  end
end
