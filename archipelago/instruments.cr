module Garnet::Examples::Tideweave::Archipelago
  class Navigation
    KNOTS = 1.9438445_f32

    # Consult bearings, course and trim on the chart. These replace the
    # exploration totals and key while sailing, leaving the map clear.
    private def chart_heading(c, state, book, helm, ship)
      if helm.boarded?
        port = helm.destination
        text(c, port.sites.first.name, 32, 20, 26)
        text(c, directions(ship, port.world(port.berth)), 238, 29, 16, CYAN)
        status = helm.course ? "On course" : helm.anchor ? "Moored" : "At helm"
        text(c, "#{status}    #{(helm.speed * KNOTS).round(1)} kn", 681, 29, 15)
        rig = helm.rig
        side = rig.bearing < 0 ? "L" : "R"
        text(c, "Wind   #{(rig.wind_speed * KNOTS).round.to_i} kn   #{rig.bearing.abs.round.to_i}° #{side}", 879, 29, 15, GOLD)
      else
        if pin = book.pin
          text(c, pin.site.name, 32, 20, 24)
          text(c, directions(state.focus, pin.position), 286, 29, 15, CYAN)
        else
          text(c, "The Shattered Sea", 32, 20, 26)
        end
        count = ISLANDS.sum(&.sites.size)
        text(c, "#{book.discovered.size} / #{count}   Places visited", 671, 27, 15)
        text(c, "#{book.knots.size} / #{CORD_COUNT}   Tali-Cords", 889, 27, 15, GOLD)
      end
    end

    private def directions(from, to)
      distance = Course.range(from, to)
      distance < 4 ? "Here" : "#{Navigation.distance(distance)}  #{Navigation.bearing(to - from)}"
    end

    private def chart_footer(c, book, helm)
      text(c, "M   /   Esc     Close", 925, 538, 14, GOLD)
      if book.read_only?
        text(c, "Unable to save this voyage", 32, 538, 14, HUD::CORAL)
      elsif helm.boarded?
        key = Pilot.turn(helm.rig.bearing)
        turn = key ? "#{key}   Turn for best wind" : "Best wind angle"
        text(c, turn, 32, 538, 14)
        text(c, Pilot.trim(helm.rig), 235, 538, 14, CYAN)
      elsif book.discovered.includes?(book.selected.site.id)
        text(c, book.selected.site.hint, 32, 538, 14, PAPER, 418)
      else
        marker(c, 43_f32, 548_f32, true)
        text(c, "Visited", 58, 538, 14)
        marker(c, 148_f32, 548_f32, false)
        text(c, "Unvisited", 164, 538, 14)
        disc(c, 272, 548, 5, CYAN)
        text(c, "Koa", 286, 538, 14)
        needle(c, 361, 548, 10, -0.65)
        text(c, "Paraw", 377, 538, 14)
      end
      if helm.boarded?
        action = helm.course ? "Cancel course" : "Follow course"
        text(c, "R   Change port       F   #{action}", 467, 538, 14, MUTED)
      else
        action = book.pin == book.selected ? "Unmark" : "Mark"
        text(c, "A / D    Select", 463, 538, 14, MUTED)
        text(c, "Enter    #{action} #{book.selected.site.name}", 600, 538, 14, CYAN, 300)
      end
    end

    private def lost_at_sea(c, screen, helm)
      c.fill(Path.rect(0, 0, screen.width, screen.height), paint: Color.srgb(0.02, 0.065, 0.11, 0.62))
      c.translate(screen.width / 2, screen.height / 2)
      c.scale({screen.width / 580, screen.height / 325, 1.25_f32}.min)
      centered(c, "Lost at sea", 0, -42, 31, PAPER)
      centered(c, "Enter    Return to #{helm.last_port.sites.first.name}", 0, 14, 16, GOLD)
    end
  end
end
