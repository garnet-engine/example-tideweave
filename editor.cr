{% if file_exists?("#{__DIR__}/.garnet/prismatic/agent.cr") %}
  require "./.garnet/prismatic/agent"
{% elsif flag?(:prismatic) %}
  require "prismatic/agent"
{% end %}
require "garnet-graphics-stb"
require "garnet-model-gltf"
require "garnet-spine-scene"
require "garnet-audio"
require "garnet-behaviors"
require "garnet-scene-data/editor/host"
require "./handlers"

scene_arg = ARGV.first?.try { |arg| arg.starts_with?("--") ? nil : arg }
Garnet::Editor::Host.run(
  project_dir: __DIR__,
  scene: scene_arg,
  configure_scene: ->(world : Garnet::World) {
    world.add_plugin(Garnet::Examples::Tideweave::Buildings::Plugin.new)
    nil
  },
  configure_preview: ->(world : Garnet::World) {
    world.add_plugin(Garnet::Examples::Tideweave::Plugin.new)
    nil
  },
) do |registry|
  Garnet::Behaviors.register(registry)
  registry.register_all(Garnet::Examples::Tideweave)
end
