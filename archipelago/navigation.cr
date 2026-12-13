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
    @key = 0_u64
    @shown = false
    @last_size = {0_f32, 0_f32}
    @timer = 0_f32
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
        journal = ecs.resource(Journal)
        size = {screen.width, screen.height}
        @timer -= seconds
        if journal.chart_open? != @shown || size != @last_size || @timer <= 0 || !@cached
          @shown = journal.chart_open?
          @timer = ecs.resource(Ocean::SailingState).aboard? ? 0.0667_f32 : 0.12_f32
          @last_size = size
          refresh(ecs, state, journal, screen)
        end
        if output = @cached
          ecs.resource(Garnet::Scene::RenderQueue).submit(output, Garnet::Scene::RenderQueue::UI)
        end
      end
    end

    private def refresh(world, state, book, screen)
      helm = world.resource(Ocean::SailingState)
      ship = boat_position(helm)
      sailing = helm.boarded?
      hunt = world.resource(SeaLife).hunt
      tide = world.resource(Ocean::Simulation).tide
      survey_chart(world) if book.chart_open?
      banner = book.remaining > 0 ? book.notice : ""
      message = prompt(world, state, helm, ship)
      title = book.site.try(&.name) || ocean_or_land(state)
      @presented ||= state.ready? && ground_visible?(world, state)
      waiting = !@presented
      status = {book.chart_open?, screen.width, screen.height, waiting, title, banner, message, sailing,
                book.knots.size, book.discovered.size, book.read_only?, helm.in_shallows?, helm.destination.id,
                !!helm.course, !!helm.anchor, !!@base, sailing || book.chart_open? ? tide.seconds.to_i // 3 : 0}
      key = navigation_key(status, state, book, helm, hunt)
      return if key == @key && @cached
      @key = key
      @cached = G::Drawing.record do |canvas|
        if waiting
          opening(canvas, screen, state.island)
        elsif helm.lost?
          lost_at_sea(canvas, screen, helm)
        elsif book.chart_open?
          atlas(canvas, screen, state, book, helm, ship, tide)
        else
          ribbon(canvas, screen, book, helm, state, title, banner, message, tide, hunt)
        end
      end
    end

    private def boat_position(helm)
      helm.boat.try { |boat| @scene.world_position_3d(boat) } || BALOA.berth
    end

    private def survey_chart(world)
      return if @base
      survey = @survey ||= world.jobs.submit { @projection.paint }
      return unless survey.done?
      @base = G::Texture.new(survey.wait)
      @survey = nil
    end

    private def navigation_key(status, state, book, helm, hunt)
      sailing = helm.boarded?
      live = sailing || book.chart_open? || !!book.pin
      rig = helm.rig
      wind = {rig.bearing.round.to_i, rig.target.round.to_i, rig.sheet.round.to_i, (rig.power * 100).to_i,
              (rig.wind_speed * 2).round.to_i, (rig.canvas * 10).to_i, (helm.storm * 20).round.to_i} if sailing
      seas = {helm.heel_degrees.round.to_i, helm.crest.try(&.side), helm.crest.try { |lip| (lip.eta * 15).to_i }} if sailing && helm.storm > 0.12
      rope = helm.righting
      recovery = {rope.stage, (rope.crossing * 100).to_i, helm.heel_degrees.round.to_i} if rope.inverted?
      threat = {hunt.phase, hunt.hits, hunt.dodges, hunt.gap.round.to_i, (hunt.elapsed * 15).to_i} if hunt
      {status, wind, seas, recovery, threat, helm.lost?, book.selected.site.id, book.pin.try(&.site.id),
       live ? state.focus.x.to_i : 0, live ? state.focus.z.to_i : 0,
       sailing ? (helm.speed * 10).round.to_i : 0, sailing ? (helm.heading * 100).round.to_i : 0}.hash
    end

    private def ocean_or_land(state)
      if (state.height(state.focus.x, state.focus.z) || SEA) > SEA
        state.island.solis? ? "Solis-Vela" : "Kora-Tali"
      else
        "The Shattered Sea"
      end
    end

    private def helm_prompt(state, helm, ship)
      dest = state.island.world(state.island.berth)
      if Course.range(ship, dest) <= 12 && state.ready?
        return "G   Step onto #{state.island.sites.first.name} pier       W   Sail       A D   Steer       F   Follow course"
      end
      return "Shallows    /    S   Back away from the reef" if helm.in_shallows?
      return "A D   Take helm       Shift   Full sail       F   Cancel course       R   Turn back       G   Swim" if helm.course
      "W   Sail       S   Back       A D   Steer       Z X   Trim       Shift   Full sail       F   Follow course       G   Swim"
    end

    private def prompt(world, state, helm, ship)
      return helm_prompt(state, helm, ship) if helm.boarded?
      distance = Course.range(state.focus, ship)
      swim = world.resource(Ocean::SwimState)
      return "" if helm.lost? || swim.climbing?
      return Pilot.recovery(helm.righting, distance) if helm.righting.on_keel? || (swim.swimming? && helm.righting.inverted?)
      if swim.swimming?
        return "E   Climb aboard        W A S D   Swim" if distance <= Ocean::SwimmingPlugin::BOAT_BOARD_DIST
        return "W A S D   Swim       Shift   Sprint       E   Climb"
      end
      return "E   Board paraw" if distance <= 10.4
      label = nearby_action(world, state)
      return label unless label.empty?
      return "Paraw   #{Navigation.distance(distance)}  #{Navigation.bearing(ship - state.focus)}    /    E   Board at the pier" if distance < 42
      ""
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

    private def ribbon(c, screen, book, helm, state, title, banner, message, tide, hunt)
      scale = {screen.width / 920_f32, screen.height / 530_f32, 1_f32}.min
      w, h = screen.width / scale, screen.height / scale
      c.scale(scale)
      location_panel(c, state, title, book, helm)
      depth = helm.boarded? ? 61_f32 : 38_f32
      c.fill(HUD.chamfer_rect(w - 168, 18_f32, 150_f32, depth, 7_f32), paint: HUD::INK_BG)
      text(c, "M", w - 152, 27, 14, GOLD)
      text(c, "Sea chart", w - 126, 27, 14)
      c.fill(HUD.diamond_path(w - 42, 37_f32, 4_f32), paint: CYAN)
      text(c, tide_label(tide), w - 152, 50, 12, CYAN, 129) if helm.boarded?
      if book.read_only?
        text(c, "Save unavailable", w - 161, depth + 24, 14, HUD::CORAL)
      end
      if helm.boarded?
        wind_panel(c, h, helm, hunt)
        squall_panel(c, helm) if helm.storm > 0.12_f32
      elsif helm.righting.inverted?
        righting_panel(c, w, h, helm)
      end
      shark_panel(c, w, h, helm, hunt) if hunt
      unless message.empty?
        strip(c, w, h - 61, message, PAPER)
      end
      unless banner.empty? || (helm.boarded? && helm.storm > 0.12_f32)
        strip(c, w, 92_f32, banner, GOLD)
      end
    end

    private def location_panel(c, state, title, book, helm)
      sailing = helm.boarded?
      pin = book.pin unless sailing
      width = sailing || pin ? 343_f32 : 251_f32
      c.fill(HUD.chamfer_rect(18_f32, 18_f32, width, pin ? 85_f32 : 61_f32, 10_f32), paint: HUD::INK_BG)
      heading = pin ? Course.bearing(pin.position - state.focus) : sailing ? helm.heading : 0_f32
      compass(c, 50, 48, 21, heading)
      if sailing
        course_line(c, helm, state.focus)
      else
        area = title == "The Shattered Sea" ? "OPEN WATER" : state.island.solis? ? "SOLIS-VELA" : "KORA-TALI"
        text(c, area, 84, 27, 11, GOLD)
        text(c, title, 84, 42, 17)
        pin_distance(c, pin, state.focus) if pin
      end
    end

    private def course_line(c, helm, point)
      target = helm.destination.world(helm.destination.berth) - point
      meters = Course.range(point, helm.destination.world(helm.destination.berth))
      course = helm.course ? "ON COURSE" : helm.anchor ? "MOORED" : "AT HELM"
      text(c, "#{course}    /    #{(helm.speed * 1.944).round(1)} kn", 84, 27, 11, CYAN)
      text(c, "#{helm.destination.sites.first.name}    #{Navigation.distance(meters)}  #{Navigation.bearing(target)}", 84, 43, 16)
    end

    private def pin_distance(c, pin, focus)
      delta = pin.position - focus
      range = Course.range(focus, pin.position)
      bearing = range < 4 ? "Here" : "#{Navigation.distance(range)}  #{Navigation.bearing(delta)}"
      c.fill(HUD.diamond_path(50_f32, 82_f32, 5_f32), paint: CYAN)
      text(c, "#{pin.site.name}    #{bearing}", 84, 70, 15, CYAN)
    end

    private def strip(c, screen_width, y, message, color)
      style = Garnet::Text::ParagraphStyle.new(14_f32, screen_width - 90)
      width = Garnet::Text::Paragraph.layout(message, @type, style).width.ceil + 40_f32
      x = (screen_width - width) / 2
      c.fill(HUD.chamfer_rect(x, y, width, 36_f32, 8_f32), paint: SEA_INK)
      line(c, x + 12, y, x + width - 12, y, HUD::GOLD_DIM)
      text(c, message, x + 19, y + 8, 14, color, width - 28)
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
      text(c, "The Shattered Sea", 32, 20, 26)
      text(c, "P A S S A G E   C H A R T", 281, 33, 11, GOLD)
      tide_curve(c, tide)
      count = ISLANDS.sum(&.sites.size)
      text(c, "#{book.discovered.size} / #{count}   Places visited", 671, 27, 15, PAPER)
      text(c, "#{book.knots.size} / #{CORD_COUNT}   Tali-Cords", 889, 27, 15, GOLD)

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
      marker(c, 43_f32, 548_f32, true)
      text(c, "Visited", 58, 538, 14)
      marker(c, 148_f32, 548_f32, false)
      text(c, "Unvisited", 164, 538, 14)
      disc(c, 272, 548, 5, CYAN)
      text(c, "Koa", 286, 538, 14)
      needle(c, 361, 548, 10, -0.65)
      text(c, "Paraw", 377, 538, 14)
      text(c, "M   /   Esc     Close", 925, 538, 14, GOLD)
      if helm.boarded?
        action = helm.course ? "Cancel course" : "Follow course"
        text(c, "R   Change port       F   #{action}       Q   Quality", 467, 538, 14, MUTED, 435)
      else
        action = book.pin == book.selected ? "Unmark" : "Mark"
        text(c, "A / D    Select", 463, 538, 14, MUTED)
        text(c, "Enter    #{action} #{book.selected.site.name}", 600, 538, 14, CYAN, 300)
      end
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
