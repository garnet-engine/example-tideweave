require "./course"

module Garnet::Examples::Tideweave::Archipelago
  # Stable site keys survive unloads and new entity handles on revisits.
  struct Knot < Garnet::Component
    getter id : String

    def initialize(@id : String)
    end
  end

  record Cord, id : String, at : V, reading : String

  BALOA_CORDS = [
    Cord.new("marsh", BOARDWALK + V.new(1, 0, 2.85), "Two loose loops. Leave a gap for the rising tide."),
    Cord.new("wood", WOOD + V.new(-4, 0, -3), "Root over root. A path runs beneath the banyans."),
    Cord.new("grotto", CAVE + V.new(2.9, 0, -3), "A shard of sea glass sings the note of a faraway bell."),
    Cord.new("reef", REEF + V.new(-3, 0, 1), "A shell points east. The current turns toward Solis."),
  ]
  SOLIS_CORDS = [
    Cord.new("pass", PASS + V.new(3, 0, -4), "Three bell knots. The wind carries word of rain."),
    Cord.new("crossing", CROSSING + V.new(-7, 0, -3), "One line splits in two. Neither branch runs dry."),
    Cord.new("grove", GROVE + V.new(-3, 0, 4), "Olive twine binds the arches after a tremor."),
    Cord.new("limonara", LIMONARA + V.new(-2, 0, 8), "A twist of peel. The growers share their first harvest."),
    Cord.new("vento", VENTO + V.new(5, 0, 10), "Eight loops turn like sails. Flour for every street."),
    Cord.new("spring", SPRING + V.new(-2, 0, 1), "The last strand belongs to the spring itself."),
  ]
  CORD_COUNT = BALOA_CORDS.size + SOLIS_CORDS.size

  record ChartPlace, site : Site, position : V

  class Journal
    PLACES = ISLANDS.flat_map { |island| island.sites.map { |site| ChartPlace.new(site, island.world(site.at)) } }
    getter discovered = Set(String).new
    getter knots = Set(String).new
    getter site : Site?
    getter? chart_open = false
    getter pin : ChartPlace?
    @cursor = 0
    property notice : String = ""
    getter remaining = 0_f32
    property? dirty = false
    property? read_only = false

    def chart_open=(open : Bool)
      if open
        id = @pin.try(&.site.id) || @site.try(&.id)
        @cursor = PLACES.index { |place| place.site.id == id } || 0
      end
      @chart_open = open
    end

    def select(step : Int32) : Nil
      @cursor = (@cursor + step) % PLACES.size
    end

    def selected : ChartPlace
      PLACES[@cursor]
    end

    def toggle_pin : Nil
      @pin = @pin == selected ? nil : selected
      @dirty = true
      @chart_open = false
    end

    def restore_pin(id : String?) : Nil
      @pin = PLACES.find { |place| place.site.id == id }
    end

    def tell(message : String, seconds = 4_f32)
      @notice = message
      @remaining = seconds
    end

    # A save warning may arrive before the first playable frame.
    # Only spend its display time while the caption is on screen.
    def advance_notice(seconds : Float32) : Nil
      @remaining = {@remaining - seconds, 0_f32}.max
    end

    def collect(cord : Cord) : Nil
      return unless @knots.add?(cord.id)
      @dirty = true
      if @knots.size == CORD_COUNT
        tell("Tali-Cord complete   /   Two shores, one current.", 7_f32)
      else
        tell(cord.reading, 5_f32)
      end
    end

    def visit(chart) : Nil
      island = chart.island
      point = island.local(chart.focus)
      @site = nil
      nearest = Float32::INFINITY
      island.sites.each do |spot|
        distance = Course.range(spot.at, point)
        if distance <= spot.radius && distance < nearest
          @site = spot
          nearest = distance
        end
      end
      return unless spot = @site
      @dirty = true if @discovered.add?(spot.id)
    end
  end

  class Scenery
    private def cords
      (@island.solis? ? SOLIS_CORDS : BALOA_CORDS).each do |cord|
        next unless owns?(cord.at.x, cord.at.z)
        pos = cord.id == "marsh" ? cord.at : grounded(cord.at.x, cord.at.z)
        next unless marker = feature(:cord, pos)
        marker << Knot.new(cord.id)
        bind_cord(marker, cord)
      end
    end

    private def bind_cord(marker, cord)
      read = ->(event : D::TriggerEvent) do
        if world = event.world
          book = world.resource(Journal)
          book.collect(cord)
          world.resource(DialogueLog) { DialogueLog.new }.record("Tali-Cord", cord.reading)
        end
        nil
      end
      link = D::ActionLink(D::TriggerEvent).new("tideweave.read_cord", 1, {"site" => JSON::Any.new(cord.id)}, read)
      marker << D::TriggerZone.new(radius: 3.6_f32, actor_tag: "player", on_interact: link)
    end
  end
end
