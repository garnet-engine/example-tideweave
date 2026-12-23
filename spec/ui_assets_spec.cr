require "spec"
require "file_utils"
require "garnet-scene-data/editor/workspace"
require "garnet-graphics-stb"
require "garnet-ui/testing"
require "../hud"

private def check_ui_library(root)
  database = Garnet::Content::AssetDatabase.new(root, persist_index: false)
  database.scan
  report = Garnet::Editor::ProblemReport.new
  Garnet::Editor::UIComponentValidator.new.validate(database, report)
  unless report.problems.empty?
    raise ArgumentError.new(report.problems.join("\n") { |issue| "#{issue.path} · #{issue.code} · #{issue.message}" })
  end
  entries = database.entries("ui")
  # Dir.glob converts Path objects to slash-separated patterns on Windows.
  files = Dir.glob(Path[root, "**", "*.ui.json"])
  raise ArgumentError.new("Unregistered UI screens in #{root}") if files.empty? || files.size != entries.size
  entries.each do |entry|
    screen = JSON.parse(File.read(File.join(root, entry.path)))
    Garnet::Editor::UIDocument.new("ui", screen).validate
    if theme = screen["theme"]?.try(&.as_s)
      dependency = database.entry?(theme)
      unless dependency && dependency.kind == "theme"
        raise ArgumentError.new("#{entry.path} · Missing theme #{theme}")
      end
      Garnet::UI::ThemeAsset.from_json(File.read(File.join(root, dependency.path))).to_theme
    end
    %w[desktop phone tablet hd].each do |device|
      Garnet::UI::Declarative::Document.from_any(screen, size_class: device).validate_bindings!
    end
  end
end

private def save_test_screen(root, name, screen)
  path = File.join(root, "#{name}.ui.json")
  File.write(path, screen.to_json)
  return if File.exists?(path + ".garnet.json")
  File.write(path + ".garnet.json", {version: 1, guid: UUID.random.to_s, kind: "ui", id: "ui.#{name}"}.to_json)
end

describe "Tideweave UI assets" do
  it "validates every shipped screen against the editor models and linked libraries" do
    check_ui_library(File.expand_path("../ui", __DIR__))
  end

  it "rejects a missing theme instead of silently rendering the fallback palette" do
    dir = File.tempname("missing-theme")
    Dir.mkdir_p(dir)
    save_test_screen(dir, "pause", {schema: "garnet-ui-v1", theme: "theme.absent", root: {id: "pause", type: "panel"}})
    expect_raises(ArgumentError, /pause.ui.json.*theme.absent/) { check_ui_library(dir) }
  ensure
    FileUtils.rm_rf(dir) if dir
  end

  it "rejects a missing library even when the saved party card still renders" do
    dir = File.tempname("party-library")
    Dir.mkdir_p(dir)
    Dir.glob(Path[__DIR__, "../ui/battle.theme.json*"]).each do |file|
      FileUtils.cp(file, File.join(dir, File.basename(file)))
    end
    party = JSON.parse(File.read(File.expand_path("../ui/battle_commands.ui.json", __DIR__)))
    library = party.clone
    party["components"].as_h.delete("member")
    Garnet::Editor::UIComponentLinks.new(party).pull("ui.library", library, "member")
    save_test_screen(dir, "party", party)
    expect_raises(ArgumentError, /party.ui.json.*invalid_ui_component.*ui.library/) { check_ui_library(dir) }
    save_test_screen(dir, "library", library)
    check_ui_library(dir)
    library["components"]["member"]["root"]["style"].as_h["gap"] = JSON::Any.new(8_i64)
    save_test_screen(dir, "library", library)
    expect_raises(ArgumentError, /party.ui.json.*stale_ui_component/) { check_ui_library(dir) }
    Garnet::Editor::UIComponentLinks.new(party).pull("ui.library", library, "member")
    save_test_screen(dir, "party", party)
    check_ui_library(dir)
    expanded = Garnet::UI::Declarative::Templates.new(party).resolve(party["root"])
    %w[koa nerea bram].each do |actor|
      card = Garnet::Editor::UIDocument.find(expanded, actor) || raise "Missing #{actor} card"
      card["style"]["gap"].should eq(8)
      portrait = Garnet::Editor::UIDocument.find(card, "#{actor}/portrait") || raise "Missing #{actor} portrait"
      asset = File.expand_path("../assets/portrait_#{actor}.png", __DIR__)
      portrait["source"].should eq(JSON.parse(File.read(asset + ".garnet.json"))["guid"])
      File.size(asset).should be > 0
      hp = Garnet::Editor::UIDocument.find(card, "#{actor}/hp.count") || raise "Missing #{actor} HP label"
      hp["bind"].should eq("#{actor}.hp.text")
      hp["text"].should eq({"koa" => "100", "nerea" => "88", "bram" => "112"}[actor])
    end
  ensure
    FileUtils.rm_rf(dir) if dir
  end
