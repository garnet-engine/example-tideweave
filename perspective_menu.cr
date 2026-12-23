require "./battle_model"
require "./game_files"

module Garnet::Examples::Tideweave::HUD
  # An encounter owns its combatants. Resolve the actor again when committing
  # a selection so a delayed input cannot change the next actor's loadout.
  class PerspectiveMenu
    @actor : String?
    @query = ""
    @items : Garnet::UI::Declarative::Collection = LOADOUT_MODEL.collections["skills"].create
    @context : Garnet::UI::Declarative::MountContext
    @asset : JSON::Any

    def initialize(@world : Garnet::World, fonts : Garnet::Text::RichFontSet, theme : Garnet::UI::Theme)
      @asset = JSON.parse(File.read(File.join(GameFiles::ROOT, "ui", "perspectives.ui.json")))
      @context = Garnet::UI::Declarative::MountContext.new(fonts, theme,
        on_action: ->(command : String) { perform(command) },
        on_item: ->(command : String, id : String) { perform(command, id) })
      @context.model.collections["skills"] = @items
      LOADOUT_MODEL.commands.each { |name| @context.model.commands << name }
      @context.values["query"] = Garnet::UI::ProcTarget(String).new(revision: -> { nil.as(UInt64?) },
        read: -> { @query }, write: ->(text : String) { @query = text; nil })
      %w[title detail equip].each do |key|
        @context.values[key] = Garnet::UI::ComputedTarget(String).new { caption(key) }
      end
    end

    def open? : Bool
      return false unless id = @actor
      ribbon = @world.resource?(Encounter::TurnRibbon)
      close unless ribbon && ribbon.active? && ribbon.active_actor_id == id
      !!@actor
    end

    property on_open : Proc(Nil)?

    def open : Nil
      ribbon = @world.resource?(Encounter::TurnRibbon) || return
      return unless ribbon.active?
      id = ribbon.active_actor_id
      actor = Encounter.find_combatant(@world, id) || return
      return unless actor[1].party?
      skill = actor[0][Encounter::PerspectiveLoadout].skill
      @items.select(Encounter::PERSPECTIVES.ids.find { |key| Encounter::PERSPECTIVES[key] == skill })
      @query = ""
      @actor = id
      on_open.try(&.call)
      @title = "#{actor[1].name}  /  Perspectives"
    end

    @title = "Perspectives"

    def close : Nil
      @actor = nil
    end

    def build(device)
      root = Garnet::UI::Declarative::Document.from_any(@asset, size_class: device).instantiate(@context).first
      root << Garnet::UI::Dismissible.new(false) { close }
      root
    end

    private def caption(key)
      return @title if key == "title"
      skill = @items.selected.try { |id| Encounter::PERSPECTIVES[id]? }
      if key == "equip"
        skill ? "Equip #{skill.name}" : "Select a Perspective"
      elsif skill
        "#{skill.description}  ·  Power #{skill.resistance_power}  ·  Restore #{skill.composure_restore}"
      else
        "Select a Perspective to see its effects."
      end
    end

    private def perform(command, id = @items.selected) : Nil
      return close if command == "Close"
      return unless command == "Equip" && id && open?
      actor_id = @actor || return
      actor = Encounter.find_combatant(@world, actor_id) || return
      skill = Encounter::PERSPECTIVES[id]? || return
      actor[0] << Encounter::PerspectiveLoadout.new(skill)
      close
    end
  end
end
