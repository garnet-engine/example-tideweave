# Bake the paraw flipbook from Koa's original walk cycle. Pose coordinates
# double as the runtime sockets for the sheet, tiller and righting line.
require "garnet-graphics-stb"
require "../sailing/poses"

class SailingSheet
  alias G = Garnet::Graphics
  alias Pose = Garnet::Examples::Tideweave::Paraw::Pose
  alias Point = Tuple(Int32, Int32)
  SIZE   = Pose::SIZE
  WIDTH  = SIZE * Pose::COLUMNS
  HEIGHT = SIZE * Pose::ROWS
  ROOT   = File.expand_path("../assets", __DIR__)

  # Koa's walking palette, ordered from the outline to the lit edge.
  ARM    = {0x443322, 0x975d30, 0xc08c58, 0xdfa466}
  SHADOW = {0x322115, 0x6c4526, 0x854a28, 0xc08c58}
  PANTS  = {0x443322, 0x847852, 0xd9be94, 0xe9d4a9}
  HEM    = {0x322115, 0x584229, 0x847852, 0xc1a47c}
  SANDAL = {0x161512, 0x3c2819, 0x56351e, 0x805a36}
  SASH   = {0x322115, 0x531c14, 0x8d271e, 0xa23926}
  SHIRT  = {0x22494b, 0x337675, 0x319499, 0x39b4b6}
  @pixels = Bytes.new(WIDTH * HEIGHT * 4)
  @source : Bytes
  @pose = Pose.new(0, 0)

  def initialize
    sheet = File.open(File.join(ROOT, "char_koa_walk.png")) { |io| G::STBDecoder.new.decode(io) }
    raise "Expected Koa's 8×4 walk cycle" unless sheet.width == WIDTH && sheet.height == 4 * SIZE
    @source = sheet.bytes
  end

  def bake
    Pose::ROWS.times do |row|
      Pose::COLUMNS.times do |frame|
        @pose = Pose.new(row, frame)
        if @pose.seated?
          at_helm
        elsif @pose.row == Pose::PICKUP
          pickup
        else
          on_keel
        end
      end
    end
    G::Image.new(WIDTH, HEIGHT, @pixels)
  end

  private def pixel(x, y, color)
    raise "Pose #{@pose} crosses a cel edge" unless 0 <= x < SIZE && 0 <= y < SIZE
    i = ((@pose.row * SIZE + y) * WIDTH + @pose.frame * SIZE + x) * 4
    @pixels[i] = (color >> 16).to_u8
    @pixels[i + 1] = ((color >> 8) & 255).to_u8
    @pixels[i + 2] = (color & 255).to_u8
    @pixels[i + 3] = 255_u8
  end

  # Rigid head and jacket cels. Sample the source on exact pixel centres.
  private def part(row, xs, ys, from, dest, angle = 0.0)
    cos = Math.cos(angle)
    sin = Math.sin(angle)
    radius = xs.size + ys.size
    (-radius..radius).each do |y|
      (-radius..radius).each do |x|
        u = from[0] + (x * cos + y * sin).round.to_i
        v = from[1] + (y * cos - x * sin).round.to_i
        next unless xs.includes?(u) && ys.includes?(v)
        i = ((SIZE * row + v) * WIDTH + u) * 4
        next if @source[i + 3] < 128
        color = @source[i].to_i << 16 | @source[i + 1].to_i << 8 | @source[i + 2].to_i
        pixel(dest[0] + x, dest[1] + y, color)
      end
    end
  end

  # Pixel ramps put an ink contour and a broken highlight on the limb.
  private def stroke(start : Point, finish : Point, radius, colors)
    dx = finish[0] - start[0]
    dy = finish[1] - start[1]
    length = {dx**2 + dy**2, 1}.max
    reach = radius.ceil.to_i
    (start[1] - reach).upto(finish[1] + reach) do |y|
      ({start[0], finish[0]}.min - reach).upto({start[0], finish[0]}.max + reach) do |x|
        t = (((x - start[0]) * dx + (y - start[1]) * dy) / length).clamp(0.0, 1.0)
        u = x - start[0] - dx * t
        v = y - start[1] - dy * t
        d = Math.sqrt(u**2 + v**2)
        next if d > radius
        shade = d > radius - 0.85 ? 0 : (u + v > 0.55 ? 1 : (u + v < -0.35 ? 3 : 2))
        pixel(x, y, colors[shade])
      end
    end
  end

  private def line(a, b, size, palette)
    a[1] < b[1] ? stroke(a, b, size, palette) : stroke(b, a, size, palette)
  end

  private def arm(shoulder, elbow, hand, palette = ARM)
    line(shoulder, elbow, 2.35, palette)
    line(elbow, hand, 2.05, palette)
    wrist = {hand[0] + (elbow[0] - hand[0]) // 3, hand[1] + (elbow[1] - hand[1]) // 3}
    line(wrist, wrist, 2.1, SANDAL)
    line(hand, hand, 2.3, palette)
    pixel(hand[0] - 1, hand[1] - 1, 0xe9d4a9)
  end

  # Foreshortened bent knees on either side of the tunic. The soles are
  # forward of the thwart, hidden by the thighs from the chase camera.
  private def at_helm
    turn = @pose.row - 1
    rise = @pose.breath
    {-1, 1}.each do |sign|
      knee = {36 + sign * 10, 45}
      line({36 + sign * 8, 45}, knee, 4.4, HEM)
      line({36 + sign * 3, 48}, knee, 3.9, PANTS)
    end
    center = 36 - turn * 2
    line({36, 47}, {center, 33 + rise}, 5.8, SHIRT)
    part(3, 31..41, 27..45, {36, 45}, {36, 46}, -turn * 0.11)
    line({30, 41}, {42, 41}, 1.75, SASH)
    arm({center - 6, 32 + rise}, {center - 10, 38 + rise}, @pose.grip)
    arm({center + 6, 32 + rise}, {center + 10 + turn * 2, 38 + rise}, @pose.tiller)
    # A pushes the tiller right while Koa looks to port.
    crown = {center, 28 + rise}
    if turn.zero?
      part(3, 26..45, 9..27, {36, 27}, crown)
    else
      part(turn > 0 ? 1 : 2, 26..45, 8..27, {35, 27}, crown)
    end
    tie(center + turn * 4, 21 + rise, turn < 0 ? -1 : 1)
  end

  private def tie(x, y, side)
    flap = {0, 1, 2, 1, 1, 2, 0, -1}[@pose.frame]
    line({x, y}, {x + 3 * side, y + 6 - flap}, 1.2, SASH)
    line({x + 3 * side, y + 6 - flap}, {x + 7 * side, y + 9 - flap}, 1.1, SASH)
    line({x, y}, {x - 2 * side, y + 5 + flap}, 1.1, SASH)
    line({x, y}, {x, y + 1}, 1.6, SASH)
  end

  private def on_keel
    lean = @pose.row == Pose::LEAN ? @pose.frame : 0
    stride = @pose.row == Pose::WALK ? @pose.stride : 0
    bob = stride.abs // 2
    hips = {36 - lean, 45 + bob + lean * 5 // 7}
    shoulder = {hips[0] - lean * 10 // 7, hips[1] - 14 + lean * 3 // 7}
    legs(hips, stride, lean)
    back, front = hands
    arm({shoulder[0] + 2, shoulder[1]}, {shoulder[0] + 11, shoulder[1] + 6 - lean}, back, SHADOW)
    line(hips, shoulder, 5.0, SHIRT)
    line({hips[0] + 3, hips[1] - 4}, {hips[0] - 5, hips[1] - 4 + lean}, 1.9, SASH)
    neck = {shoulder[0] - lean // 3, shoulder[1] - 4}
    part(2, 25..46, 8..27, {35, 27}, neck, -lean * 0.045)
    tie(neck[0] - 5, neck[1] - 6, -1)
    arm(shoulder, {shoulder[0] + 9, shoulder[1] + 8 - lean}, front)
  end

  # Squat toward the knot, lift and pivot through a front-facing pose.
  # The planted foot stays on the same baseline until the first step.
  private def pickup
    frame = @pose.frame
    squat = {1, 4, 7, 8, 7, 5, 2, 0}[frame]
    hip = {36 + squat // 2, 45 + squat}
    shoulder = {35 - squat, 31 + squat + squat // 2}
    back, front = hands
    direction = frame < 5 ? -1 : 1
    {-1, 1}.each do |side|
      ankle = {37 + side * 3, 60}
      knee = {35 + side * 2 - squat, 51 + squat // 2}
      line(knee, ankle, 2.4, ARM)
      line(hip, knee, 4.1, side < 0 ? HEM : PANTS)
      line(ankle, {ankle[0] + direction * 4, 62}, 2.1, SANDAL)
    end
    x = (shoulder[0] + front[0]) // 2
    y = (shoulder[1] + front[1]) // 2
    arm({shoulder[0] + direction * 2, shoulder[1]}, {x - 2, y + 2}, back, SHADOW)
    line(hip, shoulder, 5.0, SHIRT)
    line({hip[0] - 6, hip[1] - 3 + squat // 2}, {hip[0] + 3, hip[1] - 4 - squat // 2}, 1.8, SASH)
    neck = {shoulder[0] - squat // 2, shoulder[1] - 4}
    facing = frame < 5 ? 1 : (frame == 5 ? 0 : 2)
    part(facing, 25..46, 8..27, {35, 27}, neck, -squat * 0.063)
    tie(neck[0] - direction * 5, neck[1] - 7, -direction) unless facing.zero?
    arm(shoulder, {x + 2, y + 5}, front)
  end

  private def legs(hip, stride, lean)
    {-1, 1}.each do |side|
      step = side * stride
      leg = side < 0 ? SHADOW : ARM
      ankle = {35 + side * 3 + step, 60 - {step, 0}.max}
      knee = {38 + side * 2 + lean // 3 + step, 51 + lean // 3}
      line(knee, ankle, 2.5, leg)
      line(hip, knee, 4.0, side < 0 ? HEM : PANTS)
      line(ankle, {ankle[0] + 4, ankle[1] + 2}, 2.1, SANDAL)
    end
  end

  private def hands
    if @pose.row == Pose::BALANCE
      wave = @pose.stride
      return { {50, 39 + wave}, {33, 45 - wave // 2} }
    end
    x, y = @pose.grip
    { {x - 2, y - 1}, {x, y + 1} }
  end
end

sheet = SailingSheet.new.bake
File.open(File.join(SailingSheet::ROOT, "char_koa_sail.png"), "wb") do |io|
  Garnet::Graphics::PNG.encode(sheet, io)
end
