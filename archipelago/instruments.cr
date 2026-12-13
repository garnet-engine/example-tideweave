module Garnet::Examples::Tideweave::Archipelago
  class Navigation
    alias Trim = Ocean::SailTrim
    KNOTS = 1.9438445_f32

    private def wind_panel(c, h, helm, hunt)
      rig = helm.rig
      y = h - 198_f32
      c.fill(HUD.chamfer_rect(18_f32, y, 321_f32, 122_f32, 10_f32), paint: SEA_INK)
      wind_rose(c, 74_f32, y + 60, rig)
      direction = rig.bearing < 0 ? "L" : "R"
      wind = (rig.wind_speed * KNOTS).round.to_i
      text(c, "WIND   #{wind} kn     /     #{rig.bearing.abs.round.to_i}° #{direction}", 129, y + 11, 12, MUTED)
      title = if rig.in_irons?
                "Headwind"
              elsif rig.canvas < 0.05
                helm.throttle < 0 ? "Backing" : "Sail down"
              else
                amount = rig.canvas > Trim::WORKING + 0.03 ? "Full" : "Reefed"
                "#{amount}    /    #{(rig.power * 100).round.to_i}% catch"
              end
      text(c, title, 129, y + 28, 16, rig.in_irons? ? HUD::CORAL : CYAN)
      sheet_gauge(c, y + 61, rig)
      text(c, Pilot.trim(rig), 129, y + 72, 13, GOLD)
      hint = if hunt.try(&.charging?)
               "Evade the charge"
             elsif helm.storm > 0.35_f32
               "Watch the crests"
             elsif helm.course
               "Course trims the sail"
             elsif key = Pilot.turn(rig.bearing)
               "#{key}   Turn for best wind"
             else
               "Best wind angle"
             end
      text(c, hint, 129, y + 91, 13, PAPER)
    end

    # Bow up. The white arrow points downwind from the source. The red
    # arc stalls the boat. The two turquoise arcs are the fast reaches.
    private def wind_rose(c, x, y, rig)
      disc(c, x, y, 41, HUD::INK_BG)
      c.stroke(Path.circle(x, y, 40), paint: HUD::GOLD_DIM, style: Stroke.new(1.5_f32))
      24.times do |i|
        a = i * ::Math::PI / 12
        ux, uy = ::Math.sin(a), -::Math.cos(a)
        r = i % 6 == 0 ? 30 : 35
        line(c, x + ux * r, y + uy * r, x + ux * 39, y + uy * 39, MUTED)
      end
      band(c, x, y, -Trim::NO_GO, Trim::NO_GO, HUD::CORAL)
      band(c, x, y, Trim::FAST.begin, Trim::FAST.end, CYAN)
      band(c, x, y, -Trim::FAST.end, -Trim::FAST.begin, CYAN)
      boat = Path.build do |b|
        b.move_to(x, y - 14)
        b.line_to(x + 6, y + 1)
        b.line_to(x + 4, y + 12)
        b.line_to(x - 4, y + 12)
        b.line_to(x - 6, y + 1)
        b.close
      end
      c.fill(boat, paint: GOLD)
      angle = rig.bearing / Trim::DEGREES
      dx, dy = ::Math.sin(angle), -::Math.cos(angle)
      line(c, x + dx * 46, y + dy * 46, x + dx * 22, y + dy * 22, PAPER, 3)
      {-1, 1}.each do |sign|
        line(c, x + dx * 30 - dy * 7 * sign, y + dy * 30 + dx * 7 * sign, x + dx * 20, y + dy * 20, PAPER, 3)
      end
    end

    private def band(c, x, y, first, last, color)
      arc = Path.build do |b|
        (first..last).each do |i|
          a = i / Trim::DEGREES
          px, py = x + ::Math.sin(a) * 40, y - ::Math.cos(a) * 40
          i == first ? b.move_to(px, py) : b.line_to(px, py)
        end
      end
      c.stroke(arc, paint: color, style: Stroke.new(6_f32))
    end

    private def sheet_gauge(c, y, rig)
      scale = 179_f32 / (Trim::EASED - Trim::CLOSE)
      current = 134_f32 + (rig.sheet - Trim::CLOSE) * scale
      goal = 134_f32 + (rig.target - Trim::CLOSE) * scale
      line(c, 129, y, 319, y, HUD::GOLD_DIM, 3)
      line(c, {goal - 12, 129_f32}.max, y, {goal + 12, 319_f32}.min, y, CYAN, 6)
      c.fill(HUD.diamond_path(current, y, 7.5_f32), paint: SEA_INK)
      c.fill(HUD.diamond_path(current, y, 5.5_f32), paint: GOLD)
    end

    private def squall_panel(c, helm)
      c.fill(HUD.chamfer_rect(18_f32, 88_f32, 343_f32, 70_f32, 8_f32), paint: SEA_INK)
      rough = helm.storm > 0.55_f32
      title = rough ? "BREAKING WAVES" : "SQUALL"
      action = "Keep the bow into the waves"
      alert = GOLD
      if crest = helm.crest
        side = crest.side < 0 ? "LEFT" : "RIGHT"
        title = "CREST FROM THE #{side}"
        action = crest.side < 0 ? "A   Turn into the wave" : "D   Turn into the wave"
        alert = HUD::CORAL if helm.rig.canvas > 0.60 || crest.height > 1.85
        progress = 1_f32 - crest.eta / Ocean::Breaker::LOOKAHEAD
        line(c, 34, 148, 345, 148, HUD::GOLD_DIM, 3)
        line(c, 34, 148, 34 + 311 * progress, 148, alert, 4)
      end
      if helm.heel_degrees.abs > 48
        title = "CAPSIZE RISK"
        alert = HUD::CORAL
      end
      action = "Release Shift to reef" if helm.rig.canvas > 0.60
      text(c, title, 34, 98, 12, alert)
      text(c, action, 34, 117, 15)
      text(c, "Heel   #{helm.heel_degrees.abs.round.to_i}°", 258, 98, 12, MUTED)
    end

    private def shark_warning(helm, hunt, urgent)
      return {"SHARK LEAVING", "You broke away"} if hunt.phase.leave?
      return {"SHARK CIRCLING", "Stay on the hull"} if helm.righting.on_keel?
      return {"SHARK IN THE WATER", "Get out of the water!"} unless helm.boarded?
      side = hunt.side > 0 ? "RIGHT" : "LEFT"
      if urgent
        return {"CHARGE FROM THE #{side}", hunt.side > 0 ? "A   Turn left now" : "D   Turn right now"}
      end
      advice = if helm.speed > SharkHunt::PACE
                 "Keep your lead"
               elsif helm.storm > 0.35_f32
                 "Dodge on the next charge"
               else
                 "Catch the wind to escape"
               end
      {"SHARK   /   #{side}", advice}
    end

    private def shark_panel(c, w, h, helm, hunt)
      x, y = w - 318_f32, h - 164_f32
      c.fill(HUD.chamfer_rect(x, y, 300_f32, 88_f32, 10_f32), paint: SEA_INK)
      urgent = hunt.charging?
      threat, advice = shark_warning(helm, hunt, urgent)
      text(c, threat, x + 16, y + 11, 13, hunt.phase.leave? ? CYAN : HUD::CORAL)
      text(c, "#{hunt.gap.round.to_i} m", x + 243, y + 11, 13, PAPER)
      text(c, advice, x + 16, y + 32, 16)
      if urgent && helm.boarded?
        t = hunt.phase.rush? ? 1_f32 : hunt.elapsed / SharkHunt::WARNING
        line(c, x + 16, y + 68, x + 284, y + 68, HUD::GOLD_DIM, 3)
        line(c, x + 16, y + 68, x + 16 + 268 * t, y + 68, HUD::CORAL, 4)
      elsif helm.boarded?
        text(c, "Escape   #{(SharkHunt::PACE * KNOTS).ceil.to_i}+ kn      Dodged   #{hunt.dodges} / 2", x + 16, y + 58, 13, MUTED)
      else
        text(c, "A bite is fatal", x + 16, y + 58, 13, MUTED)
      end
    end

    private def righting_panel(c, w, h, helm)
      rope = helm.righting
      x, y = (w - 240_f32) / 2, h - 127_f32
      c.fill(HUD.chamfer_rect(x, y, 240_f32, 56_f32, 7_f32), paint: SEA_INK)
      label = if rope.taut?
                "4   /   LEAN OUT"
              elsif rope.stage.rope?
                "3   /   CROSS THE KEEL"
              elsif rope.on_keel?
                "2   /   TAKE THE ROPE"
              else
                "1   /   CAPSIZED"
              end
      centered(c, label, x + 120, y + 10, 13, GOLD)
      heel = ((180_f32 - helm.heel_degrees.abs.to_f32) / 90_f32).clamp(0_f32, 1_f32)
      stage = rope.on_keel? ? (rope.stage.rope? ? (rope.taut? ? 3 : 2) : 1) : 0
      progress = rope.taut? ? heel : rope.crossing
      4.times do |i|
        start = x + 17 + 53 * i
        line(c, start, y + 39, start + 47, y + 39, i < stage ? CYAN : HUD::GOLD_DIM, 4)
        line(c, start, y + 39, start + 47 * progress, y + 39, GOLD, 4) if i == stage && progress > 0
      end
    end

    private def lost_at_sea(c, screen, helm)
      c.fill(Path.rect(0, 0, screen.width, screen.height), paint: Color.srgb(0.02, 0.065, 0.11, 0.69))
      c.translate(screen.width / 2, screen.height / 2)
      c.scale({screen.width / 580, screen.height / 325, 1.25_f32}.min)
      panel = HUD.chamfer_rect(-252_f32, -108_f32, 504_f32, 216_f32, 18_f32)
      c.fill(panel, paint: SEA_INK)
      c.stroke(panel, paint: HUD::GOLD_DIM, style: Stroke.new(1.5_f32))
      centered(c, "T H E   S H A T T E R E D   S E A", 0, -83, 12, GOLD)
      centered(c, "Lost at sea", 0, -54, 31, PAPER)
      centered(c, "A shark caught Koa in the water.", 0, -4, 16, MUTED)
      line(c, -190, 36, 190, 36, HUD::GOLD_DIM)
      centered(c, "Enter    Return to #{helm.last_port.sites.first.name} pier", 0, 54, 17, CYAN)
    end
  end
end
