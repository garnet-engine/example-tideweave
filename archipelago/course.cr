require "./chart"

module Garnet::Examples::Tideweave::Archipelago
  # A course supplies the same three inputs as the keyboard. It never
  # writes a pose or a velocity. The helmsman can take over at any time.
  class Course
    getter destination : Island
    getter target : V
    getter route : Passage
    @points : Array(V)
    @leg : Int32
    @direction : Int32

    def self.range(a : V, b : V) : Float32
      ::Math.hypot(a.x - b.x, a.z - b.z).to_f32
    end

    def self.bearing(delta : V) : Float32
      ::Math.atan2(-delta.x, -delta.z).to_f32
    end

    def self.outward(port : Island) : Float32
      route = PASSAGES.find!(&.other(port))
      path = route.points
      bearing(port.id == route.to.id ? path[-2] - path.last : path[1] - path.first)
    end

    # Rejoin the closest leg after steering by hand. Limit guidance to
    # the signed passage; the helmsman picks a safe route around headlands.
    def self.join(point : V, destination : Island) : Course?
      route = closest(point, destination) || return
      gap, leg = route.nearest(point)
      return if gap > 82
      # Close to either quay, don't attempt to steer out through the
      # breakwater from the landward side.
      {route.from, route.to}.each do |port|
        delta = point - port.world(port.berth)
        path = route.points
        seaward = port.id == route.from.id ? path[1] - path.first : path[-2] - path.last
        return if gap > 10 && delta.length < 84 && delta.dot(seaward.normalized) < -8
      end
      new(destination, leg, route)
    end

    def self.closest(point : V, destination : Island) : Passage?
      PASSAGES.select(&.other(destination)).min_by? { |path| path.nearest(point)[0] }
    end

    def initialize(@destination : Island, leg : Int32, @route : Passage)
      @points = @route.points
      @direction = @destination.id == @route.to.id ? 1 : -1
      @leg = @direction == 1 ? leg + 1 : leg
      @target = @points[@leg]
    end

    # Damping against the measured yaw rate prevents a loaded boat from
    # overshooting the next bend. Reef near the berth before tying up.
    def steer(point : V, bow : V, yaw_rate : Float32, speed : Float32) : Tuple(Float32, Float32, Bool)?
      distance = Course.range(point, @target)
      last = @leg == 0 || @leg == @points.size - 1
      return if last && distance <= 4.6_f32
      if !last && distance <= 12_f32
        @leg += @direction
        @target = @points[@leg]
        distance = Course.range(point, @target)
        last = @leg == 0 || @leg == @points.size - 1
      end
      # Aim a few boat lengths up the track. Aiming at the end of a
      # kilometre-long leg lets even a slight crosswind carry us far adrift.
      start = @points[@leg - @direction]
      segment = @target - start
      ahead = 18_f32 + speed * 1.4_f32
      t = ((point - start).dot(segment) / segment.length_squared + ahead / segment.length).clamp(0_f32, 1_f32)
      delta = start + segment * t - point
      error = ::Math.atan2(bow.z * delta.x - bow.x * delta.z, bow.x * delta.x + bow.z * delta.z).to_f32
      rudder = (2.7_f32 * error - 1.75_f32 * yaw_rate).clamp(-1_f32, 1_f32)
      trim = (1.24_f32 - error.abs).clamp(0_f32, 1_f32)
      trim = {trim, ((distance - 2) * 0.18_f32 - speed * 0.24_f32).clamp(-0.7_f32, 1_f32)}.min if last
      {trim, rudder, !last || distance > 30}
    end
  end
end
