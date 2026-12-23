require "./battle_model"
require "./game_files"

module Garnet::Examples::Tideweave::HUD
  # An encounter owns its combatants. Resolve the actor again when committing
  # a selection so a delayed input cannot change the next actor's loadout.
  class PerspectiveMenu
    @actor : String?
    @query = ""
    @items : Garnet::UI::Declarative::Collection
    @context : Garnet::UI::Declarative::MountContext
    @asset : JSON::Any

    def initialize(@world : Garnet::World, fonts : Garnet::Text::RichFontSet, theme : Garnet::UI::Theme, @copy = BattleText.new)
      schema = LOADOUT_MODEL.collections["skills"]
      rows = @copy.locale == "en" ? schema.samples : BattleText::WIDGETS.sample_rows(schema, "#{LOADOUT_MODEL.name}.skills", "skills", @copy.locale)
      @items = schema.create(rows)
      @asset = JSON.parse(File.read(File.join(GameFiles::ROOT, "ui", "perspectives.ui.json")))
      @context = Garnet::UI::Declarative::MountContext.new(fonts, theme, messages: BattleText::MESSAGES, locale: @copy.locale,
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
      @title = @copy.text("menu.heading", {"actor" => @copy.translated("name.#{id}", actor[1].name)})
    end

    @title = "Perspectives"

    def close : Nil
      @actor = nil
    end

    def build(device)
      doc = Garnet::UI::Declarative::Document.from_any(@asset, size_class: device)
      @copy.localize(doc.root, LOADOUT_MODEL.name)
      root = doc.instantiate(@context).first
      root << Garnet::UI::Dismissible.new(false) { close }
      root
    end

    private def caption(key)
      return @title if key == "title"
      id = @items.selected
      if id && (skill = Encounter::PERSPECTIVES[id]?)
        return @copy.text("menu.apply", {"name" => @copy.skill(id, "name", skill.name)}) if key == "equip"
        @copy.text("menu.stats", {
          "description" => @copy.skill(id, "description", skill.description),
          "power" => skill.resistance_power.to_s, "restore" => skill.composure_restore.to_s,
        })
      else
        @copy.text(key == "equip" ? "menu.select" : "menu.detail")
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
