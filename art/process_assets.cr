require "compress/zlib"
require "digest/crc32"
require "json"
require "garnet-graphics-stb"

# Octopath / Final Fantasy Resonance HD-2D Pixel-Art Asset Processor for Tideweave:
# - Produces cohesive, crisp pixel-art environment surface tiles (80x80 nearest-neighbor
#   with palette-tightened shading + matched tangent-space normal maps) so 3D architecture
#   and terrain match the exact texel density and crispness of the pixel-art character sprites!
# - Produces crisp pixel-art trim textures (weathered dark timber, striped woven awnings,
#   Aegean cobalt shutters) so zero flat untextured plastic surfaces exist.
# - Produces crisp hard-edged pixel-art botanical & prop cutouts (96x96..128x128) with
#   matched normal maps.
# - Produces 72x72 crisp pixel-art hero sprites, 144x144 Coral Reef-Snapper boss sprite,
#   32x32 pixel head portraits, and Spine 4.2 rigs.
module TideweaveAssetPipeline
  BRAIN_DIR = "/Users/stephenbelanger/.t3/userdata/providers/antigravity/ac0a3dfd6dddb20962cecff6ee5fe65e19d3923be20e52c5ab52ff877f7e4c32/antigravity-acp/brain/c561dde8-5ed1-47e2-8f6a-23412ee22308"
  OUT_DIR   = File.expand_path("../assets", __DIR__)
  SPINE_DIR = File.join(OUT_DIR, "spine")

  struct RGBA
    getter width : Int32, height : Int32, data : Bytes

    def initialize(@width, @height, @data = Bytes.new(width * height * 4, 0_u8))
    end

    @[AlwaysInline]
    def idx(x : Int32, y : Int32) : Int32
      (y * @width + x) * 4
    end

    def get(x : Int32, y : Int32) : Tuple(UInt8, UInt8, UInt8, UInt8)
      x = x.clamp(0, @width - 1)
      y = y.clamp(0, @height - 1)
      i = idx(x, y)
      {@data[i], @data[i + 1], @data[i + 2], @data[i + 3]}
    end

    def set(x : Int32, y : Int32, r : UInt8, g : UInt8, b : UInt8, a : UInt8) : Nil
      i = idx(x, y)
      @data[i] = r; @data[i + 1] = g; @data[i + 2] = b; @data[i + 3] = a
    end
  end

  def self.load_image(path : String) : RGBA
    decoder = Garnet::Graphics::STBDecoder.new
    img = File.open(path, "rb") { |io| decoder.decode(io) }
    RGBA.new(img.width, img.height, img.bytes.dup)
  end

  def self.write_png(img : RGBA, path : String) : Nil
    Dir.mkdir_p(File.dirname(path))
    File.open(path, "wb") do |io|
      io.write(Bytes[137, 80, 78, 71, 13, 10, 26, 10])
      ihdr = IO::Memory.new
      ihdr.write_bytes(img.width.to_u32, IO::ByteFormat::BigEndian)
      ihdr.write_bytes(img.height.to_u32, IO::ByteFormat::BigEndian)
      ihdr.write_byte(8_u8)
      ihdr.write_byte(6_u8)
      ihdr.write_byte(0_u8); ihdr.write_byte(0_u8); ihdr.write_byte(0_u8)
      write_chunk(io, "IHDR", ihdr.to_slice)

      raw = IO::Memory.new(img.height * (1 + img.width * 4))
      row_bytes = img.width * 4
      img.height.times do |y|
        raw.write_byte(0_u8)
        raw.write(img.data[y * row_bytes, row_bytes])
      end
      compressed = IO::Memory.new
      Compress::Zlib::Writer.open(compressed) { |z| z.write(raw.to_slice) }
      write_chunk(io, "IDAT", compressed.to_slice)
      write_chunk(io, "IEND", Bytes.empty)
    end
  end

  private def self.write_chunk(io : IO, tag : String, payload : Bytes) : Nil
    io.write_bytes(payload.size.to_u32, IO::ByteFormat::BigEndian)
    io.write(tag.to_slice)
    io.write(payload)
    buf = IO::Memory.new(tag.bytesize + payload.size)
    buf.write(tag.to_slice)
    buf.write(payload)
    crc = Digest::CRC32.checksum(buf.to_slice)
    io.write_bytes(crc, IO::ByteFormat::BigEndian)
  end

  # Area-box downsample into crisp pixel-art texel grids, then apply **Hue-Shifted Color-Ramp
  # Harmonization** (the technique used in HD-2D & stylized JRPGs instead of grey desaturation):
  # - Compresses harsh black-to-white value jumps into a smooth, painterly value window
  #   (`val_lo..val_hi`) so background textures never look crunchy or fight character sprites.
  # - Preserves & enriches chromatic saturation while gently steering dark crevices into rich
  #   colored shadows (`sh_rgb`), midtones into harmonious material hues (`mid_rgb`), and
  #   highlights into sun-warmed accents (`hi_rgb`) — ZERO grey washout!
  def self.pixelize_surface(src : RGBA, size : Int32, *, levels : Int32 = 24,
                            val_lo : Float64 = 0.24, val_hi : Float64 = 0.88,
                            sh_rgb : Tuple(Float64, Float64, Float64) = {90.0, 80.0, 75.0},
                            mid_rgb : Tuple(Float64, Float64, Float64) = {175.0, 160.0, 140.0},
                            hi_rgb : Tuple(Float64, Float64, Float64) = {240.0, 226.0, 200.0},
                            ramp_mix : Float64 = 0.55, sat_boost : Float64 = 1.12,
                            tile_var : Float64 = 0.0) : RGBA
    dst = RGBA.new(size, size)
    scale_x = src.width.to_f64 / size
    scale_y = src.height.to_f64 / size

    # Pass 1: downsample + measure actual luminance range (5th..95th percentile) for smooth normalization
    raw_r = Array(Float64).new(size * size, 0.0)
    raw_g = Array(Float64).new(size * size, 0.0)
    raw_b = Array(Float64).new(size * size, 0.0)
    lums  = Array(Float64).new(size * size, 0.0)

    size.times do |y|
      y0 = (y * scale_y).floor.to_i
      y1 = {((y + 1) * scale_y).ceil.to_i, src.height}.min
      size.times do |x|
        x0 = (x * scale_x).floor.to_i
        x1 = {((x + 1) * scale_x).ceil.to_i, src.width}.min
        sr = 0.0; sg = 0.0; sb = 0.0; cnt = 0
        (y0...y1).each do |sy|
          (x0...x1).each do |sx|
            c = src.get(sx, sy)
            sr += c[0]; sg += c[1]; sb += c[2]; cnt += 1
          end
        end
        next if cnt == 0
        idx = y * size + x
        r = sr / cnt; g = sg / cnt; b = sb / cnt
        raw_r[idx] = r; raw_g[idx] = g; raw_b[idx] = b
        lums[idx] = (0.299 * r + 0.587 * g + 0.114 * b) / 255.0
      end
    end

    sorted = lums.sort
    p_lo = sorted[(sorted.size * 0.04).to_i]
    p_hi = {sorted[(sorted.size * 0.96).to_i], p_lo + 0.08}.max

    # Pass 2: remap each pixel smoothly onto its hue-shifted color ramp + subtle painterly block variation
    size.times do |y|
      size.times do |x|
        idx = y * size + x
        r0 = raw_r[idx]; g0 = raw_g[idx]; b0 = raw_b[idx]
        lum0 = lums[idx]
        # Smoothly normalize local value 0..1 without crushing darks or clipping lights
        t = ((lum0 - p_lo) / (p_hi - p_lo)).clamp(0.0, 1.0)
        # Soft S-bend for rich midtones, THEN de-light (~46% luminance flattening) so directional
        # shadows & highlights come dynamically from our normal + height (POM) maps rather than
        # conflicting baked lighting in the albedo!
        t_raw  = t * 0.82 + (t * t * (3.0 - 2.0 * t)) * 0.18
        t_soft = 0.5 + (t_raw - 0.5) * 0.46

        # Sample the 3-point hue-shifted color ramp (cool/rich shadow -> true mid -> warm highlight)
        if t_soft < 0.5
          u = t_soft * 2.0
          rr = sh_rgb[0] + (mid_rgb[0] - sh_rgb[0]) * u
          rg = sh_rgb[1] + (mid_rgb[1] - sh_rgb[1]) * u
          rb = sh_rgb[2] + (mid_rgb[2] - sh_rgb[2]) * u
        else
          u = (t_soft - 0.5) * 2.0
          rr = mid_rgb[0] + (hi_rgb[0] - mid_rgb[0]) * u
          rg = mid_rgb[1] + (hi_rgb[1] - mid_rgb[1]) * u
          rb = mid_rgb[2] + (hi_rgb[2] - mid_rgb[2]) * u
        end

        # Compress original pixel's value to val_lo..val_hi while BOOSTING its chroma (never greying it out!)
        target_lum = (val_lo + t_soft * (val_hi - val_lo)) * 255.0
        lum255 = {lum0 * 255.0, 1.0}.max
        or_ = target_lum + (r0 - lum255) * sat_boost
        og_ = target_lum + (g0 - lum255) * sat_boost
        ob_ = target_lum + (b0 - lum255) * sat_boost

        # Blend chroma-preserved original detail with our hue-shifted biome color ramp
        r = or_ * (1.0 - ramp_mix) + rr * ramp_mix
        g = og_ * (1.0 - ramp_mix) + rg * ramp_mix
        b = ob_ * (1.0 - ramp_mix) + rb * ramp_mix

        # Subtle painterly patch/block hue variety inside the tile itself (breaks up flat monochrome look!)
        if tile_var > 0.0
          v1 = ::Math.sin(x * 0.157 + ::Math.cos(y * 0.157) * 1.4)
          v2 = ::Math.cos(y * 0.314 - ::Math.sin(x * 0.235) * 1.1)
          # Shift warm/ochre vs subtle cool/rose rather than dark/light!
          r *= 1.0 + tile_var * (0.65 * v1 + 0.35 * v2)
          g *= 1.0 + tile_var * (0.20 * v1 - 0.15 * v2)
          b *= 1.0 + tile_var * (-0.55 * v1 + 0.45 * v2)
        end

        step = 255.0 / levels
        r = (r / step).round * step
        g = (g / step).round * step
        b = (b / step).round * step
        # Pack uncompressed surface height (t_raw) temporarily in alpha so make_seamless blends BOTH albedo & height!
        ha = (t_raw * 255.0).round.clamp(0.0, 255.0).to_u8
        dst.set(x, y, r.clamp(0.0, 255.0).to_u8, g.clamp(0.0, 255.0).to_u8, b.clamp(0.0, 255.0).to_u8, ha)
      end
    end
    dst
  end

  def self.resize_bilinear(src : RGBA, new_w : Int32, new_h : Int32) : RGBA
    dst = RGBA.new(new_w, new_h)
    sx_ratio = src.width.to_f64 / new_w
    sy_ratio = src.height.to_f64 / new_h
    new_h.times do |y|
      fy = (y + 0.5) * sy_ratio - 0.5
      y0 = fy.floor.to_i.clamp(0, src.height - 1)
      y1 = (y0 + 1).clamp(0, src.height - 1)
      wy = (fy - y0).clamp(0.0, 1.0)
      new_w.times do |x|
        fx = (x + 0.5) * sx_ratio - 0.5
        x0 = fx.floor.to_i.clamp(0, src.width - 1)
        x1 = (x0 + 1).clamp(0, src.width - 1)
        wx = (fx - x0).clamp(0.0, 1.0)
        c00 = src.get(x0, y0); c10 = src.get(x1, y0); c01 = src.get(x0, y1); c11 = src.get(x1, y1)
        w00 = (1.0 - wx) * (1.0 - wy); w10 = wx * (1.0 - wy); w01 = (1.0 - wx) * wy; w11 = wx * wy
        r = (c00[0] * w00 + c10[0] * w10 + c01[0] * w01 + c11[0] * w11).round.clamp(0, 255).to_u8
        g = (c00[1] * w00 + c10[1] * w10 + c01[1] * w01 + c11[1] * w11).round.clamp(0, 255).to_u8
        b = (c00[2] * w00 + c10[2] * w10 + c01[2] * w01 + c11[2] * w11).round.clamp(0, 255).to_u8
        dst.set(x, y, r, g, b, 255_u8)
      end
    end
    dst
  end

  def self.crop(src : RGBA, x0 : Int32, y0 : Int32, w : Int32, h : Int32) : RGBA
    dst = RGBA.new(w, h)
    h.times do |y|
      w.times do |x|
        c = src.get(x0 + x, y0 + y)
        dst.set(x, y, c[0], c[1], c[2], c[3])
      end
    end
    dst
  end

  def self.flip_h(src : RGBA) : RGBA
    w, h = src.width, src.height
    dst = RGBA.new(w, h)
    h.times do |y|
      w.times do |x|
        c = src.get(w - 1 - x, y)
        dst.set(x, y, c[0], c[1], c[2], c[3])
      end
    end
    dst
  end

  def self.make_seamless(src : RGBA, blend_frac : Float64 = 0.12) : RGBA
    w, h = src.width, src.height
    bx = (w * blend_frac).to_i.clamp(4, w // 4)
    by = (h * blend_frac).to_i.clamp(4, h // 4)
    mid = RGBA.new(w, h)
    h.times do |y|
      w.times do |x|
        c = src.get(x, y)
        if x < bx || x >= w - bx
          d = x < bx ? x : (w - 1 - x)
          t = 0.5 * (1.0 - ::Math.cos(::Math::PI * d / bx))
          cw = src.get((x + w // 2) % w, y)
          wo = 0.5 + 0.5 * t
          mid.set(x, y, (c[0] * wo + cw[0] * (1.0 - wo)).round.to_u8,
            (c[1] * wo + cw[1] * (1.0 - wo)).round.to_u8,
            (c[2] * wo + cw[2] * (1.0 - wo)).round.to_u8,
            (c[3] * wo + cw[3] * (1.0 - wo)).round.to_u8)
        else
          mid.set(x, y, c[0], c[1], c[2], c[3])
        end
      end
    end
    dst = RGBA.new(w, h)
    h.times do |y|
      w.times do |x|
        c = mid.get(x, y)
        if y < by || y >= h - by
          d = y < by ? y : (h - 1 - y)
          t = 0.5 * (1.0 - ::Math.cos(::Math::PI * d / by))
          cw = mid.get(x, (y + h // 2) % h)
          wo = 0.5 + 0.5 * t
          dst.set(x, y, (c[0] * wo + cw[0] * (1.0 - wo)).round.to_u8,
            (c[1] * wo + cw[1] * (1.0 - wo)).round.to_u8,
            (c[2] * wo + cw[2] * (1.0 - wo)).round.to_u8,
            (c[3] * wo + cw[3] * (1.0 - wo)).round.to_u8)
        else
          dst.set(x, y, c[0], c[1], c[2], c[3])
        end
      end
    end
    dst
  end

  # 1-pass separable 3x3 binomial smoothing so high-res normal maps read as fine tactile micro-relief
  # instead of noisy 1-texel stairsteps or chunky carved crevices.
  def self.smooth_heights(heights : Array(Float64), w : Int32, h : Int32, *, wrap : Bool = true) : Array(Float64)
    sample = ->(arr : Array(Float64), x : Int32, y : Int32) do
      sx = wrap ? (x % w) : x.clamp(0, w - 1)
      sy = wrap ? (y % h) : y.clamp(0, h - 1)
      arr[sy * w + sx]
    end
    tmp = Array(Float64).new(w * h, 0.5)
    h.times do |y|
      w.times do |x|
        tmp[y * w + x] = 0.25 * sample.call(heights, x - 1, y) + 0.50 * heights[y * w + x] + 0.25 * sample.call(heights, x + 1, y)
      end
    end
    out = Array(Float64).new(w * h, 0.5)
    h.times do |y|
      w.times do |x|
        out[y * w + x] = 0.25 * sample.call(tmp, x, y - 1) + 0.50 * tmp[y * w + x] + 0.25 * sample.call(tmp, x, y + 1)
      end
    end
    out
  end

  # Builds a packed Tangent-Space Normal + Height Map (RGBA = Nx, Ny, Nz, Height) from an explicit height field!
  def self.generate_normal_height_map(heights : Array(Float64), w : Int32, h : Int32,
                                      strength : Float64 = 1.8, *, wrap : Bool = true) : RGBA
    sm = smooth_heights(heights, w, h, wrap: wrap)
    sample = ->(x : Int32, y : Int32) do
      sx = wrap ? (x % w) : x.clamp(0, w - 1)
      sy = wrap ? (y % h) : y.clamp(0, h - 1)
      sm[sy * w + sx]
    end
    dst = RGBA.new(w, h)
    h.times do |y|
      w.times do |x|
        tl = sample.call(x - 1, y - 1); t = sample.call(x, y - 1); tr = sample.call(x + 1, y - 1)
        l  = sample.call(x - 1, y);                                r  = sample.call(x + 1, y)
        bl = sample.call(x - 1, y + 1); b = sample.call(x, y + 1); br = sample.call(x + 1, y + 1)
        dx = (tr + 2.0 * r + br) - (tl + 2.0 * l + bl)
        dy = (bl + 2.0 * b + br) - (tl + 2.0 * t + tr)
        nx = -dx * strength; ny = -dy * strength; nz = 1.0
        inv = 1.0 / ::Math.sqrt(nx * nx + ny * ny + nz * nz)
        hv = sm[y * w + x].clamp(0.0, 1.0)
        dst.set(x, y,
          ((nx * inv * 0.5 + 0.5) * 255.0).round.clamp(0, 255).to_u8,
          ((ny * inv * 0.5 + 0.5) * 255.0).round.clamp(0, 255).to_u8,
          ((nz * inv * 0.5 + 0.5) * 255.0).round.clamp(0, 255).to_u8,
          (hv * 255.0).round.clamp(0, 255).to_u8)
      end
    end
    dst
  end

  # Extracts height from a packed alpha channel (0..1) and resets the albedo's alpha cleanly to opaque 255.
  def self.extract_packed_height(img : RGBA) : Array(Float64)
    w, h = img.width, img.height
    Array(Float64).new(w * h) do |i|
      p = i * 4
      hv = img.data[p + 3] / 255.0
      img.data[p + 3] = 255_u8
      hv
    end
  end

  def self.generate_normal_map(src : RGBA, strength : Float64 = 2.4, *, wrap : Bool = true) : RGBA
    w, h = src.width, src.height
    lum = Array(Float64).new(w * h) do |i|
      p = i * 4
      a = src.data[p + 3] / 255.0
      (0.299 * src.data[p] + 0.587 * src.data[p + 1] + 0.114 * src.data[p + 2]) / 255.0 * a
    end
    generate_normal_height_map(lum, w, h, strength, wrap: wrap)
  end

  def self.cutout_pixel_sprite(src : RGBA, *, white_thresh : Int32 = 228, sat_thresh : Int32 = 34, lacy : Bool = false) : RGBA
    w, h = src.width, src.height
    dst = RGBA.new(w, h, src.data.dup)
    bg = Slice(Bool).new(w * h, false)
    queue = Deque(Int32).new(w * 4)

    is_whiteish = ->(idx_px : Int32) do
      p = idx_px * 4
      r = dst.data[p].to_i; g = dst.data[p + 1].to_i; b = dst.data[p + 2].to_i
      hi = {r, g, b}.max; lo = {r, g, b}.min
      lo >= white_thresh && (hi - lo) <= sat_thresh
    end

    w.times do |x|
      [0, h - 1].each do |y|
        k = y * w + x
        if !bg[k] && is_whiteish.call(k)
          bg[k] = true; queue.push(k)
        end
      end
    end
    h.times do |y|
      [0, w - 1].each do |x|
        k = y * w + x
        if !bg[k] && is_whiteish.call(k)
          bg[k] = true; queue.push(k)
        end
      end
    end

    until queue.empty?
      k = queue.shift
      x = k % w; y = k // w
      { {x - 1, y}, {x + 1, y}, {x, y - 1}, {x, y + 1} }.each do |(nx, ny)|
        next if nx < 0 || nx >= w || ny < 0 || ny >= h
        nk = ny * w + nx
        next if bg[nk]
        if is_whiteish.call(nk)
          bg[nk] = true; queue.push(nk)
        end
      end
    end

    visited = Slice(Bool).new(w * h, false)
    (w * h).times do |start|
      next if bg[start] || visited[start]
      p = start * 4
      r = dst.data[p].to_i; g = dst.data[p + 1].to_i; b = dst.data[p + 2].to_i
      next unless {r, g, b}.min >= 244 && ({r, g, b}.max - {r, g, b}.min) <= 12
      pocket = [start]
      visited[start] = true
      q = Deque(Int32).new; q.push(start)
      until q.empty?
        cur = q.shift
        cx = cur % w; cy = cur // w
        { {cx - 1, cy}, {cx + 1, cy}, {cx, cy - 1}, {cx, cy + 1} }.each do |(nx, ny)|
          next if nx < 0 || nx >= w || ny < 0 || ny >= h
          nk = ny * w + nx
          next if bg[nk] || visited[nk]
          np = nk * 4
          nr = dst.data[np].to_i; ng = dst.data[np + 1].to_i; nb = dst.data[np + 2].to_i
          if {nr, ng, nb}.min >= 236 && ({nr, ng, nb}.max - {nr, ng, nb}.min) <= 20
            visited[nk] = true; pocket << nk; q.push(nk)
          end
        end
      end
      min_pocket = lacy ? 2 : 14
      if pocket.size >= min_pocket
        pure_count = pocket.count do |pk|
          pp = pk * 4
          dst.data[pp] >= 244 && dst.data[pp + 1] >= 244 && dst.data[pp + 2] >= 244
        end
        if pure_count.to_f64 / pocket.size >= (lacy ? 0.25 : 0.42)
          pocket.each { |pk| bg[pk] = true }
        end
      end
    end

    # Trim bright 1px halo adjacent to background
    extra_bg = [] of Int32
    h.times do |y|
      w.times do |x|
        k = y * w + x
        next if bg[k]
        p = k * 4
        r = dst.data[p].to_i; g = dst.data[p + 1].to_i; b = dst.data[p + 2].to_i
        next unless {r, g, b}.min >= 182 && ({r, g, b}.max - {r, g, b}.min) <= 48
        adj = { {x - 1, y}, {x + 1, y}, {x, y - 1}, {x, y + 1} }.any? do |(nx, ny)|
          nx >= 0 && nx < w && ny >= 0 && ny < h && bg[ny * w + nx]
        end
        extra_bg << k if adj
      end
    end
    extra_bg.each { |k| bg[k] = true }

    (w * h).times do |k|
      if bg[k]
        p = k * 4
        dst.data[p] = 0_u8; dst.data[p + 1] = 0_u8; dst.data[p + 2] = 0_u8; dst.data[p + 3] = 0_u8
      else
        dst.data[k * 4 + 3] = 255_u8
      end
    end
    dst
  end

  # Snaps any sprite or botanical prop cleanly onto a crisp pixel-art grid (bottom-anchored),
  # preserving hard pixel outlines and clean quantized color richness so foliage & props
  # match the exact HD-2D pixel-art aesthetic of the characters!
  def self.snap_pixel_sprite(src : RGBA, grid_size : Int32, *, pad : Int32 = 2, quantize : Bool = false,
                             soft_foliage : Bool = false, deink_passes : Int32 = 0) : RGBA
    w, h = src.width, src.height
    min_x = w; max_x = 0; min_y = h; max_y = 0
    h.times do |y|
      w.times do |x|
        if src.data[(y * w + x) * 4 + 3] > 128_u8
          min_x = x if x < min_x
          max_x = x if x > max_x
          min_y = y if y < min_y
          max_y = y if y > max_y
        end
      end
    end
    return RGBA.new(grid_size, grid_size) if max_x <= min_x || max_y <= min_y
    cw = max_x - min_x + 1
    ch = max_y - min_y + 1
    avail = (grid_size - pad * 2).to_f64
    scale = {avail / cw, avail / ch}.min
    nw = {(cw * scale).round.to_i, 1}.max
    nh = {(ch * scale).round.to_i, 1}.max
    ox = (grid_size - nw) // 2
    oy = grid_size - pad - nh

    dst = RGBA.new(grid_size, grid_size)
    nh.times do |y|
      sy0 = min_y + (y / scale).floor.to_i.clamp(0, ch - 1)
      sy1 = {min_y + ((y + 1) / scale).ceil.to_i, min_y + ch}.min
      nw.times do |x|
        sx0 = min_x + (x / scale).floor.to_i.clamp(0, cw - 1)
        sx1 = {min_x + ((x + 1) / scale).ceil.to_i, min_x + cw}.min
        if quantize
          # Area average opaque pixels for rich pixel-art foliage/props, threshold alpha at 42%
          sr = 0.0; sg = 0.0; sb = 0.0; op = 0; tot = 0
          (sy0...sy1).each do |sy|
            (sx0...sx1).each do |sx|
              c = src.get(sx, sy); tot += 1
              if c[3] > 128_u8
                sr += c[0]; sg += c[1]; sb += c[2]; op += 1
              end
            end
          end
          if tot > 0 && op.to_f64 / tot >= 0.42
            step = 255.0 / 16.0
            r = ((sr / op) / step).round * step
            g = ((sg / op) / step).round * step
            b = ((sb / op) / step).round * step
            dst.set(ox + x, oy + y, r.clamp(0.0, 255.0).to_u8, g.clamp(0.0, 255.0).to_u8, b.clamp(0.0, 255.0).to_u8, 255_u8)
          end
        else
          sy = min_y + ((y + 0.5) / scale).floor.to_i.clamp(0, ch - 1)
          sx = min_x + ((x + 0.5) / scale).floor.to_i.clamp(0, cw - 1)
          c = src.get(sx, sy)
          dst.set(ox + x, oy + y, c[0], c[1], c[2], 255_u8) if c[3] > 128_u8
        end
      end
    end

    # Soften overly harsh pure-black silhouette fringe on quantized foliage/botanical cutouts!
    # The source pixel art already carries dark borders (and high-res 176..224px leaf clusters carry
    # 2px-thick black ink rims). Trim pure-black outer ink rings on foliage and tint remaining dark
    # boundary pixels toward natural deep leaf hues (5x5 interior lookup) so greenery blends cleanly!
    if quantize
      # Stage 1: Trim outermost pure-black ink pixels touching transparency (1 pass for bushes/tufts, 2 for leaf_*)
      deink_passes.times do |pass_idx|
        thresh = pass_idx == 0 ? 0.175 : 0.135
        erode = [] of Tuple(Int32, Int32)
        grid_size.times do |y|
          grid_size.times do |x|
            c = dst.get(x, y)
            next if c[3] == 0_u8
            lum = (0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]) / 255.0
            next if lum >= thresh
            touches_trans = false
            { {-1, 0}, {1, 0}, {0, -1}, {0, 1} }.each do |(dx, dy)|
              nx = x + dx; ny = y + dy
              if nx < 0 || nx >= grid_size || ny < 0 || ny >= grid_size || dst.get(nx, ny)[3] == 0_u8
                touches_trans = true
                break
              end
            end
            erode << {x, y} if touches_trans
          end
        end
        erode.each { |(x, y)| dst.set(x, y, 0_u8, 0_u8, 0_u8, 0_u8) }
      end

      # Stage 1b: Remove isolated 1px whiskers/specks left behind after trimming dark ink borders
      if soft_foliage && deink_passes > 0
        2.times do
          specks = [] of Tuple(Int32, Int32)
          grid_size.times do |y|
            grid_size.times do |x|
              next if dst.get(x, y)[3] == 0_u8
              op4 = 0
              { {-1, 0}, {1, 0}, {0, -1}, {0, 1} }.each do |(dx, dy)|
                nx = x + dx; ny = y + dy
                if nx >= 0 && nx < grid_size && ny >= 0 && ny < grid_size && dst.get(nx, ny)[3] > 0_u8
                  op4 += 1
                end
              end
              specks << {x, y} if op4 <= 1
            end
          end
          specks.each { |(x, y)| dst.set(x, y, 0_u8, 0_u8, 0_u8, 0_u8) }
        end
      end

      # Stage 2: Lift & leaf-tint remaining dark silhouette pixels using a 5x5 interior color lookup
      tinted = [] of Tuple(Int32, Int32, UInt8, UInt8, UInt8)
      erode_spurs = [] of Tuple(Int32, Int32)
      lum_cap = soft_foliage ? 0.28 : 0.22
      rad = soft_foliage ? 2 : 1
      tint_scale = soft_foliage ? 0.70 : 0.62
      grid_size.times do |y|
        grid_size.times do |x|
          c = dst.get(x, y)
          next if c[3] == 0_u8
          lum = (0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]) / 255.0
          next if lum >= lum_cap
          trans_cnt = 0
          { {-1, 0}, {1, 0}, {0, -1}, {0, 1} }.each do |(dx, dy)|
            nx = x + dx; ny = y + dy
            if nx < 0 || nx >= grid_size || ny < 0 || ny >= grid_size || dst.get(nx, ny)[3] == 0_u8
              trans_cnt += 1
            end
          end
          next if trans_cnt == 0
          br = 0.0; bg = 0.0; bb = 0.0; wsum = 0.0; bcnt = 0
          (-rad..rad).each do |dy|
            (-rad..rad).each do |dx|
              next if dx == 0 && dy == 0
              nx = x + dx; ny = y + dy
              next if nx < 0 || nx >= grid_size || ny < 0 || ny >= grid_size
              nc = dst.get(nx, ny)
              next if nc[3] == 0_u8
              nlum = (0.299 * nc[0] + 0.587 * nc[1] + 0.114 * nc[2]) / 255.0
              if nlum > lum + 0.06
                wt = 1.0 / (dx * dx + dy * dy).to_f64
                br += nc[0] * wt; bg += nc[1] * wt; bb += nc[2] * wt; wsum += wt; bcnt += 1
              end
            end
          end
          if lum < 0.13 && trans_cnt >= 2 && bcnt <= 2
            erode_spurs << {x, y}
          elsif wsum > 0.0
            nr = ((br / wsum) * tint_scale).clamp(c[0].to_f64, 224.0).to_u8
            ng = ((bg / wsum) * (tint_scale + 0.03)).clamp(c[1].to_f64, 224.0).to_u8
            nb = ((bb / wsum) * (tint_scale - 0.02)).clamp(c[2].to_f64, 224.0).to_u8
            tinted << {x, y, nr, ng, nb}
          end
        end
      end
      erode_spurs.each { |(x, y)| dst.set(x, y, 0_u8, 0_u8, 0_u8, 0_u8) }
      tinted.each { |(x, y, r, g, b)| dst.set(x, y, r, g, b, 255_u8) if dst.get(x, y)[3] > 0_u8 }
    end
    dst
  end

  # Snaps a group of frames from the SAME source spritesheet onto a uniform pixel-art canvas so that
  # the sheet's median sprite height maps to `target_h` (e.g. 66px inside 72x72). This guarantees
  # pixel-identical character height, head size, staff height, and foot baseline across ALL 4 directions
  # even when different sheets have different cell dimensions (1x4 turnaround vs 2x3 vs 2x4 vs 2x5),
  # while preserving natural 1px stride bobbing inside each walk cycle!
  def self.snap_sheet_group(cuts : Array(RGBA), grid_size : Int32, *, target_h : Float64 = 66.0, pad : Int32 = 2) : Array(RGBA)
    # Remove tiny disconnected JPEG dust specks (< 40px area) so stray dots never shift sprite bounds!
    cuts.each do |src|
      w, h = src.width, src.height
      visited = Array(Bool).new(w * h, false)
      q = Deque(Int32).new
      h.times do |y|
        w.times do |x|
          k0 = y * w + x
          next if visited[k0] || src.data[k0 * 4 + 3] <= 128_u8
          comp = [] of Int32
          visited[k0] = true; q.push(k0); comp << k0
          until q.empty?
            k = q.shift
            kx = k % w; ky = k // w
            { {kx - 1, ky}, {kx + 1, ky}, {kx, ky - 1}, {kx, ky + 1} }.each do |(nx, ny)|
              next if nx < 0 || nx >= w || ny < 0 || ny >= h
              nk = ny * w + nx
              next if visited[nk] || src.data[nk * 4 + 3] <= 128_u8
              visited[nk] = true; q.push(nk); comp << nk
            end
          end
          if comp.size < 40
            comp.each { |ck| src.data[ck * 4 + 3] = 0_u8 }
          end
        end
      end
    end

    bounds = cuts.map do |src|
      w, h = src.width, src.height
      min_x = w; max_x = -1; min_y = h; max_y = -1
      sum_x = 0.0; cnt = 0
      h.times do |y|
        w.times do |x|
          if src.data[(y * w + x) * 4 + 3] > 128_u8
            min_x = x if x < min_x
            max_x = x if x > max_x
            min_y = y if y < min_y
            max_y = y if y > max_y
            sum_x += x
            cnt += 1
          end
        end
      end
      cx = cnt > 0 ? (sum_x / cnt) : (w * 0.5)
      {min_x, max_x, min_y, max_y, cx}
    end

    heights = [] of Int32
    max_w = 1
    max_h = 1
    bounds.each do |(min_x, max_x, min_y, max_y, _)|
      next if max_x < min_x || max_y < min_y
      cw = max_x - min_x + 1
      ch = max_y - min_y + 1
      heights << ch
      max_w = cw if cw > max_w
      max_h = ch if ch > max_h
    end

    sorted_h = heights.sort
    ref_h = sorted_h.empty? ? 1.0 : sorted_h[sorted_h.size // 2].to_f64
    avail = (grid_size - pad * 2).to_f64
    scale = {target_h / ref_h, avail / max_w, avail / max_h}.min

    cuts.map_with_index do |src, idx|
      min_x, max_x, min_y, max_y, cx = bounds[idx]
      next RGBA.new(grid_size, grid_size) if max_x < min_x || max_y < min_y
      cw = max_x - min_x + 1
      ch = max_y - min_y + 1
      nw = {(cw * scale).round.to_i, 1}.max
      nh = {(ch * scale).round.to_i, 1}.max
      mass_local = (cx - min_x) * scale
      ox = (grid_size * 0.5 - mass_local).round.to_i.clamp(pad, {grid_size - pad - nw, pad}.max)
      oy = grid_size - pad - nh

      dst = RGBA.new(grid_size, grid_size)
      nh.times do |y|
        sy = min_y + ((y + 0.5) / scale).floor.to_i.clamp(0, ch - 1)
        nw.times do |x|
          sx = min_x + ((x + 0.5) / scale).floor.to_i.clamp(0, cw - 1)
          c = src.get(sx, sy)
          dst.set(ox + x, oy + y, c[0], c[1], c[2], 255_u8) if c[3] > 128_u8
        end
      end
      dst
    end
  end

  # Renders a zoomed contact sheet of sprite rows (rows x cols) on a clean subtle grid for visual QA.
  def self.write_contact_sheet(rows : Array(Array(RGBA)), path : String, *, zoom : Int32 = 3, gap : Int32 = 6) : Nil
    return if rows.empty? || rows[0].empty?
    max_sw = rows.max_of { |row| row.max_of(&.width) }
    max_sh = rows.max_of { |row| row.max_of(&.height) }
    cell_w = max_sw * zoom
    cell_h = max_sh * zoom
    n_rows = rows.size
    n_cols = rows.max_of(&.size)
    out_w = n_cols * (cell_w + gap) + gap
    out_h = n_rows * (cell_h + gap) + gap
    sheet = RGBA.new(out_w, out_h)
    out_h.times do |y|
      out_w.times do |x|
        sheet.set(x, y, 224_u8, 228_u8, 234_u8, 255_u8)
      end
    end
    rows.each_with_index do |row, r|
      row.each_with_index do |spr, c|
        bx = gap + c * (cell_w + gap)
        by = gap + r * (cell_h + gap)
        ox = (max_sw - spr.width) // 2
        oy = max_sh - spr.height
        cell_h.times do |py|
          cell_w.times do |px|
            chk = (((px // 12) + (py // 12)) & 1) == 0 ? 245_u8 : 235_u8
            sheet.set(bx + px, by + py, chk, chk, chk, 255_u8)
            sx = px // zoom - ox
            sy = py // zoom - oy
            next if sx < 0 || sx >= spr.width || sy < 0 || sy >= spr.height
            col = spr.get(sx, sy)
            sheet.set(bx + px, by + py, col[0], col[1], col[2], 255_u8) if col[3] > 128_u8
          end
        end
      end
    end
    write_png(sheet, path)
  end

  def self.extract_portrait(sprite : RGBA, cx_frac : Float64, cy_frac : Float64, box_frac : Float64, out_size : Int32 = 32) : RGBA
    size = (sprite.width * box_frac).round.to_i.clamp(8, sprite.width)
    x0 = (sprite.width * cx_frac - size / 2.0).round.to_i.clamp(0, sprite.width - size)
    y0 = (sprite.height * cy_frac - size / 2.0).round.to_i.clamp(0, sprite.height - size)
    dst = RGBA.new(out_size, out_size)
    out_size.times do |y|
      sy = y0 + (y * size) // out_size
      out_size.times do |x|
        sx = x0 + (x * size) // out_size
        c = sprite.get(sx, sy)
        dst.set(x, y, c[0], c[1], c[2], c[3])
      end
    end
    dst
  end

  # Procedural fine-detailed 128x128 de-lit architectural, bark & prop textures WITH SUBTLE
  # PHYSICAL HEIGHT MAPS & TANGENT-SPACE NORMAL MAPS (RGBA = Nx, Ny, Nz, Height)!
  def self.generate_trim_textures : Nil
    sz = 128
    # 1. Weathered dark teak timber grain (128x128) + crisp fine plank-seam height/normal map
    timber = RGBA.new(sz, sz)
    timber_h = Array(Float64).new(sz * sz, 0.5)
    sz.times do |y|
      sz.times do |x|
        plank = (y // 32)
        ly = y % 32
        seam = (ly == 0 || ly == 1)
        bevel = (ly == 2 || ly == 31)
        grain = ::Math.sin((x + plank * 33) * 0.22 + ::Math.sin(y * 0.30) * 1.4) * 0.65 +
                ::Math.sin(x * 0.55 + y * 0.14 + plank * 7) * 0.35
        base = seam ? 0.82 : (0.94 + 0.055 * grain)
        timber.set(x, y, (98 * base).clamp(28, 255).to_u8, (64 * base).clamp(20, 255).to_u8, (38 * base).clamp(14, 255).to_u8, 255_u8)
        timber_h[y * sz + x] = seam ? 0.16 : (bevel ? 0.56 : (0.76 + 0.14 * grain))
      end
    end
    write_png(timber, File.join(OUT_DIR, "timber_dark.png"))
    write_png(generate_normal_height_map(timber_h, sz, sz, 2.0), File.join(OUT_DIR, "timber_dark_normal.png"))

    # 2. Striped handwoven awnings (teal & coral, 128x128) with fine cloth weave & gentle scalloped folds
    [
      {"awning_teal",  {34, 132, 138}, {238, 224, 194}},
      {"awning_coral", {198, 78, 56},  {242, 226, 196}},
    ].each do |(name, c1, c2)|
      img = RGBA.new(sz, sz)
      heights = Array(Float64).new(sz * sz, 0.5)
      sz.times do |y|
        sz.times do |x|
          stripe = ((x // 16) % 2 == 0)
          col = stripe ? c1 : c2
          weave = ((x + y) % 2 == 0) ? 1.018 : 0.982
          thread = 1.0 + 0.015 * ::Math.sin(y * 0.85)
          img.set(x, y,
            (col[0] * weave * thread).clamp(0, 255).to_u8,
            (col[1] * weave * thread).clamp(0, 255).to_u8,
            (col[2] * weave * thread).clamp(0, 255).to_u8, 255_u8)
          rib = (x % 16 == 0) ? -0.10 : 0.0
          fold = 0.55 + 0.18 * ::Math.sin(x * 0.196) + 0.10 * ::Math.sin(y * 0.15) + (((x + y) % 2 == 0) ? 0.03 : -0.03) + rib
          heights[y * sz + x] = fold.clamp(0.10, 0.96)
        end
      end
      write_png(img, File.join(OUT_DIR, "#{name}.png"))
      write_png(generate_normal_height_map(heights, sz, sz, 1.4), File.join(OUT_DIR, "#{name}_normal.png"))
    end

    # 3. Aegean cobalt-blue louvered wooden shutter (128x128) — fine slanted louver slats!
    shutter = RGBA.new(sz, sz)
    shutter_h = Array(Float64).new(sz * sz, 0.5)
    sz.times do |y|
      sz.times do |x|
        frame = (x < 9 || x >= 119 || y < 9 || y >= 119 || (x >= 60 && x <= 67))
        ly = y % 10
        slat_gap = (ly == 0 || ly == 1)
        grain = 0.985 + 0.02 * ::Math.sin(x * 0.32 + y * 0.09)
        shade = (frame ? 0.97 : (slat_gap ? 0.80 : 1.00)) * grain
        shutter.set(x, y, (46 * shade).clamp(0, 255).to_u8, (112 * shade).clamp(0, 255).to_u8, (184 * shade).clamp(0, 255).to_u8, 255_u8)
        shutter_h[y * sz + x] = frame ? 0.90 : (slat_gap ? 0.18 : (0.32 + ly * 0.068))
      end
    end
    write_png(shutter, File.join(OUT_DIR, "cobalt_shutter.png"))
    write_png(generate_normal_height_map(shutter_h, sz, sz, 2.2), File.join(OUT_DIR, "cobalt_shutter_normal.png"))

    # 4. Crisp weathered cream sailcloth (128x128) with fine stitched panel ribs & cloth billow relief
    sail = RGBA.new(sz, sz)
    sail_h = Array(Float64).new(sz * sz, 0.5)
    sz.times do |y|
      sz.times do |x|
        seam = (y % 32 == 0 || x % 64 == 0)
        stitch = (y % 32 == 2 && (x % 4 < 2))
        weave = ((x + y) % 2 == 0) ? 1.012 : 0.988
        k = seam ? 0.90 : (stitch ? 0.94 : weave)
        sail.set(x, y, (238 * k).clamp(0, 255).to_u8, (224 * k).clamp(0, 255).to_u8, (196 * k).clamp(0, 255).to_u8, 255_u8)
        sail_h[y * sz + x] = seam ? 0.30 : (0.64 + 0.12 * ::Math.sin((y % 32) * 0.098) + (((x + y) % 2 == 0) ? 0.04 : -0.04))
      end
    end
    write_png(sail, File.join(OUT_DIR, "sailcloth.png"))
    write_png(generate_normal_height_map(sail_h, sz, sz, 1.3), File.join(OUT_DIR, "sailcloth_normal.png"))

    # 5. Oak Barrel Staves with Forged Iron Hoops & Rivets (128x128)
    barrel = RGBA.new(sz, sz)
    barrel_h = Array(Float64).new(sz * sz, 0.5)
    sz.times do |y|
      hoop = (y >= 22 && y <= 30) || (y >= 96 && y <= 104)
      hoop_mid = (y >= 25 && y <= 27) || (y >= 99 && y <= 101)
      sz.times do |x|
        if hoop
          rivet = ((x % 32 - 8).abs <= 1 && hoop_mid)
          v = rivet ? 1.12 : 0.94
          barrel.set(x, y, (62 * v).clamp(0, 255).to_u8, (66 * v).clamp(0, 255).to_u8, (76 * v).clamp(0, 255).to_u8, 255_u8)
          barrel_h[y * sz + x] = rivet ? 0.96 : (hoop_mid ? 0.84 : 0.72)
        else
          stave = (x // 16)
          lx = x % 16
          seam = (lx == 0)
          grain = ::Math.sin((y + stave * 29) * 0.28 + ::Math.sin(x * 0.45) * 1.1) * 0.65 +
                  ::Math.cos(y * 0.62 - x * 0.18) * 0.35
          stave_tint = (stave % 3 == 0) ? 1.05 : ((stave % 3 == 1) ? 0.95 : 1.00)
          k = (seam ? 0.80 : (0.96 + 0.045 * grain)) * stave_tint
          barrel.set(x, y, (152 * k).clamp(0, 255).to_u8, (102 * k).clamp(0, 255).to_u8, (60 * k).clamp(0, 255).to_u8, 255_u8)
          arch = ::Math.sin((lx / 16.0) * ::Math::PI)
          barrel_h[y * sz + x] = seam ? 0.16 : (0.38 + 0.28 * arch + 0.05 * grain)
        end
      end
    end
    write_png(barrel, File.join(OUT_DIR, "barrel_staves.png"))
    write_png(generate_normal_height_map(barrel_h, sz, sz, 2.0), File.join(OUT_DIR, "barrel_staves_normal.png"))

    # 6. Cross-Braced Wooden Cargo Crate (128x128) — fine wood planks, frame & nails
    crate = RGBA.new(sz, sz)
    crate_h = Array(Float64).new(sz * sz, 0.5)
    sz.times do |y|
      sz.times do |x|
        border = (x < 14 || x >= 114 || y < 14 || y >= 114)
        diag = ((x - y).abs < 7) && !border
        plank_seam = (!border && !diag && (y % 22 == 0))
        nail = (((x - 7).abs <= 1 || (x - 120).abs <= 1) && ((y - 7).abs <= 1 || (y - 120).abs <= 1))
        grain = ::Math.sin((x + y * 0.2) * 0.28) * 0.035 + ::Math.cos(x * 0.65 - y * 0.12) * 0.02
        if nail
          crate.set(x, y, 68_u8, 70_u8, 80_u8, 255_u8)
          crate_h[y * sz + x] = 0.95
        else
          k = border ? (1.03 + grain) : (diag ? (0.99 + grain) : (plank_seam ? 0.82 : (0.94 + grain)))
          crate.set(x, y, (176 * k).clamp(0, 255).to_u8, (130 * k).clamp(0, 255).to_u8, (80 * k).clamp(0, 255).to_u8, 255_u8)
          crate_h[y * sz + x] = border ? 0.84 : (diag ? 0.74 : (plank_seam ? 0.18 : (0.48 + grain * 1.4)))
        end
      end
    end
    write_png(crate, File.join(OUT_DIR, "crate_wood.png"))
    write_png(generate_normal_height_map(crate_h, sz, sz, 2.0), File.join(OUT_DIR, "crate_wood_normal.png"))

    # 7. Mediterranean Terracotta Clay Amphora / Planter (128x128) + fine potter's wheel lines
    pot = RGBA.new(sz, sz)
    pot_h = Array(Float64).new(sz * sz, 0.5)
    sz.times do |y|
      band = (y >= 44 && y <= 56)
      sz.times do |x|
        w = (::Math.sin(x * 0.196) * 3.4).round.to_i
        if band && (y - (50 + w)).abs <= 2
          pot.set(x, y, 232_u8, 214_u8, 178_u8, 255_u8)
          pot_h[y * sz + x] = 0.80
        else
          clay = 0.96 + 0.035 * ::Math.sin(x * 0.16 + y * 0.22) + 0.015 * ::Math.sin(y * 0.75)
          pot.set(x, y, (194 * clay).clamp(0, 255).to_u8, (106 * clay).clamp(0, 255).to_u8, (70 * clay).clamp(0, 255).to_u8, 255_u8)
          pot_h[y * sz + x] = 0.52 + 0.12 * ::Math.sin(y * 0.45) + 0.06 * ::Math.sin(x * 0.2 + y * 0.3)
        end
      end
    end
    write_png(pot, File.join(OUT_DIR, "terracotta_pot.png"))
    write_png(generate_normal_height_map(pot_h, sz, sz, 1.3), File.join(OUT_DIR, "terracotta_pot_normal.png"))

    # 8. Woven Rattan Basket Weave (128x128) — fine over/under woven reed strands
    basket = RGBA.new(sz, sz)
    basket_h = Array(Float64).new(sz * sz, 0.5)
    sz.times do |y|
      sz.times do |x|
        cell = (((x // 8) + (y // 8)) % 2 == 0)
        lx = x % 8; ly = y % 8
        edge = (lx == 0 || ly == 0)
        k = edge ? 0.86 : (cell ? 1.03 : 0.95)
        basket.set(x, y, (188 * k).clamp(0, 255).to_u8, (144 * k).clamp(0, 255).to_u8, (86 * k).clamp(0, 255).to_u8, 255_u8)
        arch = cell ? ::Math.sin((lx / 8.0) * ::Math::PI) : ::Math.sin((ly / 8.0) * ::Math::PI)
        basket_h[y * sz + x] = edge ? 0.22 : (0.40 + 0.42 * arch)
      end
    end
    write_png(basket, File.join(OUT_DIR, "woven_basket.png"))
    write_png(generate_normal_height_map(basket_h, sz, sz, 2.0), File.join(OUT_DIR, "woven_basket_normal.png"))

    # 9. Forged Coastal Wrought Iron (128x128) + fine hammered dimple texture
    iron = RGBA.new(sz, sz)
    iron_h = Array(Float64).new(sz * sz, 0.5)
    sz.times do |y|
      sz.times do |x|
        d = ::Math.sin(x * 0.32 + ::Math.cos(y * 0.26) * 1.5) * 0.65 + ::Math.cos(x * 0.65 - y * 0.52) * 0.35
        m = 0.94 + 0.06 * d
        iron.set(x, y, (58 * m).clamp(0, 255).to_u8, (62 * m).clamp(0, 255).to_u8, (74 * m).clamp(0, 255).to_u8, 255_u8)
        iron_h[y * sz + x] = (0.55 + 0.22 * d).clamp(0.14, 0.92)
      end
    end
    write_png(iron, File.join(OUT_DIR, "iron_dark.png"))
    write_png(generate_normal_height_map(iron_h, sz, sz, 1.5), File.join(OUT_DIR, "iron_dark_normal.png"))

    # 10. Fine-Detailed Ringed Tropical Palm Bark (128x128) — delicate fibrous leaf-scar rings!
    bark_t = RGBA.new(sz, sz)
    bark_t_h = Array(Float64).new(sz * sz, 0.5)
    sz.times do |y|
      sz.times do |x|
        wy = (y + ::Math.sin(x * 0.098) * 1.4 + ::Math.cos(x * 0.245) * 0.5) % 14.0
        wy += 14.0 if wy < 0.0
        ring_id = (y // 14)
        fiber = ::Math.sin(x * 0.42 + ring_id * 1.9) * 0.45 +
                ::Math.cos(x * 0.95 - y * 0.18) * 0.35 +
                ::Math.sin(x * 1.75 + y * 0.32) * 0.20
        scar_tint = (wy < 1.8) ? 0.87 : (wy < 3.6 ? 1.03 : 1.0)
        k = (0.95 + 0.065 * fiber) * scar_tint
        bark_t.set(x, y, (124 * k).clamp(32, 255).to_u8, (92 * k).clamp(26, 255).to_u8, (64 * k).clamp(20, 255).to_u8, 255_u8)
        # Subtle natural palm leaf-scar step (clean tactile rings without looking deeply gouged!)
        ridge = if wy < 2.0
                  0.26 + (wy / 2.0) * 0.16
                elsif wy < 4.4
                  0.42 + ((wy - 2.0) / 2.4) * 0.42
                else
                  0.84 - ((wy - 4.4) / 9.6) * 0.38
                end
        bark_t_h[y * sz + x] = (ridge + fiber * 0.08).clamp(0.12, 0.94)
      end
    end
    write_png(bark_t, File.join(OUT_DIR, "bark_tropical.png"))
    write_png(generate_normal_height_map(bark_t_h, sz, sz, 1.15), File.join(OUT_DIR, "bark_tropical_normal.png"))

    # 11. Fine-Detailed Gnarled Mediterranean Silver-Olive Bark (128x128)
    bark_o = RGBA.new(sz, sz)
    bark_o_h = Array(Float64).new(sz * sz, 0.5)
    sz.times do |y|
      sz.times do |x|
        r1 = ::Math.sin((x + ::Math.sin(y * 0.098) * 5.0) * 0.34)
        r2 = ::Math.cos((x * 0.68 - ::Math.cos(y * 0.147) * 3.8))
        r3 = ::Math.sin(x * 1.25 + y * 0.22)
        ridge = 0.52 * r1 + 0.30 * r2 + 0.18 * r3
        k = 0.93 + 0.09 * ridge
        bark_o.set(x, y, (122 * k).clamp(32, 255).to_u8, (112 * k).clamp(30, 255).to_u8, (96 * k).clamp(26, 255).to_u8, 255_u8)
        bark_o_h[y * sz + x] = (0.52 + 0.32 * ridge).clamp(0.12, 0.92)
      end
    end
    write_png(bark_o, File.join(OUT_DIR, "bark_olive.png"))
    write_png(generate_normal_height_map(bark_o_h, sz, sz, 1.10), File.join(OUT_DIR, "bark_olive_normal.png"))

    # 12. Painterly Leaf-Cluster Foliage (64x64)
    [
      {"foliage_emerald", [
        {32_u8, 66_u8, 46_u8}, {48_u8, 96_u8, 52_u8}, {78_u8, 134_u8, 60_u8}, {116_u8, 162_u8, 74_u8},
      ]},
      {"foliage_olive", [
        {42_u8, 56_u8, 44_u8}, {64_u8, 82_u8, 58_u8}, {94_u8, 112_u8, 76_u8}, {128_u8, 144_u8, 102_u8},
      ]},
    ].each do |(fname, pal)|
      img = RGBA.new(64, 64)
      64.times { |y| 64.times { |x| img.set(x, y, pal[0][0], pal[0][1], pal[0][2], 255_u8) } }
      rng = Random.new(fname == "foliage_emerald" ? 4201 : 7309)
      [{pal[1], 62, 4..6}, {pal[2], 58, 3..5}, {pal[3], 36, 2..3}].each do |(col, count, rad_range)|
        count.times do
          cx = rng.rand(64); cy = rng.rand(64)
          rx = rng.rand(rad_range); ry = {rx - rng.rand(0..1), 2}.max
          (-ry..ry).each do |dy|
            (-rx..rx).each do |dx|
              next if (dx * dx).to_f64 / (rx * rx) + (dy * dy).to_f64 / (ry * ry) > 1.05
              c = (dy == ry && col != pal[1]) ? pal[1] : col
              img.set((cx + dx) % 64, (cy + dy) % 64, c[0], c[1], c[2], 255_u8)
            end
          end
        end
      end
      write_png(img, File.join(OUT_DIR, "#{fname}.png"))
    end

    # 13. High-Resolution Painted Ancient Banyan Bark (512x512!): braided woody aerial roots,
    #     crisp flaky bark plates, fine lichen flecks & subtle emerald crevice moss!
    banyan_raw = load_image(File.join(BRAIN_DIR, "banyan_bark_seamless_1795935694888.jpg"))
    # Crop one clean periodic tile (50%x50%) and process at razor-sharp 512x512 with subtle natural relief!
    banyan_tile = crop(banyan_raw, 0, 0, banyan_raw.width // 2, banyan_raw.height // 2)
    banyan_pix = pixelize_surface(banyan_tile, 512, levels: 64, val_lo: 0.28, val_hi: 0.78,
      sh_rgb: {68.0, 50.0, 38.0}, mid_rgb: {122.0, 90.0, 62.0}, hi_rgb: {174.0, 138.0, 102.0},
      ramp_mix: 0.34, sat_boost: 1.06, tile_var: 0.025)
    banyan_tiled = make_seamless(banyan_pix, 0.10)
    banyan_h = smooth_heights(extract_packed_height(banyan_tiled), 512, 512, wrap: true)
    write_png(banyan_tiled, File.join(OUT_DIR, "bark_banyan.png"))
    write_png(generate_normal_height_map(banyan_h, 512, 512, 0.95, wrap: true), File.join(OUT_DIR, "bark_banyan_normal.png"))

    # 13B. Seasoned Cylindrical Bamboo Post Culm (128x256): golden-olive bamboo stalks with fine
    #      vertical fibers, dark ringed node knuckles, cream sheath rims & rattan joint lashings!
    bw = 128; bh = 256
    bpost = RGBA.new(bw, bh)
    bpost_h = Array(Float64).new(bw * bh, 0.5)
    bh.times do |y|
      # 4 bamboo internode segments along height (period = 64px)
      seg_y = y % 64
      seg_id = y // 64
      # Subtle color variation between individual internode segments
      seg_tone = 0.96 + 0.04 * ::Math.sin(seg_id * 2.1 + 0.4)
      bw.times do |x|
        # Fine vertical bamboo vascular fibers + subtle natural mottling
        fib = ::Math.sin(x * 0.95 + seg_id * 1.7) * 0.40 +
              ::Math.cos(x * 2.10 - y * 0.06) * 0.32 +
              ::Math.sin(x * 3.85 + seg_id * 0.9) * 0.28
        mottle = ::Math.sin(x * 0.147 + y * 0.098) * 0.5 + ::Math.cos(x * 0.295 - y * 0.147) * 0.5
        # Bamboo node knuckle centered at seg_y = 0..6 (dark groove + twin raised cream-tan rings!)
        d_node = {seg_y, 64 - seg_y}.min
        if d_node <= 1
          # Recessed dark node seam
          bpost.set(x, y, (86 * seg_tone).to_u8, (76 * seg_tone).to_u8, (42 * seg_tone).to_u8, 255_u8)
          bpost_h[y * bw + x] = 0.16
        elsif d_node <= 4
          # Raised pale golden-cream node ridge ring
          ring_hi = 1.07 + 0.03 * fib
          bpost.set(x, y, (194 * ring_hi * seg_tone).clamp(0, 255).to_u8,
            (176 * ring_hi * seg_tone).clamp(0, 255).to_u8, (112 * ring_hi * seg_tone).clamp(0, 255).to_u8, 255_u8)
          bpost_h[y * bw + x] = 0.90
        elsif d_node <= 6
          # Subtle shaded lip tapering back onto the culm shaft
          lip = 0.89 + 0.03 * fib
          bpost.set(x, y, (148 * lip * seg_tone).clamp(0, 255).to_u8,
            (136 * lip * seg_tone).clamp(0, 255).to_u8, (76 * lip * seg_tone).clamp(0, 255).to_u8, 255_u8)
          bpost_h[y * bw + x] = 0.62
        else
          # Main seasoned golden-olive bamboo culm wall with subtle greenish-gold warmth
          k = (0.97 + 0.055 * fib + 0.03 * mottle) * seg_tone
          r = (166 * k).clamp(32, 255).to_u8
          g = (154 * k).clamp(32, 255).to_u8
          b = (86  * k).clamp(24, 255).to_u8
          bpost.set(x, y, r, g, b, 255_u8)
          bpost_h[y * bw + x] = (0.50 + 0.10 * fib + 0.04 * mottle).clamp(0.18, 0.86)
        end
      end
    end
    write_png(bpost, File.join(OUT_DIR, "bamboo_post.png"))
    write_png(generate_normal_height_map(bpost_h, bw, bh, 1.35), File.join(OUT_DIR, "bamboo_post_normal.png"))

    # 14. Fine-Detailed Knotted Fishing Net Cutout (128x128 RGBA)
    net = RGBA.new(sz, sz)
    sz.times do |y|
      sz.times do |x|
        d1 = ((x + y) % 14)
        d2 = (((x - y) % 14 + 14) % 14)
        border = (y < 6 || y >= 122)
        knot = (d1 <= 1 && d2 <= 1)
        rope = border || d1 == 0 || d2 == 0
        if rope
          k = knot ? 0.78 : (border ? 0.92 : 1.04)
          net.set(x, y, (186 * k).clamp(0, 255).to_u8, (164 * k).clamp(0, 255).to_u8, (124 * k).clamp(0, 255).to_u8, 255_u8)
        end
      end
    end
    write_png(net, File.join(OUT_DIR, "fishing_net.png"))

    # 15. Fine-Detailed Coconut Palm Frond Blade Cutout (128x128 RGBA) — delicate feathered leaflets!
    frond = RGBA.new(sz, sz)
    sz.times do |y|
      fy = y / (sz - 1).to_f64
      half_w = (54.0 * ::Math.sin(fy * ::Math::PI) ** 0.72).clamp(3.0, 56.0)
      sz.times do |x|
        dx = (x - 63.5).abs
        if dx <= 2.6 && fy < 0.95
          frond.set(x, y, (112 + fy * 30).to_u8, (132 + fy * 28).to_u8, (64 + fy * 16).to_u8, 255_u8)
        elsif dx <= half_w
          slot = ((y + dx * 0.56) % 7.5)
          tip_gap = dx > half_w * 0.62 ? 2.4 : 1.4
          if slot > tip_gap
            vein = ((slot - tip_gap) < 1.2) ? 1.06 : 0.97
            shade = (0.76 + 0.24 * (1.0 - dx / {half_w, 1.0}.max) + 0.14 * (1.0 - fy)) * vein
            r = (66 * shade).clamp(24, 255).to_u8
            g = (126 * shade).clamp(44, 255).to_u8
            b = (60 * shade).clamp(24, 255).to_u8
            frond.set(x, y, r, g, b, 255_u8)
          end
        end
      end
    end
    write_png(frond, File.join(OUT_DIR, "palm_frond.png"))
  end

  def self.blit_quad(dst : RGBA, src : RGBA, ox : Int32, oy : Int32) : Nil
    src.height.times do |y|
      src.width.times do |x|
        c = src.get(x, y)
        dst.set(ox + x, oy + y, c[0], c[1], c[2], c[3])
      end
    end
  end

  def self.generate_terrain_atlases : Nil
    sand   = load_image(File.join(OUT_DIR, "coral_sand.png"))
    grass  = load_image(File.join(OUT_DIR, "tropical_grass.png"))
    cliff  = load_image(File.join(OUT_DIR, "coral_cliff.png"))
    plaza  = load_image(File.join(OUT_DIR, "limestone_plaza.png"))
    sand_n  = load_image(File.join(OUT_DIR, "coral_sand_normal.png"))
    grass_n = load_image(File.join(OUT_DIR, "tropical_grass_normal.png"))
    cliff_n = load_image(File.join(OUT_DIR, "coral_cliff_normal.png"))
    plaza_n = load_image(File.join(OUT_DIR, "limestone_plaza_normal.png"))
    q = sand.width # 240px per terrain quadrant -> 480x480 crisp fine-detail terrain atlas!

    # 1. Baloa Packed Shell-Earth Footpath (240x240) with fine pebbles & compacted earth grain
    baloa_dirt = RGBA.new(q, q)
    baloa_dirt_h = Array(Float64).new(q * q, 0.5)
    q.times do |y|
      q.times do |x|
        s = sand.get(x, y)
        c = cliff.get((x + 53) % q, (y + 109) % q)
        sn = sand_n.get(x, y)[3] / 255.0
        cn = cliff_n.get((x + 53) % q, (y + 109) % q)[3] / 255.0
        peb_cell = ((x // 9) &* 73) ^ ((y // 9) &* 137)
        px = (x % 9) - 4.0; py = (y % 9) - 4.0
        pr2 = px * px + py * py
        pebble_h = ((peb_cell & 7) == 0 && pr2 < 9.0) ? (0.30 * (1.0 - pr2 / 10.0)) : 0.0
        clod = 0.11 * ::Math.sin(x * 0.11 + ::Math.cos(y * 0.09) * 1.4) + 0.07 * ::Math.cos(y * 0.14 - x * 0.06)
        pebble_col = pebble_h > 0.10 ? 1.06 : 1.0
        r = ((s[0] * 0.44 + c[0] * 0.44 + 14) * 0.88 * pebble_col).clamp(0, 255).to_u8
        g = ((s[1] * 0.42 + c[1] * 0.42 + 10) * 0.80 * pebble_col).clamp(0, 255).to_u8
        b = ((s[2] * 0.36 + c[2] * 0.36 + 4)  * 0.70 * pebble_col).clamp(0, 255).to_u8
        baloa_dirt.set(x, y, r, g, b, 255_u8)
        baloa_dirt_h[y * q + x] = (0.38 + 0.20 * sn + 0.20 * cn + clod + pebble_h).clamp(0.08, 0.94)
      end
    end
    baloa_dirt_n = generate_normal_height_map(baloa_dirt_h, q, q, 1.00)

    # Pack 2x2 Baloa Terrain Atlas (480x480 albedo + packed normal/height!)
    atlas_baloa = RGBA.new(q * 2, q * 2)
    blit_quad(atlas_baloa, sand, 0, 0)
    blit_quad(atlas_baloa, grass, q, 0)
    blit_quad(atlas_baloa, baloa_dirt, 0, q)
    blit_quad(atlas_baloa, cliff, q, q)
    write_png(atlas_baloa, File.join(OUT_DIR, "atlas_baloa.png"))

    atlas_baloa_n = RGBA.new(q * 2, q * 2)
    blit_quad(atlas_baloa_n, sand_n, 0, 0)
    blit_quad(atlas_baloa_n, grass_n, q, 0)
    blit_quad(atlas_baloa_n, baloa_dirt_n, 0, q)
    blit_quad(atlas_baloa_n, cliff_n, q, q)
    write_png(atlas_baloa_n, File.join(OUT_DIR, "atlas_baloa_normal.png"))

    # 2. Solis Mediterranean Coastal Grass & Wild Thyme (240x240)
    med_grass = RGBA.new(q, q)
    q.times do |y|
      q.times do |x|
        g0 = grass.get(x, y)
        s0 = sand.get((x + 67) % q, (y + 31) % q)
        lav = ((x // 2 * 37 ^ y // 2 * 19) & 127) == 0
        gold = ((x // 2 * 23 ^ y // 2 * 41) & 127) == 17
        r = (g0[0] * 0.62 + s0[0] * 0.34 + (lav ? 22 : (gold ? 18 : 0))).clamp(0, 255).to_u8
        g = (g0[1] * 0.70 + s0[1] * 0.24 + (lav ? 0 : (gold ? 10 : 0))).clamp(0, 255).to_u8
        b = (g0[2] * 0.56 + s0[2] * 0.20 + (lav ? 34 : 0)).clamp(0, 255).to_u8
        med_grass.set(x, y, r, g, b, 255_u8)
      end
    end

    # 3. Solis Sun-Baked Sandy-Ochre Mediterranean Dirt Footpath (240x240)
    med_dirt = RGBA.new(q, q)
    q.times do |y|
      q.times do |x|
        s0 = sand.get(x, y)
        p0 = plaza.get((x + 89) % q, (y + 47) % q)
        c0 = cliff.get((x + 19) % q, (y + 121) % q)
        grain = (((x * 17 ^ y * 23) & 31) == 0) ? 0.93 : ((((x * 11 + y * 29) & 63) == 0) ? 1.07 : 1.0)
        r = ((s0[0] * 0.42 + p0[0] * 0.30 + c0[0] * 0.26 + 4) * 0.90 * grain).clamp(0, 255).to_u8
        g = ((s0[1] * 0.40 + p0[1] * 0.28 + c0[1] * 0.26 + 2) * 0.84 * grain).clamp(0, 255).to_u8
        b = ((s0[2] * 0.34 + p0[2] * 0.26 + c0[2] * 0.24)     * 0.74 * grain).clamp(0, 255).to_u8
        med_dirt.set(x, y, r, g, b, 255_u8)
      end
    end

    # 4. Solis Sun-Warmed Aegean Limestone Cliff (240x240)
    med_cliff = RGBA.new(q, q)
    q.times do |y|
      q.times do |x|
        c0 = cliff.get(x, y)
        r = (c0[0] * 1.06 + 14).clamp(0, 255).to_u8
        g = (c0[1] * 1.04 + 12).clamp(0, 255).to_u8
        b = (c0[2] * 0.96 + 8).clamp(0, 255).to_u8
        med_cliff.set(x, y, r, g, b, 255_u8)
      end
    end

    # Pack 2x2 Solis Terrain Atlas (480x480)
    atlas_solis = RGBA.new(q * 2, q * 2)
    blit_quad(atlas_solis, plaza, 0, 0)
    blit_quad(atlas_solis, med_grass, q, 0)
    blit_quad(atlas_solis, med_dirt, 0, q)
    blit_quad(atlas_solis, med_cliff, q, q)
    write_png(atlas_solis, File.join(OUT_DIR, "atlas_solis.png"))

    med_dirt_h = Array(Float64).new(q * q, 0.5)
    q.times do |y|
      q.times do |x|
        pn = plaza_n.get((x + 31) % q, (y + 83) % q)[3] / 255.0
        cn = cliff_n.get((x + 19) % q, (y + 37) % q)[3] / 255.0
        peb_cell = ((x // 9) &* 97) ^ ((y // 9) &* 193)
        px = (x % 9) - 4.0; py = (y % 9) - 4.0
        pr2 = px * px + py * py
        pebble_h = ((peb_cell & 7) == 0 && pr2 < 9.0) ? (0.30 * (1.0 - pr2 / 10.0)) : 0.0
        clod = 0.11 * ::Math.sin(x * 0.09 - ::Math.sin(y * 0.11) * 1.3) + 0.07 * ::Math.cos(y * 0.11 + x * 0.06)
        med_dirt_h[y * q + x] = (0.38 + 0.18 * pn + 0.20 * cn + clod + pebble_h).clamp(0.08, 0.94)
      end
    end
    med_dirt_n = generate_normal_height_map(med_dirt_h, q, q, 1.00)

    atlas_solis_n = RGBA.new(q * 2, q * 2)
    blit_quad(atlas_solis_n, plaza_n, 0, 0)
    blit_quad(atlas_solis_n, grass_n, q, 0)
    blit_quad(atlas_solis_n, med_dirt_n, 0, q)
    blit_quad(atlas_solis_n, cliff_n, q, q)
    write_png(atlas_solis_n, File.join(OUT_DIR, "atlas_solis_normal.png"))
  end

  # Wide fine-detailed grass-blade strips (160x64) with ZERO dark outline halo!
  def self.build_grass_strip(sh : Tuple(Float64, Float64, Float64),
                             mid : Tuple(Float64, Float64, Float64),
                             hi : Tuple(Float64, Float64, Float64),
                             tip_hi : Tuple(Float64, Float64, Float64),
                             flower : Tuple(Float64, Float64, Float64),
                             seed : Int32) : RGBA
    w = 160; h = 64
    img = RGBA.new(w, h)
    draw_blade = ->(x0 : Float64, bh : Float64, lean : Float64, base_w : Float64,
                    bright : Float64, shade_bias : Float64, has_flower : Bool) do
      steps = (bh * 2.2).to_i
      (0..steps).each do |s|
        t = s.to_f64 / {steps, 1}.max
        py = (h - 1 - (t * bh)).round.to_i
        next if py < 3 || py >= h
        cx = x0 + lean * (t ** 1.65)
        hw = (base_w * (1.0 - t * 0.88)).clamp(0.45, 2.4)
        c0 = t < 0.45 ? sh : mid
        c1 = t < 0.45 ? mid : (t < 0.82 ? hi : tip_hi)
        lt = t < 0.45 ? (t / 0.45) : (t < 0.82 ? ((t - 0.45) / 0.37) : ((t - 0.82) / 0.18))
        br = (c0[0] + (c1[0] - c0[0]) * lt) * bright
        bg = (c0[1] + (c1[1] - c0[1]) * lt) * bright
        bb = (c0[2] + (c1[2] - c0[2]) * lt) * bright

        x_lo = (cx - hw).floor.to_i
        x_hi = (cx + hw).ceil.to_i
        (x_lo..x_hi).each do |px|
          next if px < 5 || px >= w - 5
          edge = (px.to_f64 - cx) / {hw, 0.5}.max
          edge_mul = (1.0 - edge * 0.11) * shade_bias
          rr = (br * edge_mul).clamp(0.0, 255.0).to_u8
          gg = (bg * edge_mul).clamp(0.0, 255.0).to_u8
          bbu = (bb * edge_mul).clamp(0.0, 255.0).to_u8
          img.set(px, py, rr, gg, bbu, 255_u8)
        end
      end
      if has_flower
        fx = (x0 + lean).round.to_i
        fy = (h - 1 - bh).round.to_i
        if fx >= 6 && fx < w - 6 && fy >= 4 && fy < h - 4
          img.set(fx, fy, flower[0].to_u8, flower[1].to_u8, flower[2].to_u8, 255_u8)
          img.set(fx + 1, fy, flower[0].to_u8, flower[1].to_u8, flower[2].to_u8, 255_u8)
          img.set(fx, fy - 1, (flower[0] * 1.06).clamp(0.0, 255.0).to_u8, (flower[1] * 1.06).clamp(0.0, 255.0).to_u8, (flower[2] * 1.04).clamp(0.0, 255.0).to_u8, 255_u8)
        end
      end
    end

    # Back row: 38 dense shaded undergrowth blades spanning the full 160px strip
    38.times do |i|
      hv = ((i &* 2654435761_u32) ^ (seed.to_u32 &* 2246822519_u32))
      x0 = 9.0 + (i.to_f64 / 37.0) * 141.0 + ((hv % 5).to_i - 2) * 0.9
      bh = 22.0 + ((hv >> 4) % 20).to_f64
      lean = (((hv >> 8) % 11).to_i - 5) * 1.55
      bw = 1.95 + ((hv >> 12) % 3) * 0.25
      draw_blade.call(x0, bh, lean, bw, 0.84, 0.94, false)
    end

    # Mid row: 34 overlapping medium grass blades giving continuous plush volume
    34.times do |i|
      hv = (((i + 37) &* 1597334677_u32) ^ (seed.to_u32 &* 3812015801_u32))
      x0 = 8.5 + (i.to_f64 / 33.0) * 142.0 + ((hv % 5).to_i - 2) * 0.85
      bh = 30.0 + ((hv >> 5) % 21).to_f64
      lean = (((hv >> 9) % 13).to_i - 6) * 1.65
      bw = 1.75 + ((hv >> 13) % 3) * 0.22
      draw_blade.call(x0, bh, lean, bw, 0.98, 1.0, false)
    end

    # Front row: 28 tall delicate sunlit blades & subtle rare meadow flecks
    28.times do |i|
      hv = (((i + 83) &* 3266489917_u32) ^ (seed.to_u32 &* 668265263_u32))
      x0 = 10.0 + (i.to_f64 / 27.0) * 139.0 + ((hv % 5).to_i - 2) * 1.0
      bh = 35.0 + ((hv >> 4) % 21).to_f64
      lean = (((hv >> 8) % 15).to_i - 7) * 1.75
      bw = 1.45 + ((hv >> 12) % 3) * 0.20
      fl = ((hv >> 16) % 15) == 0
      draw_blade.call(x0, bh, lean, bw, 1.07, 1.03, fl)
    end

    img
  end

  def self.generate_grass_strips : Nil
    # Baloa Cove tropical emerald-jade grass strip (matched directly to tropical_grass.png ramp!)
    baloa = build_grass_strip(
      {48.0, 90.0, 56.0},
      {84.0, 130.0, 62.0},
      {132.0, 168.0, 78.0},
      {168.0, 196.0, 96.0},
      {242.0, 226.0, 142.0}, # tiny warm buttercup/daisy fleck
      101
    )
    write_png(baloa, File.join(OUT_DIR, "grass_strip_baloa.png"))

    # Solis-Vela Mediterranean coastal sage-olive & warm thyme grass strip (matched to atlas_solis med_grass!)
    solis = build_grass_strip(
      {84.0, 106.0, 64.0},
      {128.0, 146.0, 82.0},
      {168.0, 178.0, 106.0},
      {204.0, 204.0, 132.0},
      {214.0, 188.0, 218.0}, # tiny delicate wild lavender/thyme fleck
      202
    )
    write_png(solis, File.join(OUT_DIR, "grass_strip_solis.png"))
  end

  def self.write_painted_spine_rig(name : String, img : RGBA, socket_name : String,
                                   socket_x : Float64, socket_y : Float64,
                                   anims : Hash(String, Hash(String, JSON::Any)),
                                   events : Hash(String, Hash(String, JSON::Any))) : Nil
    Dir.mkdir_p(SPINE_DIR)
    write_png(img, File.join(SPINE_DIR, "#{name}.png"))
    atlas = <<-ATLAS

#{name}.png
size: #{img.width}, #{img.height}
format: RGBA8888
filter: Nearest, Nearest
repeat: none
body
  rotate: false
  xy: 0, 0
  size: #{img.width}, #{img.height}
  orig: #{img.width}, #{img.height}
  offset: 0, 0
  index: -1
ATLAS
    File.write(File.join(SPINE_DIR, "#{name}.atlas"), atlas)
    w_units = 240.0; h_units = 240.0
    skeleton_json = {
      "skeleton" => {"hash" => "tideweave_hd2d_#{name}", "spine" => "4.2.22", "x" => -w_units / 2.0, "y" => 0.0, "width" => w_units, "height" => h_units},
      "bones" => [
        {"name" => "root"},
        {"name" => "body", "parent" => "root", "x" => 0.0, "y" => 0.0},
        {"name" => socket_name, "parent" => "body", "x" => socket_x, "y" => socket_y},
      ],
      "slots" => [{"name" => "body", "bone" => "body", "attachment" => "body"}],
      "skins" => [{"name" => "default", "attachments" => {"body" => {"body" => {"x" => 0.0, "y" => h_units / 2.0, "width" => w_units, "height" => h_units}}}}],
      "events" => events,
      "animations" => anims,
    }
    File.write(File.join(SPINE_DIR, "#{name}.json"), skeleton_json.to_pretty_json)
  end

  def self.j(val) : JSON::Any
    JSON.parse(val.to_json)
  end

  def self.build_hero_anims(attack_name : String, hit_event : String, weave_event : String, lunge_dir : Float64 = 1.0)
    {
      "idle" => {"bones" => j({"body" => {
        "scale" => [{"time" => 0.0, "x" => 1.0, "y" => 1.0}, {"time" => 0.9, "x" => 1.018, "y" => 0.982}, {"time" => 1.8, "x" => 1.0, "y" => 1.0}],
        "rotate" => [{"time" => 0.0, "value" => 0.0}, {"time" => 0.9, "value" => -1.4 * lunge_dir}, {"time" => 1.8, "value" => 0.0}],
      }})},
      attack_name => {"bones" => j({"body" => {
        "translate" => [{"time" => 0.0, "x" => 0.0, "y" => 0.0}, {"time" => 0.16, "x" => -14.0 * lunge_dir, "y" => 0.0}, {"time" => 0.34, "x" => 44.0 * lunge_dir, "y" => 12.0}, {"time" => 0.65, "x" => 0.0, "y" => 0.0}],
        "rotate" => [{"time" => 0.0, "value" => 0.0}, {"time" => 0.16, "value" => 6.0 * lunge_dir}, {"time" => 0.34, "value" => -9.5 * lunge_dir}, {"time" => 0.65, "value" => 0.0}],
      }}), "events" => j([{"time" => 0.34, "name" => hit_event}])},
      "weave_link" => {"bones" => j({"body" => {
        "translate" => [{"time" => 0.0, "x" => 0.0, "y" => 0.0}, {"time" => 0.25, "x" => 18.0 * lunge_dir, "y" => 14.0}, {"time" => 0.55, "x" => 26.0 * lunge_dir, "y" => 18.0}, {"time" => 0.95, "x" => 0.0, "y" => 0.0}],
        "rotate" => [{"time" => 0.0, "value" => 0.0}, {"time" => 0.25, "value" => -5.5 * lunge_dir}, {"time" => 0.55, "value" => -7.5 * lunge_dir}, {"time" => 0.95, "value" => 0.0}],
      }}), "events" => j([{"time" => 0.35, "name" => weave_event}])},
      "listen" => {"bones" => j({"body" => {
        "translate" => [{"time" => 0.0, "x" => 0.0, "y" => 0.0}, {"time" => 0.4, "x" => 10.0 * lunge_dir, "y" => 2.0}, {"time" => 0.9, "x" => 0.0, "y" => 0.0}],
        "rotate" => [{"time" => 0.0, "value" => 0.0}, {"time" => 0.4, "value" => -4.0 * lunge_dir}, {"time" => 0.9, "value" => 0.0}],
      }})},
      "hurt" => {"bones" => j({"body" => {
        "translate" => [{"time" => 0.0, "x" => 0.0, "y" => 0.0}, {"time" => 0.12, "x" => -18.0 * lunge_dir, "y" => 4.0}, {"time" => 0.40, "x" => 0.0, "y" => 0.0}],
        "rotate" => [{"time" => 0.0, "value" => 0.0}, {"time" => 0.12, "value" => 8.0 * lunge_dir}, {"time" => 0.40, "value" => 0.0}],
      }})},
    }
  end

  def self.run : Nil
    puts "=== Processing Octopath-Matched Pixel-Art HD-2D Assets ==="

    # 1. Color-Harmonized, Fine-Detailed Surface Tiles (240x240 + subtle refined normals!)
    #    3x linear resolution (9x pixel density) with smoothed, restrained normal maps so plaster,
    #    lighthouses, stone pillars, cobbles, huts & sand read as crisp fine-grained surfaces!
    surfaces = [
      # name, raw_file, nrm_strength, seam, val_lo, val_hi, sh_rgb, mid_rgb, hi_rgb, ramp_mix, sat_boost, tile_var
      {"coral_sand", "coral_sand_v2_1795828219578.jpg", 0.70, true, 0.68, 0.88,
       {192.0, 166.0, 136.0}, {228.0, 206.0, 168.0}, {246.0, 232.0, 202.0}, 0.58, 1.05, 0.025},
      {"tropical_grass", "tropical_grass_v3_1795828248554.jpg", 0.80, false, 0.32, 0.58,
       {52.0, 92.0, 60.0}, {84.0, 128.0, 64.0}, {126.0, 156.0, 80.0}, 0.66, 1.07, 0.045},
      {"nipa_thatch", "nipa_thatch_1795828208639.jpg", 1.20, true, 0.46, 0.72,
       {134.0, 104.0, 72.0}, {176.0, 140.0, 92.0}, {208.0, 178.0, 126.0}, 0.68, 1.05, 0.045},
      {"bamboo_plank", "bamboo_plank_v2_1795828223806.jpg", 1.10, true, 0.44, 0.72,
       {126.0, 94.0, 64.0}, {168.0, 128.0, 84.0}, {202.0, 168.0, 124.0}, 0.68, 1.05, 0.045},
      {"woven_bamboo", "woven_bamboo_1795828211387.jpg", 1.10, true, 0.52, 0.78,
       {150.0, 118.0, 82.0}, {194.0, 160.0, 114.0}, {226.0, 198.0, 152.0}, 0.62, 1.04, 0.035},
      {"limestone_plaza", "limestone_plaza_tileable_1795828252565.jpg", 0.55, true, 0.64, 0.85,
       {176.0, 158.0, 146.0}, {214.0, 194.0, 166.0}, {238.0, 224.0, 198.0}, 0.72, 1.04, 0.035},
      {"whitewash_plaster", "whitewash_plaster_v2_1795828261498.jpg", 0.40, true, 0.84, 0.94,
       {214.0, 214.0, 220.0}, {244.0, 238.0, 226.0}, {252.0, 248.0, 238.0}, 0.62, 1.02, 0.015},
      {"terracotta_tiles", "terracotta_tiles_1795828211882.jpg", 1.30, true, 0.42, 0.68,
       {138.0, 74.0, 56.0}, {184.0, 98.0, 64.0}, {212.0, 134.0, 94.0}, 0.72, 1.07, 0.045},
      {"coral_cliff", "coral_cliff_seamless_1795828234675.jpg", 0.55, true, 0.58, 0.78,
       {152.0, 136.0, 124.0}, {184.0, 164.0, 138.0}, {214.0, 196.0, 168.0}, 0.72, 1.04, 0.035},
    ]

    surfaces.each do |(name, raw_file, normal_strength, do_seam, vlo, vhi, sh, mid, hi, rmix, sboost, tvar)|
      if name == "nipa_thatch"
        # Crisp layered bamboo-strand & nipa-reed roofing (240x240): distinct overlapping tiers of
        # individual vertical split-bamboo/reed strands with natural straw-olive hue variation & subtle tier shadows!
        q = 240
        thatch = RGBA.new(q, q)
        thatch_h = Array(Float64).new(q * q, 0.5)
        tiers = 5
        tier_h = q // tiers # 48px per overlapping thatch shingle tier!
        q.times do |y|
          tier_id = y // tier_h
          ty = y % tier_h
          # Slight organic wavy bottom overhang edge for each overlapping reed tier
          q.times do |x|
            # Staggered vertical strands (~4-6px wide) per tier so bundles overlap naturally!
            sx_off = tier_id * 19
            # Subtle fanning/sway of each strand as it hangs down the tier
            sway = (::Math.sin((x + sx_off) * 0.21 + tier_id * 1.7) * 0.9 * (ty.to_f64 / tier_h)).round.to_i
            sx = (x + sx_off + sway) % q
            sx += q if sx < 0
            strand_w = 5
            strand_id = sx // strand_w
            lx = sx % strand_w
            # Deterministic per-strand color, length, and tone variation
            h1 = ((strand_id &* 73856093) ^ (tier_id &* 19349663)) & 0x7fffffff
            h2 = ((strand_id &* 83492791) ^ (tier_id &* 297121507)) & 0x7fffffff
            strand_tone = 0.84 + (h1 % 34) * 0.010 # 0.84..1.17 distinct strand brightness!
            olive_tint  = ((h2 % 10) < 3) ? 1.06 : 0.98 # occasional greenish-straw bamboo reed!
            tip_len = tier_h - 3 + (h2 % 6) # ragged natural strand tips at tier bottom

            # Curved cylindrical cross-section of each vertical bamboo/reed strand
            u_strand = (lx + 0.5) / strand_w
            cyl = ::Math.sin(u_strand * ::Math::PI) # 0 at gap between strands, 1 at strand spine
            seam_gap = (lx == 0) ? 0.72 : (0.86 + 0.18 * cyl)

            # Vertical shading along each overlapping tier: shadowed tucked under upper tier -> bright sun-caught tips!
            t_v = ty.to_f64 / tier_h
            under_shadow = t_v < 0.20 ? (0.64 + 0.36 * (t_v / 0.20)) : (0.94 + 0.12 * t_v)
            # Subtle horizontal bamboo tie-batten cord line near top of each tier
            batten = (ty >= 11 && ty <= 13) ? 0.86 : 1.0
            # Crisp feathered shadow gap right at the ragged bottom edge of each overlapping tier
            overhang = (ty >= tip_len) ? 0.66 : 1.0

            k = (strand_tone * seam_gap * under_shadow * batten * overhang).clamp(0.45, 1.24)
            r = (178.0 * k / olive_tint).clamp(36.0, 245.0).to_u8
            g = (146.0 * k * (0.98 + 0.05 * olive_tint)).clamp(30.0, 235.0).to_u8
            b = (86.0  * k / olive_tint).clamp(20.0, 185.0).to_u8
            thatch.set(x, y, r, g, b, 255_u8)

            h_val = (0.28 + 0.44 * cyl + 0.22 * t_v) * (lx == 0 ? 0.42 : 1.0) * (ty >= tip_len ? 0.35 : 1.0)
            thatch_h[y * q + x] = h_val.clamp(0.08, 0.96)
          end
        end
        write_png(thatch, File.join(OUT_DIR, "nipa_thatch.png"))
        write_png(generate_normal_height_map(thatch_h, q, q, 1.30, wrap: true), File.join(OUT_DIR, "nipa_thatch_normal.png"))
        puts "  tile(240px, layered bamboo strands + normal/height): nipa_thatch.png + nipa_thatch_normal.png"
        next
      end
      raw = load_image(File.join(BRAIN_DIR, raw_file))
      img = (name == "tropical_grass") ? crop(raw, 0, 0, raw.width // 2, raw.height // 2) : raw
      pix = pixelize_surface(img, 240, levels: 48, val_lo: vlo, val_hi: vhi,
        sh_rgb: sh, mid_rgb: mid, hi_rgb: hi, ramp_mix: rmix, sat_boost: sboost, tile_var: tvar)
      tiled = do_seam ? make_seamless(pix, 0.12) : pix
      # Unpack the height field BEFORE writing the clean opaque de-lit albedo; extra smooth pass on plaster, sand & stone!
      heights = extract_packed_height(tiled)
      if name == "whitewash_plaster" || name == "coral_sand" || name == "coral_cliff" || name == "limestone_plaza"
        heights = smooth_heights(heights, 240, 240, wrap: true)
      end
      write_png(tiled, File.join(OUT_DIR, "#{name}.png"))
      write_png(generate_normal_height_map(heights, 240, 240, normal_strength, wrap: true), File.join(OUT_DIR, "#{name}_normal.png"))
      puts "  tile(240px, de-lit + subtle normal/height): #{name}.png + #{name}_normal.png"
    end

    generate_terrain_atlases
    puts "  atlases(480px): atlas_baloa.png, atlas_solis.png"

    generate_grass_strips
    puts "  grass_strips(160x64): grass_strip_baloa.png, grass_strip_solis.png"

    generate_trim_textures
    puts "  trims(128px): timber_dark, awning_teal, awning_coral, cobalt_shutter, sailcloth, barks, props"

    # 2. Skybox Horizons (soft atmospheric painterly skies behind the tilt-shift DoF)
    [
      {"sky_baloa", "archipelago_morning_skybox_1795828271150.jpg"},
      {"sky_solis", "aegean_skybox_backdrop_1795828273393.jpg"},
    ].each do |(name, raw_file)|
      raw = load_image(File.join(BRAIN_DIR, raw_file))
      write_png(resize_bilinear(raw, 1280, 720), File.join(OUT_DIR, "#{name}.png"))
    end

    # 3. Crisp Pixel-Art Botanical & Prop Cutouts (matched 96px..144px pixel density + dark pixel outlines!)
    sheets = [
      {"tropical_foliage_curved_palm_1795828267339.jpg", [
        {"prop_banyan", 144}, {"prop_palm", 120}, {"prop_hibiscus", 84}, {"prop_seaoats", 80},
      ]},
      {"med_foliage_1795828247079.jpg", [
        {"prop_lemon", 96}, {"prop_bougainvillea", 96}, {"prop_cypress", 112}, {"prop_amphora", 80},
      ]},
      {"kora_props_1795828250894.jpg", [
        {"prop_loom", 92}, {"prop_lantern", 76}, {"prop_net_rack", 96}, {"prop_baskets", 80},
      ]},
      {"coastal_fauna_spritesheet_1795887213720.jpg", [
        {"prop_gull", 56}, {"prop_cat", 56}, {"prop_shells", 64}, {"prop_goat", 72},
      ]},
      {"village_clutter_props_sheet_1795887215526.jpg", [
        {"prop_barrels", 84}, {"prop_cart", 96}, {"prop_signpost", 88}, {"prop_bench", 88},
      ]},
      {"flora_ground_transition_spritesheet_1795887214711.jpg", [
        {"prop_wildflowers", 84}, {"prop_ivy", 92}, {"prop_stepping_stones", 80}, {"prop_reeds", 84},
      ]},
      {"foliage_cluster_sprites_2x2_1795900171675.jpg", [
        {"leaf_banyan", 224}, {"leaf_olive", 192}, {"leaf_cypress", 192}, {"leaf_lemon", 176},
      ]},
      {"grass_tufts_2x2_spritesheet_1795900173027.jpg", [
        {"tuft_baloa", 76}, {"tuft_solis", 76}, {"tuft_meadow", 76}, {"tuft_dune", 76},
      ]},
      {"seaweed_2x2_spritesheet_1795900980737.jpg", [
        {"seaweed_kelp", 96}, {"seaweed_seagrass", 88}, {"seaweed_reef", 96}, {"seaweed_ribbon", 88},
      ]},
    ]

    foliage_props = Set{
      "prop_banyan", "prop_palm", "prop_hibiscus", "prop_seaoats",
      "prop_lemon", "prop_bougainvillea", "prop_cypress",
      "prop_wildflowers", "prop_ivy", "prop_reeds",
      "prop_ferns", "prop_olive",
    }

    sheets.each do |(raw_file, specs)|
      raw = load_image(File.join(BRAIN_DIR, raw_file))
      hw = raw.width // 2; hh = raw.height // 2
      quads = [{0, 0}, {hw, 0}, {0, hh}, {hw, hh}]
      specs.each_with_index do |(name, grid), i|
        qx, qy = quads[i]
        cell = crop(raw, qx, qy, hw, hh)
        is_lacy = name.starts_with?("leaf_") || name.starts_with?("seaweed_") || (name.starts_with?("tuft_") && name != "tuft_meadow")
        is_foliage = name.starts_with?("leaf_") || name.starts_with?("tuft_") || name.starts_with?("seaweed_") || foliage_props.includes?(name)
        deink = name.starts_with?("leaf_") ? 2 : (is_foliage ? 1 : 0)
        cut = cutout_pixel_sprite(cell, white_thresh: 226, sat_thresh: 36, lacy: is_lacy)
        pix = snap_pixel_sprite(cut, grid, pad: 3, quantize: true, soft_foliage: is_foliage, deink_passes: deink)
        write_png(pix, File.join(OUT_DIR, "#{name}.png"))
        write_png(generate_normal_map(pix, 2.2, wrap: false), File.join(OUT_DIR, "#{name}_normal.png"))
        puts "  prop(#{grid}px): #{name}.png"
      end
    end

    # Extra standalone organic ground-dressing & Mediterranean botanical cutouts!
    [
      {"prop_ferns",     "tropical_fern_clump_sprite_1795881585572.jpg", 84},
      {"prop_driftwood", "coastal_driftwood_prop_1795881587538.jpg",     84},
      {"prop_olive",     "olive_tree_sprite_1795881587445.jpg",          116},
    ].each do |(name, raw_file, grid)|
      raw = load_image(File.join(BRAIN_DIR, raw_file))
      is_foliage = foliage_props.includes?(name)
      cut = cutout_pixel_sprite(raw, white_thresh: 228, sat_thresh: 34)
      pix = snap_pixel_sprite(cut, grid, pad: 3, quantize: true, soft_foliage: is_foliage, deink_passes: is_foliage ? 1 : 0)
      write_png(pix, File.join(OUT_DIR, "#{name}.png"))
      write_png(generate_normal_map(pix, 2.2, wrap: false), File.join(OUT_DIR, "#{name}_normal.png"))
      puts "  prop(#{grid}px): #{name}.png"
    end

    # 4. Crisp 72x72 Heroes & 144x144 Coral Reef-Snapper + Portraits + Spine 4.2 Rigs
    chars = [
      {"koa",          "koa_jrpg_sprite_facing_right_1795829417027.jpg", 72,  0.50, 0.30, 0.44},
      {"nerea",        "nerea_jrpg_sprite_right_1795829392479.jpg",      72,  0.50, 0.32, 0.44},
      {"bram",         "bram_jrpg_sprite_1795829377604.jpg",             72,  0.48, 0.28, 0.44},
      {"maren",        "lola_maren_sprite_v2_1795829396594.jpg",         72,  0.52, 0.26, 0.44},
      {"reef_snapper", "coral_reef_snapper_v2_1795829395189.jpg",        144, 0.50, 0.50, 0.58},
    ]

    processed_chars = {} of String => RGBA
    chars.each do |(name, raw_file, grid, pcx, pcy, pbox)|
      raw = load_image(File.join(BRAIN_DIR, raw_file))
      cut = cutout_pixel_sprite(raw, white_thresh: 228, sat_thresh: 34)
      snapped = snap_pixel_sprite(cut, grid, pad: 2, quantize: false)
      write_png(snapped, File.join(OUT_DIR, "char_#{name}.png"))
      write_png(extract_portrait(snapped, pcx, pcy, pbox, 32), File.join(OUT_DIR, "portrait_#{name}.png"))
      processed_chars[name] = snapped
    end

    # 4B. Koa Native 4-Directional Idle + Smooth 6-Frame Walking Cycles (28 distinct 72x72 frames!)
    #     All 4 directions originate from the unified 1x4 master turnaround and normalize to the exact
    #     same 66px character height & foot baseline with strict right-handed staff placement throughout!
    turnaround = load_image(File.join(BRAIN_DIR, "koa_turnaround_idle_1x4_1795929749347.jpg"))
    tw = turnaround.width // 4
    idle_cuts = (0..3).map do |i|
      cell = crop(turnaround, i * tw, 0, tw, turnaround.height)
      cut = cutout_pixel_sprite(cell, white_thresh: 228, sat_thresh: 34)
      # Flip Down idle horizontally so staff sits strictly in Koa's RIGHT hand (viewer's LEFT), matching Down walk!
      i == 0 ? flip_h(cut) : cut
    end
    idle_snapped = snap_sheet_group(idle_cuts, 72, target_h: 66.0, pad: 2)
    ["down", "up", "right", "left"].each_with_index do |dir_name, idx|
      write_png(idle_snapped[idx], File.join(OUT_DIR, "char_koa_#{dir_name}_idle.png"))
    end

    # Helper to slice arbitrary (row, col, flip_h) cells from a grid sheet and snap to exact 66px height
    slice_walk_6 = ->(filename : String, n_rows : Int32, n_cols : Int32, picks : Array(Tuple(Int32, Int32, Bool)), dir_name : String) do
      sheet = load_image(File.join(BRAIN_DIR, filename))
      cw = sheet.width // n_cols
      ch = sheet.height // n_rows
      cuts = picks.map do |(r, c, do_flip)|
        cell = crop(sheet, c * cw, r * ch, cw, ch)
        cut = cutout_pixel_sprite(cell, white_thresh: 228, sat_thresh: 34)
        do_flip ? flip_h(cut) : cut
      end
      snapped = snap_sheet_group(cuts, 72, target_h: 66.0, pad: 2)
      snapped.each_with_index do |spr, i|
        write_png(spr, File.join(OUT_DIR, "char_koa_#{dir_name}_walk_#{i}.png"))
      end
      puts "  walk_cycle(72px idle + 6f): char_koa_#{dir_name}_{idle,walk_0..5}.png"
      snapped
    end

    # DOWN (2x4 sheet, ALL staff in RIGHT hand on viewer's LEFT; smooth R-lift -> R-peak -> R-down -> L-lift -> L-peak -> L-down)
    down_walk = slice_walk_6.call("koa_walk_down_6f_1795930529119.jpg", 2, 4, [
      {0, 0, false}, {1, 2, false}, {1, 0, false},
      {0, 1, false}, {1, 1, false}, {0, 2, false},
    ], "down")

    # UP (2x5 sheet, ALL staff in RIGHT hand on viewer's RIGHT, sash on LEFT hip; smooth alternating lift/peak/down)
    up_walk = slice_walk_6.call("koa_walk_up_6f_v2_1795930573350.jpg", 2, 5, [
      {0, 0, false}, {0, 1, false}, {0, 2, false},
      {0, 3, false}, {1, 4, false}, {1, 3, false},
    ], "up")

    # RIGHT (2x3 sheet, ALL facing RIGHT, NEAR foreground RIGHT hand holds staff; full 6-frame stride!)
    right_walk = slice_walk_6.call("koa_walk_right_6f_v3_1795930574388.jpg", 2, 3, [
      {0, 0, false}, {0, 1, false}, {0, 2, false},
      {1, 0, false}, {1, 1, false}, {1, 2, false},
    ], "right")

    # LEFT (2x3 sheet, ALL facing LEFT, FAR background RIGHT hand holds staff ahead on left, NEAR LEFT arm empty!)
    left_walk = slice_walk_6.call("koa_walk_left_6f_1795930579958.jpg", 2, 3, [
      {0, 0, false}, {0, 1, false}, {0, 2, false},
      {1, 0, true},  {1, 1, false}, {1, 2, true},
    ], "left")

    # Export 4x7 contact sheet [Idle, Walk0..5] for immediate visual QA of all 28 sprites!
    write_contact_sheet([
      [idle_snapped[0]] + down_walk,
      [idle_snapped[1]] + up_walk,
      [idle_snapped[2]] + right_walk,
      [idle_snapped[3]] + left_walk,
    ], "/tmp/koa_walk_contact_sheet.png", zoom: 3, gap: 6)
    puts "  qa_contact_sheet: /tmp/koa_walk_contact_sheet.png (4 dirs x 7 frames)"

    # 4C. Animated NPCs (Lola Maren, Nerea, Bram) & Coastal Fauna (Seagull, Calico Cat, Hillside Goat)
    slice_grid_2x4 = ->(filename : String, grid_size : Int32, target_h : Float64, names : Array(String)) do
      sheet = load_image(File.join(BRAIN_DIR, filename))
      cw = sheet.width // 4
      ch = sheet.height // 2
      cuts = [] of RGBA
      names.each_with_index do |_, idx|
        r = idx // 4; c = idx % 4
        cell = crop(sheet, c * cw, r * ch, cw, ch)
        cuts << cutout_pixel_sprite(cell, white_thresh: 228, sat_thresh: 34)
      end
      snapped = snap_sheet_group(cuts, grid_size, target_h: target_h, pad: 2)
      snapped.each_with_index do |spr, i|
        write_png(spr, File.join(OUT_DIR, "#{names[i]}.png"))
      end
      puts "  anim_sheet(#{grid_size}px x #{names.size}): #{names.first}..#{names.last}"
      snapped
    end

    gull_frames = slice_grid_2x4.call("anim_gull_2x4_v2_1795936380024.jpg", 64, 48.0, [
      "anim_gull_idle", "anim_gull_walk_0", "anim_gull_walk_1", "anim_gull_peck",
      "anim_gull_fly_0", "anim_gull_fly_1", "anim_gull_fly_2", "anim_gull_fly_3",
    ])
    cat_frames = slice_grid_2x4.call("anim_cat_2x4_1795936394457.jpg", 64, 52.0, [
      "anim_cat_sit", "anim_cat_groom", "anim_cat_sleep", "anim_cat_stalk",
      "anim_cat_walk_0", "anim_cat_walk_1", "anim_cat_walk_2", "anim_cat_walk_3",
    ])
    goat_frames = slice_grid_2x4.call("anim_goat_2x4_1795936366078.jpg", 76, 62.0, [
      "anim_goat_idle", "anim_goat_graze_0", "anim_goat_graze_1", "anim_goat_hop",
      "anim_goat_walk_0", "anim_goat_walk_1", "anim_goat_walk_2", "anim_goat_walk_3",
    ])
    maren_frames = slice_grid_2x4.call("anim_maren_2x4_1795936382885.jpg", 72, 66.0, [
      "char_maren_down_0", "char_maren_down_1", "char_maren_down_2", "char_maren_down_3",
      "char_maren_side_0", "char_maren_side_1", "char_maren_side_2", "char_maren_side_3",
    ])
    nerea_frames = slice_grid_2x4.call("anim_nerea_2x4_1795936383473.jpg", 72, 66.0, [
      "char_nerea_side_0", "char_nerea_side_1", "char_nerea_side_2", "char_nerea_side_3",
    ])
    bram_frames = slice_grid_2x4.call("anim_bram_2x4_1795936397156.jpg", 72, 66.0, [
      "char_bram_side_0", "char_bram_side_1", "char_bram_side_2", "char_bram_side_3",
    ])
    write_contact_sheet([
      gull_frames, cat_frames, goat_frames, maren_frames,
      nerea_frames + bram_frames,
    ], "/tmp/npcs_fauna_contact_sheet.png", zoom: 2, gap: 6)
    puts "  qa_contact_sheet: /tmp/npcs_fauna_contact_sheet.png"

    write_painted_spine_rig("koa", processed_chars["koa"], "weapon_tip", 82.0, 165.0,
      build_hero_anims("attack", "hit", "link", 1.0), {"hit" => {} of String => JSON::Any, "link" => {} of String => JSON::Any})
    write_painted_spine_rig("nerea", processed_chars["nerea"], "prism_socket", 68.0, 185.0,
      build_hero_anims("chime_strike", "chime", "prism", 1.0), {"chime" => {} of String => JSON::Any, "prism" => {} of String => JSON::Any})
    write_painted_spine_rig("bram", processed_chars["bram"], "censer_socket", 80.0, 74.0,
      build_hero_anims("deflect", "impact", "ember", 1.0), {"impact" => {} of String => JSON::Any, "ember" => {} of String => JSON::Any})

    snapper_anims = {
      "idle" => {"bones" => j({"body" => {
        "scale" => [{"time" => 0.0, "x" => 1.0, "y" => 1.0}, {"time" => 0.75, "x" => 1.028, "y" => 0.975}, {"time" => 1.5, "x" => 1.0, "y" => 1.0}],
        "rotate" => [{"time" => 0.0, "value" => 0.0}, {"time" => 0.75, "value" => 2.2}, {"time" => 1.5, "value" => 0.0}],
      }})},
      "lunge" => {"bones" => j({"body" => {
        "translate" => [{"time" => 0.0, "x" => 0.0, "y" => 0.0}, {"time" => 0.16, "x" => 18.0, "y" => 0.0}, {"time" => 0.34, "x" => -52.0, "y" => 14.0}, {"time" => 0.68, "x" => 0.0, "y" => 0.0}],
        "rotate" => [{"time" => 0.0, "value" => 0.0}, {"time" => 0.16, "value" => -6.5}, {"time" => 0.34, "value" => 10.0}, {"time" => 0.68, "value" => 0.0}],
      }}), "events" => j([{"time" => 0.34, "name" => "hit"}])},
      "sympathetic" => {"bones" => j({"body" => {
        "translate" => [{"time" => 0.0, "x" => 0.0, "y" => -6.0}, {"time" => 1.0, "x" => 0.0, "y" => -10.0}, {"time" => 2.0, "x" => 0.0, "y" => -6.0}],
        "rotate" => [{"time" => 0.0, "value" => -3.5}, {"time" => 1.0, "value" => -1.5}, {"time" => 2.0, "value" => -3.5}],
      }})},
    }
    write_painted_spine_rig("reef_snapper", processed_chars["reef_snapper"], "peace_socket", -56.0, 178.0,
      snapper_anims, {"hit" => {} of String => JSON::Any})

    puts "=== Done! All Octopath-matched pixel-art tiles, props, trims & Spine rigs ready ==="
  end
end

TideweaveAssetPipeline.run
