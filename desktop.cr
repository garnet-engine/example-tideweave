require "garnet-graphics-stb"
require "garnet-model-gltf"
require "garnet-behaviors"
require "garnet-engine/desktop"
require "./arena"
require "./hud"
require "./handlers"

world = Garnet::World.new
world.add_plugins(
  Garnet::DefaultPlugins.new(
    project_dir: __DIR__,
    title: "Tideweave — Baloa Cove & Solis-Vela",
    width: 1280,
    height: 720,
  ) do |registry|
    registry.register_all(Garnet::Examples::Tideweave)
  end
)
world.add_plugins(Garnet::Behaviors::Plugins.new)
world.add_plugin(Garnet::Examples::Tideweave::Plugin.new)
world.run
