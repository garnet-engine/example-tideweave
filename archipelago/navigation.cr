require "./projection"
require "./pilot"
require "./instruments"
require "../hud"

module Garnet::Examples::Tideweave::Archipelago
  # The chart has no input focus of its own. It draws in logical pixels,
  # below the battle interface, and leaves the ocean running while open.
  class Navigation
    include Garnet::Plugin
    alias Path = Garnet::Vector::Path
    alias Stroke = Garnet::Vector::Stroke
    alias Color = Garnet::Color
    @presented = false

    SEA_INK    = Color.srgb(0.031, 0.095, 0.15, 0.92)
    GOLD       = HUD::GOLD
    PAPER      = HUD::IVORY
    MUTED      = HUD::MIST
    CYAN       = HUD::TEAL
    DIRECTIONS = {"N", "NE", "E", "SE", "S", "SW", "W", "NW"}
    WIDTH      = 1080_f32
    HEIGHT     =  590_f32
    @type = HUD.load_font_family
    @projection = Projection.new
    @survey : Garnet::Jobs::Future(G::Image)?
    @base : G::Texture?
    @cached : G::Drawing?
    @key : UInt64?
    @prompt = Prompt.new
    @scan_in = 0_f32
    @nearby = ""
    @offshore = false
    @just_landed = false
    @at_helm = false
    @scene = Garnet::Scene.new

    def self.bearing(delta : V) : String
      index = (-Course.bearing(delta) * 4 / ::Math::PI).round.to_i % 8
      DIRECTIONS[index]
    end

    def self.distance(meters : Float32)
      meters >= 1000 ? "%.2f km" % (meters * 0.001) : "#{meters.round.to_i} m"
    end

    def build(world : Garnet::World) : Nil
      world.schedule.add(:prepare_render, order: 1, name: "tideweave.world.navigation") do |ecs, seconds|
        state = ecs.resource(State)
        next unless state.active?
        next if ecs.resource(Encounter::TurnRibbon).active?
        screen = ecs.resource(Garnet::Scene::Screen)
        next unless screen.visible?
        output = overlay(ecs, state, screen, seconds)
        if output
          ecs.resource(Garnet::Scene::RenderQueue).submit(output, Garnet::Scene::RenderQueue::UI)
        else
          @cached = nil
          @key = nil
        end
      end
    end

    # Normal play has no navigation layer. Keep a drawing only while a
    # short interaction, a message, or a deliberately opened map is visible.
    private def overlay(world, state, screen, seconds)
      size = {screen.width, screen.height}
      @presented ||= state.ready? && ground_visible?(world, state)
      unless @presented
        return cached({:opening, size, state.island.id}) { |canvas| opening(canvas, screen, state.island) }
      end
      helm = world.resource(Ocean::SailingState)
      if helm.lost?
        @prompt.dismiss
        return cached({:lost, size, helm.last_port.id}) { |canvas| lost_at_sea(canvas, screen, helm) }
      end
      book = world.resource(Journal)
      ship = boat_position(helm)
      if book.chart_open?
        @prompt.dismiss
        survey_chart(world)
        tide = world.resource(Ocean::Simulation).tide
        key = {:chart, size, !!@base, book.selected.site.id, book.pin.try(&.site.id),
               book.discovered.size, book.knots.size, book.read_only?, helm.boarded?,
               helm.destination.id, !!helm.course, (tide.seconds * 5).to_i}
        return cached(key) { |canvas| atlas(canvas, screen, state, book, helm, ship, tide) }
      end
      action = interaction(world, state, helm, ship, seconds)
      @prompt.update(action, seconds)
      @prompt.dismiss if Pilot.pulling?(helm.righting)
      if book.remaining > 0
        @prompt.dismiss
        drawing = caption(screen, book.notice, book.remaining)
        book.advance_notice(seconds)
        return drawing
      end
      return unless @prompt.visible?
      caption(screen, action, @prompt.remaining)
    end

    private def cached(state, &)
      key = state.hash
      if @key != key || !@cached
        @key = key
        @cached = G::Drawing.record { |canvas| yield canvas }
      end
      @cached
    end

    private def boat_position(helm)
      boat = helm.boat
      return @scene.world_position_3d(boat) if boat && !boat.dead?
      BALOA.berth
    end

    private def survey_chart(world)
      return if @base
      survey = @survey ||= world.jobs.submit { @projection.paint }
      return unless survey.done?
      @base = G::Texture.new(survey.wait)
      @survey = nil
    end

    private def interaction(world, state, helm, ship, seconds)
      if helm.boarded?
        @at_helm = true
        return landing(state, ship, helm)
      end
      @offshore = false
      swim = world.resource(Ocean::SwimState)
      @just_landed = !swim.in_water_mode? if @at_helm
      @at_helm = false
      return "" if swim.climbing? || swim.jumping?
      return ashore(world, state, helm, ship, seconds) unless swim.swimming? || helm.righting.on_keel?
      gap = Course.range(state.focus, ship)
      return Pilot.recovery(helm.righting, gap) if helm.righting.inverted?
      gap <= Ocean::SwimmingPlugin::BOAT_BOARD_DIST ? "E   Climb aboard" : ""
    end

    private def ashore(world, state, helm, ship, seconds)
      return "" unless state.ready?
      if helm.boat.try { |boat| !boat.dead? } && !helm.righting.inverted? &&
         (state.focus - ship).length <= Ocean::BuoyancyAndSailingPlugin::BOARD_RANGE
        return @just_landed ? "" : "E   Board"
      end
      @just_landed = false
      # Moving NPCs can enter reach while Koa stands still.
      @scan_in -= seconds
      if @scan_in <= 0
        @scan_in = 0.12_f32
        @nearby = nearby_action(world, state)
      end
      @nearby
    end

    # Don't suggest immediately undoing a boarding. The landing prompt
    # becomes useful after a passage or when resuming an already tied boat.
    private def landing(state, ship, helm)
      berth = state.island.world(state.island.berth)
      if Course.range(ship, berth) > Ocean::BuoyancyAndSailingPlugin::LAND_RANGE
        @offshore = true
        return ""
      end
      return "" unless state.ready? && (@offshore || helm.anchor)
      "G   Step ashore"
    end

    private def nearby_action(world, state)
      nearest, label = Float32::INFINITY, ""
      world.query(D::TriggerZone) do |entity, zone|
        next unless zone.enabled? && zone.on_interact
        gap = (@scene.world_position_3d(entity) - state.focus).length
        next unless gap < nearest && gap < zone.radius
        nearest = gap
        label = if entity.has_component?(Knot)
                  "E   Read Tali-Cord"
                elsif entity.has_component?(S::Flipbook3D)
                  "E   Talk"
                elsif zone.on_interact.try(&.id) == "tideweave.start_encounter"
                  "E   Begin encounter"
                else
                  "E   Listen"
                end
      end
      label
    end

    private def text(c, label, x, y, size, color = PAPER, width = 480)
      HUD.draw_text(c, label, @type, size.to_f32, x.to_f32, y.to_f32, color, width.to_f32)
    end

    private def line(c, x1, y1, x2, y2, color, thickness = 1)
      path = Path.build { |builder| builder.move_to(x1, y1); builder.line_to(x2, y2) }
      c.stroke(path, paint: color, style: Stroke.new(thickness.to_f32))
    end

    private def disc(c, x, y, radius, color)
      c.fill(Path.circle(x, y, radius), paint: color)
    end

    private def compass(c, x, y, radius, heading)
      disc(c, x, y, radius, SEA_INK)
      c.stroke(Path.circle(x, y, radius), paint: GOLD, style: Stroke.new(1.3_f32))
      16.times do |i|
        a = i * ::Math::PI / 8
        ux = ::Math.sin(a)
        uy = ::Math.cos(a)
        r = radius - (i % 4 == 0 ? 5 : 2.5)
        line(c, x + ux * r, y + uy * r, x + ux * radius, y + uy * radius, GOLD)
      end
      needle(c, x, y, radius * 0.71, heading)
    end

    private def needle(c, x, y, length, heading)
      vx, vy = -::Math.sin(heading), -::Math.cos(heading)
      {-1, 1}.each do |side|
        path = Path.build do |builder|
          builder.move_to(x + vx * length * side, y + vy * length * side)
          builder.line_to(x - vy * length * 0.31, y + vx * length * 0.31)
          builder.line_to(x + vy * length * 0.31, y - vx * length * 0.31)
          builder.close
        end
        c.fill(path, paint: side > 0 ? CYAN : GOLD)
      end
      disc(c, x, y, 1.9, PAPER)
    end

    private def tide_label(tide)
      cm = (tide.height * 100).round.to_i
      "#{tide.stage}   #{cm > 0 ? "+" : ""}#{cm} cm"
    end

    # A thin ink outline keeps the same lettering legible against white
    # surf and dark timber. Only rebuild the caption during its short fade.
    private def caption(screen, message, remaining)
      fade = (remaining * 30).ceil.to_i.clamp(0, 12)
      cached({:caption, screen.width, screen.height, message, fade}) do |canvas|
        opacity = fade / 12_f32
        scale = {screen.width / 720_f32, screen.height / 400_f32, 1_f32}.min
        canvas.scale(scale)
        style = Garnet::Text::ParagraphStyle.new(16_f32, screen.width / scale - 60)
        words = Garnet::Text::Paragraph.layout(message, @type, style)
        canvas.translate((screen.width / scale - words.width) / 2, screen.height / scale - 32 - words.height)
        ink = words.drawing(SEA_INK.with_alpha(0.85_f32 * opacity))
        { {-1, 0}, {0, -1}, {1, 0}, {0, 1} }.each do |offset_x, offset_y|
          canvas.save do
            canvas.translate(offset_x, offset_y)
            canvas.draw(ink)
          end
        end
        canvas.draw(words.drawing(PAPER.with_alpha(opacity)))
      end
    end

    private def ground_visible?(world, state)
      return true unless state.height(state.focus.x, state.focus.z)
      world.query(GroundTile, S::Drawables3D) do |_, tile, _|
        return true if tile.coord.x == (state.focus.x / CELL).floor.to_i &&
                       tile.coord.z == (state.focus.z / CELL).floor.to_i
      end
      false
    end

    private def opening(c, screen, island)
      c.fill(Path.rect(0, 0, screen.width, screen.height), paint: Color.srgb(0.035, 0.125, 0.18))
      c.translate(screen.width / 2, screen.height / 2)
      c.scale({screen.width / 680, screen.height / 440, 1.5_f32}.min)
      disc(c, 34, -64, 49, HUD::AMBER)
      # A lateen sail catching the first sunlight above the outriggers.
      c.fill(Path.build do |builder|
        builder.move_to(-102, 12)
        builder.quadratic_to(0, 29, 102, 7)
        builder.quadratic_to(67, 39, -60, 33)
        builder.close
      end, paint: GOLD)
      line(c, -38, -124, 2, 23, GOLD, 3)
      c.fill(Path.build do |builder|
        builder.move_to(-31, -118)
        builder.line_to(4, 8)
        builder.line_to(85, -4)
        builder.quadratic_to(66, -73, -31, -118)
        builder.close
      end, paint: PAPER)
      c.fill(Path.build do |builder|
        builder.move_to(-36, -94)
        builder.line_to(-86, 3)
        builder.line_to(-9, 6)
        builder.close
      end, paint: CYAN)
      3.times do |j|
        y = 46 + j * 8
        length = 136 - j * 33
        line(c, -length, y, length, y, j == 0 ? CYAN : HUD::GOLD_DIM)
      end
      centered(c, "T I D E W E A V E", 0, 78, 24, PAPER)
      title = island.solis? ? "Solis-Vela" : "Kora-Tali"
      centered(c, "Sounding the waters of #{title}", 0, 119, 14, GOLD)
    end

    private def centered(c, title, x, y, size, color)
      style = Garnet::Text::ParagraphStyle.new(size.to_f32, 600_f32)
      line_width = Garnet::Text::Paragraph.layout(title, @type, style).width
      text(c, title, x - line_width / 2, y, size, color, 600)
    end

    private def atlas(c, screen, state, book, helm, ship, tide)
      c.fill(Path.rect(0, 0, screen.width, screen.height), paint: HUD::SHADOW_SOFT)
      scale = {screen.width / (WIDTH + 48), screen.height / (HEIGHT + 48), 1.35_f32}.min
      c.translate((screen.width - WIDTH * scale) / 2, (screen.height - HEIGHT * scale) / 2)
      c.scale(scale)
      panel = HUD.chamfer_rect(0_f32, 0_f32, WIDTH, HEIGHT, 17_f32)
      c.fill(panel, paint: Color.srgb(0.023, 0.083, 0.132))
      c.stroke(panel, paint: GOLD, style: Stroke.new(1.5))
      chart_heading(c, state, book, helm, ship)
      tide_curve(c, tide)

      c.save do
        c.translate(28, 76)
        if base = @base
          c.draw_image(G::TextureRegion.new(base), Projection::WIDTH, Projection::HEIGHT)
          draw_routes(c)
          draw_places(c, book, helm.boarded? ? helm.destination.id : book.selected.site.id)
          x, y = @projection.project(ship)
          disc(c, x, y, 9, SEA_INK)
          needle(c, x, y, 9, helm.heading)
          unless helm.boarded?
            x, y = @projection.project(state.focus)
            disc(c, x, y, 6, SEA_INK)
            disc(c, x, y, 4, CYAN)
            disc(c, x, y, 2, PAPER)
          end
          chart_key(c)
        else
          centered(c, "Tracing the coastlines…", 512, 201, 16, MUTED)
        end
        c.stroke(Path.rect(0, 0, Projection::WIDTH, Projection::HEIGHT), paint: HUD::GOLD_DIM, style: Stroke.new(1.0))
      end
      chart_footer(c, book, helm)
    end

    private def tide_curve(c, tide)
      label = tide_label(tide)
      base = 439_f32
      line(c, base, 38, base + 66, 38, SEA_INK)
      last_y = 38_f32
      1.upto(24) do |i|
        y = 38_f32 - 9_f32 * ::Math.sin(i * ::Math::PI / 12).to_f32
        line(c, base + (i - 1) * 2.75, last_y, base + i * 2.75, y, MUTED, 1.5)
        last_y = y
      end
      disc(c, base + 66 * (tide.seconds / Ocean::Tide::PERIOD).to_f32,
        38_f32 - 9 * tide.height / Ocean::Tide::RANGE, 3.5, CYAN)
      text(c, label, 516, 28, 14, CYAN, 150)
    end

    private def chart_key(c)
      compass(c, 71, 83, 35, 0_f32)
      centered(c, "N", 71, 23, 15, PAPER)
      width = @projection.scale * 200
      line(c, 36, 152, 36 + width, 152, PAPER)
      3.times do |i|
        x = 36 + width * i / 2
        line(c, x, 147, x, 157, PAPER)
      end
      centered(c, "200 m", 36 + width / 2, 161, 12, MUTED)
      text(c, "K O R A - T A L I", 124, 183, 16, GOLD)
      text(c, "S O L I S - V E L A", 703, 19, 16, GOLD)
      text(c, "T H E   S H A T T E R E D   S E A", 318, 166, 13, MUTED)
    end

    private def draw_routes(c)
      ISLANDS.each do |island|
        island.trails.each do |trail|
          path = Path.build do |builder|
            trail.each_with_index do |point, i|
              x, y = @projection.project(island.world(point))
              i == 0 ? builder.move_to(x, y) : builder.line_to(x, y)
            end
          end
          c.stroke(path, paint: HUD::INK_BG, style: Stroke.new(2.6))
          c.stroke(path, paint: GOLD, style: Stroke.new(1.3))
        end
      end
      PASSAGES.each do |route|
        route.points.each_cons_pair do |a, b|
          n = (Course.range(a, b) * @projection.scale / 10).ceil.to_i
          n.times do |i|
            x, y = @projection.project(a + (b - a) * (i.to_f32 / n))
            disc(c, x, y, 1.6, CYAN)
          end
        end
      end
    end

    # Absolute positions on this edition of the chart keep the leader
    # lines from covering the harbour mouths and mountain switchbacks.
    LABELS = {
      "baloa" => {92, 392}, "marsh" => {11, 262}, "wood" => {74, 221},
      "grotto" => {209, 244}, "reef" => {228, 316},
      "solis" => {735, 388}, "pass" => {820, 293}, "crossing" => {812, 241},
      "grove" => {565, 248}, "limonara" => {576, 177}, "vento" => {890, 152},
      "spring" => {635, 69},
    }

    private def draw_places(c, book, selected)
      ISLANDS.each do |island|
        island.sites.each do |place|
          x, y = @projection.project(island.world(place.at))
          visited = book.discovered.includes?(place.id)
          if label = LABELS[place.id]?
            lx, ly = label
            size = place.id == island.id ? 16_f32 : 14_f32
            style = Garnet::Text::ParagraphStyle.new(size, 300_f32)
            w = Garnet::Text::Paragraph.layout(place.name, @type, style).width
            line(c, x, y, x.clamp(lx.to_f32, lx + w), ly + 12, PAPER, 0.9)
            c.fill(HUD.chamfer_rect(lx.to_f32 - 7, ly.to_f32 - 2, w + 14, size + 11, 5_f32), paint: SEA_INK)
            text(c, place.name, lx, ly, size, selected == place.id ? CYAN : visited ? GOLD : PAPER)
          end
          marker(c, x, y, visited)
          if place.id == selected
            c.stroke(Path.circle(x, y, 10), paint: CYAN, style: Stroke.new(2))
          elsif place.id == book.pin.try(&.site.id)
            c.fill(HUD.diamond_path(x, y, 4_f32), paint: CYAN)
          end
        end
      end
    end

    private def marker(c, x, y, visited)
      mark = HUD.diamond_path(x, y, 6_f32)
      c.fill(mark, paint: SEA_INK)
      c.stroke(mark, paint: visited ? GOLD : PAPER, style: Stroke.new(1.2))
      c.fill(HUD.diamond_path(x, y, 3_f32), paint: GOLD) if visited
    end
  end
end
