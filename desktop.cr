require "garnet-graphics-stb"
require "garnet-model-gltf"
require "garnet-behaviors"
# The macOS platform shard keeps Crystal 1.22's main scheduler on the
# process main thread during blocking I/O. Physics and the native window
# both need the same owner across loads, frame captures and shutdown.
{% if flag?(:darwin) %}
  require "garnet-platform-appkit"
{% end %}
require "garnet-engine/desktop"
require "./game_files"
require "./arena"
require "./hud"
require "./handlers"
require "./archipelago/navigation"

world = Garnet::World.new
world.add_resource(Garnet::Examples::Tideweave::GameFiles.catalog)
world.add_plugins(
  Garnet::DefaultPlugins.new(
    project_dir: Garnet::Examples::Tideweave::GameFiles::ROOT,
    title: "Tideweave — Baloa Cove & Solis-Vela",
    width: 1280,
    height: 720,
  ) do |registry|
    registry.register_all(Garnet::Examples::Tideweave)
  end
)
world.add_plugins(Garnet::Behaviors::Plugins.new)
world.add_plugin(Garnet::Examples::Tideweave::Plugin.new)
world.add_plugin(Garnet::Examples::Tideweave::Archipelago::Navigation.new)
save_dir = ENV["TIDEWEAVE_SAVE_DIR"]?.try(&.presence)
if save_dir || !world.plugin?(Garnet::App::Capture)
  storage = Garnet::Storage.new("org.garnetengine.tideweave", root: save_dir)
  world.add_plugin(Garnet::Examples::Tideweave::Archipelago::Persistence.new(storage))
end
world.run
