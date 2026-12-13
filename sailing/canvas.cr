require "./rig_mesh"

module Garnet::Examples::Tideweave::Paraw
  # A triangular woven sail. Each row has a straight chord and a second
  # bone for the cloth belly. The luff, foot and leech stay on the spars.
  class Canvas
    TACK      = V.new(0, 1.49, -1.29)
    WIDTH     = 4.04_f32
    RISE      = 1.39_f32
    HEIGHT    = 4.36_f32
    ROWS      =       36
    RED       = 0xdb4634
    TURQUOISE = 0x007f87
    GOLD      = 0xffb843
    INK       = 0x164453
    @cloth : G::Mesh3D
    @binding : G::SkinBinding3D
    @material = G::Material3D.new(double_sided: true, physical: G::PhysicalMaterial3D.new(roughness: 0.94_f32))
    # A mid-boom block keeps the sheet forward of Koa's shoulders on
    # both tacks, even with the boom hauled all the way in.
    BLOCK = V.new(0, RISE * 0.45, WIDTH * 0.45)
    getter lead = V.new
    getter pivot : Mat = Mat.identity

    def initialize
      m = RigMesh.new
      ROWS.times do |i|
        (ROWS - i).times do |j|
          a, b, c = {j, i}, {j + 1, i}, {j, i + 1}
          stitch(m, a, c, b, pattern(i, j, false))
          stitch(m, b, c, {j + 1, i + 1}, pattern(i, j, true)) if j + i + 1 < ROWS
        end
      end
      @cloth = m.mesh
      @binding = m.binding
    end

    private def pattern(i, j, upper)
      if color = border(i, j, upper)
        return color
      end
      # Sawtooth border and the island sun rising above three waves.
      tooth = (j + (i - 4) // 2) % 6
      return TURQUOISE if i == 4 && !upper || i == 5 && tooth < 3
      x = j + (upper ? 0.67 : 0.33) - 11
      y = i + (upper ? 0.67 : 0.33) - 12
      emblem(x, y) || weave(i, upper)
    end

    private def border(i, j, upper)
      edge = ROWS - i - j - (upper ? 2 : 1)
      distance = {i, j, edge}.min
      return INK if distance.zero?
      return GOLD if distance == 1
      return RED if edge <= 3 || (i > 28 && j > 1)
      TURQUOISE if i <= 3 || j == 2
    end

    private def emblem(x, y)
      return TURQUOISE if x.abs < 7 && (-3..0).includes?(y.floor.to_i) && (y + 0.6 * ::Math.sin(x * 1.25)).floor.to_i.even?
      r = x * x + y * y
      return r < 10 ? GOLD : RED if y >= 1 && r < 26
      RED if y > 1 && 31 < r < 48 && ((::Math.atan2(y, x) * 7.6).floor.to_i % 3).zero?
    end

    private def weave(i, upper)
      return upper ? 0xffd99a : 0xffcf88 if i % 6 == 0
      (i // 6).even? ? 0xffedbf : 0xfff5d2
    end

    private def stitch(m, a, b, c, color)
      indices = {a, b, c}.map do |(j, i)|
        row = ROWS - i
        cross = row.zero? ? 0_f32 : j.to_f32 / row
        belly = 4_f32 * cross * (1_f32 - cross)
        normal = V.new(1, 0, (cross - 0.5_f32) * 0.58_f32).normalized
        m.point(V.new(0, RISE * j / ROWS, WIDTH * j / ROWS), normal, color, 2 * i, 2 * i + 1, belly)
      end
      m.triangle(*indices)
    end

    def draw(rig, time)
      angle = rig.boom / Ocean::SailTrim::DEGREES
      @pivot = Mat.translation(TACK).rotate_y(angle)
      @lead = @pivot.transform_point(BLOCK)
      height = HEIGHT * (0.034_f32 + 0.966_f32 * ::Math.sqrt(rig.canvas).to_f32)
      pressure = rig.canvas * rig.power
      slack = rig.canvas * (1_f32 - rig.power)
      matrices = Array(Mat).new((ROWS + 1) * 2)
      (0..ROWS).each do |i|
        v = i.to_f32 / ROWS
        ripple = ::Math.sin(16_f32 * time - v * 27_f32).to_f32
        fill = (0.55_f32 * pressure + 0.13_f32 * slack * ripple) * rig.side
        camber = 4_f32 * v * (1_f32 - v) * fill
        root = Mat.translation(V.new(0, height * v, 0))
        matrices << root << root.translate(V.new(camber, 0, 0))
      end
      G::Draw3D.new(@cloth, @pivot, material: @material, skin: G::SkinPose3D.adopt(@binding, matrices))
    end
  end
end
