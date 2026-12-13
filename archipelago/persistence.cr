require "garnet-storage"
require "./journal"

module Garnet::Examples::Tideweave::Archipelago
  # Serializable values only. Never retain a cell, entity, asset handle
  # or physics identifier in the logbook.
  class Voyage
    include JSON::Serializable

    property player : Tuple(Float32, Float32, Float32)
    property hull : Tuple(Float32, Float32, Float32)
    property yaw : Float32
    property mode : String
    property destination : String
    property quality : String
    property discovered : Array(String)
    property knots : Array(String)
    property pin : String?
    property tide_time : Float64 = 0.0
    property? following : Bool = false
    property? tied : Bool = false
    property sheet : Float32 = 34_f32
    property? capsized : Bool = false
    property side : Float32 = 1_f32
    property crossing : Float32 = 0_f32
    property last_port : String?
    property shark : SharkTrail?

    def initialize
      @player = {-2_f32, 0.325_f32, 8.5_f32}
      @hull = {BALOA.berth.x, SEA, BALOA.berth.z}
      @yaw = Course.outward(BALOA)
      @mode = "land"
      @destination = SOLIS.id
      @quality = "High"
      @discovered = [] of String
      @knots = [] of String
    end

    def valid? : Bool
      {player, hull}.all? { |point| point.all? { |value| value.finite? && value.abs < 1_000_000 } } &&
        yaw.finite? && tide_time.finite? && (0.0...Ocean::Tide::PERIOD).includes?(tide_time) &&
        valid_rig? &&
        (!last_port || ISLANDS.any? { |island| island.id == last_port }) && shark.try(&.valid?) != false &&
        ISLANDS.any? { |island| island.id == destination } && !!Ocean::QualityPreset.parse?(quality)
    end

    private def valid_rig?
      modes = capsized? ? %w[land swimming keel rope lost] : %w[land sailing swimming lost]
      modes.includes?(mode) && (Ocean::SailTrim::CLOSE..Ocean::SailTrim::EASED).includes?(sheet) &&
        (0_f32..1_f32).includes?(crossing) && side.abs == 1 && (mode == "rope" || crossing.zero?)
    end

    def apply(world, koa, book) : Nil
      book.discovered.concat(discovered)
      book.knots.concat(knots)
      book.restore_pin(pin)
      ocean = world.resource(Ocean::Simulation)
      ocean.apply_preset(Ocean::QualityPreset.parse(quality))
      ocean.restore_tide(tide_time)
      world.resource(SeaLife).resume = shark unless mode == "lost" || mode == "land"
      point = V.new(*player)
      koa << S::Transform3D.new(position: point)
      world.resource(State).landing = point if mode == "land"
      ocean.set_focus(point.x, point.z)
      Ocean::SwimmingPlugin.enter_water_at(world, koa, point) if mode == "swimming"
    end

    def launch(helm) : V
      point = V.new(*hull)
      helm.destination = ISLANDS.find! { |island| island.id == destination }
      helm.last_port = ISLANDS.find { |island| island.id == last_port } ||
                       (helm.destination == BALOA ? SOLIS : BALOA)
      helm.lost = mode == "lost"
      helm.heading = helm.launch_yaw = yaw
      helm.rig.sheet = sheet
      if capsized?
        helm.righting.capsize(side)
        helm.righting.climb if mode == "keel" || mode == "rope"
        helm.righting.grab(crossing) if mode == "rope"
      end
      helm.boarded = mode == "sailing"
      helm.anchor = point if !helm.boarded? || tied?
      helm.course = Course.join(point, helm.destination) if helm.boarded? && following?
      point
    end

    private def self.crew_mode(helm, swim)
      return "lost" if helm.lost?
      return "rope" if helm.righting.stage.rope?
      return "keel" if helm.righting.on_keel?
      return "sailing" if helm.boarded?
      return "swimming" if swim.swimming? || swim.climbing?
      "land"
    end

    def self.capture(world, book) : Voyage?
      helm = world.resource(Ocean::SailingState)
      boat = helm.boat || return
      return if boat.dead?
      koa = world.first?(S::CharacterController3D).try(&.first) || return
      plugin = world.plugin(Garnet::Physics3D::Scene::Plugin)
      body = plugin.body?(boat) || return
      hull = plugin.physics(boat).pose(body).position
      swim = world.resource(Ocean::SwimState)
      point = koa[S::Transform3D].position
      # Return to a stable endpoint if the player quit mid-mantle or jump.
      point = swim.jump_from if swim.jumping?
      point = swim.climb_from if swim.climbing?
      record = new
      record.player = {point.x, point.y, point.z}
      record.hull = {hull.x, hull.y, hull.z}
      line = helm.righting
      record.mode = crew_mode(helm, swim)
      record.last_port = helm.last_port.id
      record.shark = world.resource(SeaLife).snapshot unless helm.lost? || record.mode == "land"
      record.sheet = helm.rig.sheet
      record.capsized = line.inverted?
      record.side = line.side
      record.crossing = line.crossing
      record.yaw = helm.heading
      record.tied = !helm.anchor.nil?
      record.following = !helm.course.nil?
      record.destination = helm.destination.id
      record.quality = world.resource(Ocean::Simulation).settings.preset.to_s
      record.tide_time = world.resource(Ocean::Simulation).tide.seconds
      record.discovered = book.discovered.to_a.sort!
      record.knots = book.knots.to_a.sort!
      record.pin = book.pin.try(&.site.id)
      record
    end
  end

  class Logbook
    getter error : String?
    @slots : Garnet::Storage::Saves(Voyage)

    def initialize(storage : Garnet::Storage)
      @slots = storage.saves(Voyage, version: 1)
    end

    def restore : Voyage?
      voyage = @slots.load?("voyage")
      if voyage && !voyage.valid?
        @error = "Unrecognized voyage data"
        return
      end
      voyage
    rescue ex : Garnet::Storage::Error | OverflowError
      @error = ex.message || "Failed to load voyage"
      nil
    end

    def write(voyage : Voyage) : Nil
      return if @error || !voyage.valid?
      @slots.save("voyage", voyage)
    rescue ex : Garnet::Storage::Error
      @error = ex.message || "Failed to save voyage"
    end
  end

  # Desktop opts into disk persistence. Preview, editing and unattended
  # captures don't touch a player's slot. One outstanding write at a time
  # preserves ordering and keeps atomic file flushes off the frame thread.
  class Persistence
    include Garnet::Plugin

    getter resume : Voyage?
    @log : Logbook
    @started = false
    @elapsed = 0_f32
    @pending : Garnet::Jobs::Future(Nil)?
    @previous : String?

    def initialize(storage : Garnet::Storage)
      @log = Logbook.new(storage)
      @resume = @log.restore
    end

    def build(world : Garnet::World) : Nil
      book = world.resource(Journal)
      report_error(book)
      world.schedule.add(:update, order: -60, name: "tideweave.voyage.restore") do |ecs, _|
        next if @started || !ecs.first?(Overworld)
        if koa = ecs.first?(S::CharacterController3D).try(&.first)
          @resume.try &.apply(ecs, koa, book)
          @started = true
        end
      end
      world.schedule.add(:post_update, order: 110, name: "tideweave.voyage.save") do |ecs, seconds|
        next if book.read_only?
        next unless @started && ecs.resource(State).ready?
        @elapsed += seconds
        if pending = @pending
          next unless pending.done?
          pending.wait
          @pending = nil
          report_error(book)
        end
        next if @elapsed < 12 && !book.dirty?
        @elapsed = 0_f32
        book.dirty = false
        if record = snapshot(ecs, book)
          @pending = ecs.jobs.submit { @log.write(record) }
        end
      end
    end

    def close(world : Garnet::World) : Nil
      @pending.try &.wait
      book = world.resource(Journal)
      return unless @started && world.resource(State).ready?
      snapshot(world, book).try { |record| @log.write(record) }
      report_error(book)
    end

    private def snapshot(world, book)
      return if book.read_only? || world.resource(Encounter::TurnRibbon).active?
      record = Voyage.capture(world, book) || return
      json = record.to_json
      return if @previous == json
      @previous = json
      record
    end

    private def report_error(book)
      return if book.read_only?
      error = @log.error || return
      STDERR.puts "Tideweave could not use the voyage slot. #{error}"
      book.tell("Unable to save this voyage", 5_f32)
      book.read_only = true
    end
  end
end