end

module Garnet::Examples::Tideweave
  private def self.with_battle_preview(&)
    dir = File.tempname("ui-project")
    Dir.mkdir_p(File.join(dir, "assets"))
    File.write(File.join(dir, "garnet.project.json"), {
      schema: 1, name: "Designer", app_id: "org.example.designer", assets: {roots: ["assets"]},
      scenes: {start: "main"}, targets: {desktop: {backend: "gl"}},
    }.to_json)
    FileUtils.cp_r(File.join(GameFiles::ROOT, "locales"), dir)
    %w[assets/portrait_*.png* ui/battle.theme.json* ui/battle_commands.ui.json* ui/perspectives.ui.json*].each do |pattern|
      Dir.glob(Path[GameFiles::ROOT, pattern]).each do |file|
        FileUtils.cp(file, File.join(dir, "assets", File.basename(file)))
      end
    end
    path = File.join(dir, "assets/main.scene.json")
    File.write(path, %({"version":1,"root":{"id":"world"}}))
    File.write(path + ".garnet.json", {version: 1, guid: "00000000-0000-4000-8000-000000000001", kind: "scene", id: "main"}.to_json)
    session = Garnet::Editor::ProjectSession.new(Garnet::Editor::Project.open(dir),
      ->(_project : Garnet::Editor::Project) { Garnet::SceneData::Registry.new },
      documents: Garnet::Editor::PluginSet.discover.document_registry)
    font = HUD.load_font_family
    workspace = Garnet::Editor::Workspace.new(session.active.document.to_json, font, path, project_session: session)
    workspace.image_loader = ->(file : String) { Garnet::Graphics::Texture.load(Garnet::Content::FileSource.new(file), Garnet::Graphics::STBDecoder.new).as(Garnet::Graphics::Texture?) }
    workspace.frame(1280_f32, 820_f32)
    workspace.set_mode("ui", switch: true)
    workspace.frame(1280_f32, 820_f32)
    mode = workspace.plugins.mode("ui").mode.as(Garnet::Editor::UIBuilder)
    mode.open_asset("ui.battle_commands").should be_true
    mode.refresh
    yield mode
  ensure
    workspace.try(&.close)
    FileUtils.rm_rf(dir) if dir
  end

  private def self.compare_battle_frames(preview, player, captions, meters, selected)
    actual = player.elements.to_h { |row| {row[1], row[0]} }
    sample = preview.elements.to_h { |row| {row[1], row[0]} }
    captions.each do |id|
      sample[id][Garnet::UI::Caption].label.text.should eq(actual[id][Garnet::UI::Caption].label.text)
    end
    meters.each do |id|
      sample[id][Garnet::UI::Amount].value.should eq(actual[id][Garnet::UI::Amount].value)
    end
    selected.each do |id|
      sample[id][Garnet::UI::Checked].checked?.should eq(actual[id][Garnet::UI::Checked].checked?)
    end
  end

  describe "Tideweave battle scenarios" do
    it "previews the same localized commands as the player and mirrors the turn order" do
      with_battle_preview do |mode|
        driver = Garnet::UI::TestDriver.new(mode.view, 1420_f32, 980_f32)
        driver.click(test_id: "ui-review")
        mode.refresh
        {"ar" => "1  صد وفك الحبل", "ja" => "1  いなして緩める", "en" => "1  Deflect & Loosen"}.each do |locale, strike|
          driver.click(test_id: "ui-locale")
          driver.click(test_id: "ui-locale:#{locale}")
          mode.refresh
          frame = mode.canvas.frame || fail("Missing localized canvas")
          nodes = frame.elements.to_h { |row| {row[1], row} }
          nodes["strike"][0][Garnet::UI::Caption].label.text.should eq(strike)
          (nodes["turn.0"][3].x > nodes["turn.1"][3].x).should eq(locale == "ar")
        end
      ensure
        driver.try(&.root.close)
      end
    end

    it "shows the player’s local skill names and origins in Workshop without replacing IDs" do
      with_battle_preview do |mode|
        mode.open_asset("ui.perspectives").should be_true
        mode.refresh
        driver = Garnet::UI::TestDriver.new(mode.view, 1420_f32, 980_f32)
        driver.click(test_id: "ui-review")
        mode.refresh
        %w[ja ar en].each do |tag|
          driver.click(test_id: "ui-locale")
          driver.click(test_id: "ui-locale:#{tag}")
          mode.refresh
          preview = mode.canvas.preview_data || fail("Missing skill preview")
          rows = preview.model.collections["skills"].items
          copy = HUD::BattleText.new(tag)
          rows.map(&.id).should eq(HUD::LOADOUT_MODEL.collections["skills"].samples.map(&.id))
          rows.each do |row|
            skill = Encounter::PERSPECTIVES[row.id]
            row.values["name"].should eq(copy.skill(row.id, "name", skill.name))
            row.values["origin"].should eq(copy.skill(row.id, "origin", skill.origin))
          end
          frame = mode.canvas.frame || fail("Missing skill list")
          power = HUD::BattleText.new(tag).text("tideweave.loadout.entry/power.format", {"value" => "28"})
          frame.find(label: power).size.should eq(1)
        end
      ensure
        driver.try(&.close)
      end
    end

    it "resolves a nested party-card variant against both palettes without affecting siblings" do
      source = JSON.parse(File.read(File.join(GameFiles::ROOT, "ui", "battle_commands.ui.json")))
      member = source["components"]["member"]
      member.as_h["variants"] = JSON.parse(%({"highlight":{"stats":{"style":{"background":"accent"}}}}))
      card = Garnet::Editor::UIDocument.find(source["root"], "nerea") || fail("Missing Nerea")
      card.as_h["variant"] = JSON::Any.new("highlight")
      battle = GameFiles.ui_theme("theme.battle")
      alternate = Garnet::UI::ThemeAsset.new(colors: {"accent" => "#1278b0"}).to_theme
      battle.color(:accent).should_not eq(alternate.color(:accent))
      with_battle_preview do |mode|
        [battle, alternate].each do |palette|
          mode.canvas.mount(source, palette, mode.context, HUD::BATTLE_MODEL.scenarios["Low health"], "desktop")
          frame = mode.canvas.frame || fail("Missing preview")
          nodes = frame.elements.to_h { |row| {row[1], row[0]} }
          nodes["nerea/stats"][Garnet::UI::Style].background.should eq(palette.color(:accent))
          nodes["koa/stats"][Garnet::UI::Style].background.should be_nil
          nodes["nerea/hp.count"][Garnet::UI::Caption].label.text.should eq("9")
        end
      end
    end

    it "matches the Workshop samples to live battle captions, meters and selection at both sizes" do
      world = Garnet::World.new
      world.add_plugin(Encounter::Plugin.new)
      world.emit(Encounter::StartEncounterEvent.new)
      world.frame(0.016_f32)
      ribbon = world.resource(Encounter::TurnRibbon)
      nerea = Encounter.find_combatant(world, "nerea") || fail("Missing Nerea")
      opponent = Encounter.find_opponent(world) || fail("Missing opponent")
      source = JSON.parse(File.read(File.join(GameFiles::ROOT, "ui", "battle_commands.ui.json")))
      scenarios = Hash(String, Hash(String, String)).from_json(HUD::BATTLE_MODEL.scenarios.to_json)
      with_battle_preview do |mode|
        {"Desktop" => {960, 540}, "Phone" => {390, 844}}.each do |device, size|
          battle = HUD::BattleScreen.new(world)
          battle.mount(*size)
          driver = Garnet::UI::TestDriver.new(battle.host, size[0].to_f32, size[1].to_f32, battle.theme)
          mode.canvas.device(*size)
          opponent[0] << Encounter::Conviction.new(100, 100, 60, 60)
          ribbon.queue = Encounter::TurnRibbon::INITIAL_QUEUE.dup
          ribbon.queue.rotate!
          health = scenarios["Low health"]
          nerea[0] << Encounter::Vitality.new(health["nerea.hp"].to_i, health["nerea.hp.max"].to_i)
          ribbon.last_banner = health["banner"]
          battle.sync(world, ribbon)
          mode.canvas.mount(source, battle.theme, mode.context, health, device)
          preview = mode.canvas.frame || fail("Missing health preview")
          compare_battle_frames(preview, driver.refresh, %w[actor skill banner nerea/hp.count], %w[nerea/hp], %w[koa nerea])
          ribbon.queue = Encounter::TurnRibbon::INITIAL_QUEUE.dup
          nerea[0] << Encounter::Vitality.new(88, 88)
          peace = scenarios["Peace offer"]
          opponent[0] << Encounter::Conviction.new(peace["resistance"].to_i, peace["resistance.max"].to_i, 0, 60, Encounter::Mood::Sympathetic)
          ribbon.last_banner = peace["banner"]
          battle.sync(world, ribbon)
          mode.canvas.mount(source, battle.theme, mode.context, peace, device)
          preview = mode.canvas.frame || fail("Missing peace preview")
          compare_battle_frames(preview, driver.refresh, %w[mood peace banner boss.count], %w[boss.resistance], %w[peace])
          driver.root.close
        end
      end
    ensure
      world.try(&.close)
    end
  end
end
