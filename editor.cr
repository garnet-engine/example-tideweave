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
require "./battle_model"
require "./archipelago/navigation"

scene_registry : Garnet::SceneData::Registry? = nil
scene_arg = ARGV.first?.try { |arg| arg.starts_with?("--") ? nil : arg }
Garnet::Editor::Host.run(
  project_dir: __DIR__,
  scene: scene_arg,
  configure_scene: ->(world : Garnet::World) {
    scene_registry.try { |reg| world.add_resource(reg) unless world.resource?(Garnet::SceneData::Registry) }
    world.add_plugin(Garnet::Examples::Tideweave::Buildings::Plugin.new)
    world.add_plugin(Garnet::Examples::Tideweave::Archipelago::Plugin.new(simulate: false))
    nil
  },
  configure_preview: ->(world : Garnet::World) {
    scene_registry.try { |reg| world.add_resource(reg) unless world.resource?(Garnet::SceneData::Registry) }
    world.add_plugin(Garnet::Examples::Tideweave::Plugin.new)
    world.add_plugin(Garnet::Examples::Tideweave::Archipelago::Navigation.new)
    nil
  },
) do |registry|
  scene_registry = registry
  Garnet::Behaviors.register(registry)
  registry.register_all(Garnet::Examples::Tideweave)
end
