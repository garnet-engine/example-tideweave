require "spec"
require "garnet-graphics-stb"
require "garnet-model-gltf"
require "garnet-behaviors"
require "garnet-scene-data/editor/workspace"
require "garnet-text-harfbuzz"
require "harfbuzz/testing"
require "../handlers"

private alias TW = Garnet::Examples::Tideweave
private alias D = Garnet::SceneData
private alias E = Garnet::Editor
private alias V = Garnet::Math::Vec3

private def editor_startup_session(documents = D::DocumentRegistry.default)
  project = E::Project.open(File.expand_path("../garnet.project.json", __DIR__))
  reg_factory = ->(_proj : E::Project) do
    reg = D::Registry.new
    D::Standard3D.register(reg)
    D::World3D.register(reg)
    Garnet::Physics3D::Scene.register(reg)
    D::UIActions.register(reg)
    D::RuntimeActions.register(reg)
    Garnet::Behaviors.register(reg)
    reg.register_all(TW)
    reg
  end

  E::ProjectSession.new(project, reg_factory, documents: documents)
end

describe "Tideweave Project Assets, Prop Prefabs & Garnet Editor Host" do
  it "streams the starting scene in Workshop without a running voyage" do
    session = editor_startup_session
    root = session.active.document.preview.root
    world = Garnet::World.new
    world.adopt(root)
    world.add_resource(session.registry)
    world.add_plugin(TW::Buildings::Plugin.new)
    world.add_plugin(TW::Archipelago::Plugin.new(simulate: false))
    3.times { world.frame(0.001_f32) }
    state = world.resource(TW::Archipelago::State)
    state.active?.should be_true
    state.regions.has_key?(TW::Archipelago::BALOA.id).should be_true
    world.resource?(TW::Ocean::SailingState).should be_nil
    world.resource?(TW::Ocean::SwimState).should be_nil
    world.resource?(TW::Archipelago::SeaLife).should be_nil
  ensure
    world.try &.close
  end

  it "validates both districts, prop templates, instance unpacking, and auto-discovered GLB placeables" do
    session = editor_startup_session
    session.active_id.should eq(TW::Archipelago::ID)
    session.active.document.preview.root[TW::Archipelago::Overworld].horizon.should be >= 2
    session.active.document.preview["koa"].has_component?(Garnet::Scene::Components::CharacterController3D).should be_true
    baloa_doc = session.scene("tideweave.baloa_cove").document
    baloa_doc.nodes.size.should be > 80

    # PostProcess3D belongs on the camera entity, never on the scene root
    baloa_doc.preview.root[Garnet::Scene::Components::PostProcess3D]?.should be_nil
    baloa_doc.preview["camera"][Garnet::Scene::Components::PostProcess3D]?.should_not be_nil

    # Auto-discovered .glb models populate the visual Prop Palette with zero bespoke code
    placeables = E.discover_model_placeables(session.project)
    placeables.size.should be >= 40
    hibiscus = placeables.find!(&.id.==("model:prop_hibiscus"))
    baloa_doc.edit(record_undo: true) do |draft|
      hibiscus.place.call(draft, "placed_hibiscus", V.new(3.5_f32, 0.4_f32, 6.2_f32), 0.78_f32, 1.15_f32)
    end
    baloa_doc.preview["placed_hibiscus"][Garnet::Scene::Components::Model3D].asset.should eq("models/prop_hibiscus.glb")

    baloa_doc.undo.should be_true
    baloa_doc.preview["placed_hibiscus"]?.should be_nil

    # Reusable prop prefabs (scenes/props/campfire.scene.json) can be instanced AND unpacked into editable standalone trees
    baloa_doc.edit(record_undo: true) do |draft|
      draft.instantiate("baloa_cove", "extra_campfire", "tideweave.props.campfire")
    end
    baloa_doc.instance_asset("extra_campfire").should eq("tideweave.props.campfire")
    baloa_doc.unpack_instance("extra_campfire")
    baloa_doc.instance_asset("extra_campfire").should be_nil
    baloa_doc.preview["extra_campfire-flames"][Garnet::Scene::Components::ParticleEmitter3D].kind.should eq(Garnet::Graphics::Materials3D::FireParticleKind::Flame)

    baloa_doc.undo.should be_true
    baloa_doc.instance_asset("extra_campfire").should eq("tideweave.props.campfire")
  end

  it "places lanterns as a variant of the lantern post prop, following and applying back edits" do
    project = E::Project.open(File.expand_path("../garnet.project.json", __DIR__))
    reg_factory = ->(_proj : E::Project) do
      reg = D::Registry.new
      D::Standard3D.register(reg)
      D::World3D.register(reg)
      Garnet::Physics3D::Scene.register(reg)
      D::UIActions.register(reg)
      D::RuntimeActions.register(reg)
      Garnet::Behaviors.register(reg)
      reg.register_all(TW)
      reg
    end
    session = E::ProjectSession.new(project, reg_factory)
    registry = session.registry
    baloa = session.scene("tideweave.baloa_cove").document
    variant = session.scene("tideweave.props.street_lantern").document
    base = session.scene("tideweave.props.lantern_post").document
    light = "garnet.light3d"

    # Every lantern is the street lantern variant, which stores only its brighter glow
    baloa.instance_asset("lantern_beach_east").should eq("tideweave.props.street_lantern")
    JSON.parse(variant.to_json)["root"]["instance"].should eq("tideweave.props.lantern_post")
    baloa.values?("lantern_beach_east/glow", light).try(&.["intensity"]).should eq(2.2)
    baloa.values?("lantern_beach_east", "garnet.collider3d").try(&.["radius"]).should eq(0.35)

    # An edit of the base prop reaches every placed lantern through the variant
    base.apply(D::Operation.set("lantern_post", "garnet.collider3d", "radius", JSON::Any.new(0.5)))
    registry.replace_scene_asset("tideweave.props.lantern_post", base.to_json)
    baloa.assets_stale?.should be_true
    baloa.refresh_assets
    baloa.values?("lantern_switchback", "garnet.collider3d").try(&.["radius"]).should eq(0.5)
    baloa.values?("lantern_switchback/glow", light).try(&.["intensity"]).should eq(2.2)

    # One lantern's override applies back to the variant, so every lantern takes it
    baloa.apply(D::Operation.set("lantern_switchback/glow", light, "range", JSON::Any.new(30.0)))
    baloa.values?("lantern_beach_east/glow", light).try(&.["range"]).should eq(20.0)
    baloa.apply_to_source(variant, "lantern_switchback/glow", light, "range").should eq("tideweave.props.street_lantern")
    baloa.overridden?("lantern_switchback/glow", light, "range").should be_false
    baloa.values?("lantern_beach_east/glow", light).try(&.["range"]).should eq(30.0)

    # ... and from the variant on to the base prop
    variant.apply_to_source(base, "street_lantern/glow", light, "range").should eq("tideweave.props.lantern_post")
    base.property?("glow", light, "range").should eq(JSON::Any.new(30.0))
    variant.overridden?("street_lantern/glow", light, "range").should be_false
    variant.overridden?("street_lantern/glow", light, "intensity").should be_true
  end

  it "offers level design and code editor profiles with different modes" do
    project = E::Project.open(File.expand_path("../garnet.project.json", __DIR__))
    profiles = project.definition.editor_profiles
    profiles.map(&.name).should eq(%w[level code])
    level = E::PluginSet.discover.restrict(profiles[0]).modes.map(&.id)
    code = E::PluginSet.discover.restrict(profiles[1]).modes.map(&.id)
    level.should contain("scenes")
    level.should_not contain("code")
    code.should contain("code")
    code.should contain("scenes")
  end

  it "opens the coastal material graphs in Workshop with editable controls and two shader tiers" do
    plugins = E::PluginSet.discover
    session = editor_startup_session(plugins.document_registry)
    face = Garnet::Text::HarfBuzzFont.new(Garnet::Content::FileSource.new(HarfBuzz::Testing::SANS))
    family = Garnet::Text::FontFamily.new([face.as(Garnet::Text::Font)])
    editor = E::Workspace.new(session.active.document.to_json, family, session.active.path,
      project_session: session, plugins: plugins)
    begin
      editor.frame(1440_f32, 900_f32)
      editor.run_command("workspace.mode.materials")
      mode = plugins.mode("materials").mode.as(E::MaterialsMode)
      router = Garnet::UI::Router.new
      %w[coastal_cliff wet_sand solis_plaster palm_frond ocean_swell].each do |name|
        id = "tideweave.materials.#{name}"
        mode.open_asset(id)
        frame = editor.frame(1440_f32, 900_f32)
        mode.open_reference.should eq(session.database.entry(id).reference)
        canvas = mode.graph_editor || fail "Missing canvas for #{name}"
        doc = session.document(id).asset_document.as(D::MaterialGraphDocument)
        doc.validate
        canvas.graph.nodes.size.should eq(doc.nodes.size)
        animated = name.in?("palm_frond", "ocean_swell")
        if animated
          doc.parameters.map(&.name).should eq(%w[speed amplitude])
          start = D::MaterialGraphPreview.render_node(doc, "offset", size: 8)
          moving = D::MaterialGraphPreview.render_node(doc, "offset", size: 8, time: 0.5)
          moving.bytes.should_not eq(start.bytes)
        else
          doc.surface_layers(doc.nodes["out"]).map(&.id).should eq(["layers"])
        end
        high = mode.last_compile || fail "Workshop did not compile #{name}"
        fail high.diagnostics.to_json unless high.ok?
        low = high.alternate || fail "Missing low quality shader for #{name}"
        high.quality.should eq("high")
        low.stats.alu_estimate.should be < high.stats.alu_estimate
        high.mobile_quality.should eq("low")
        high.slang.should_not eq(low.slang)
        [high, low].each do |result|
          result.vertex_entry.nil?.should eq(!animated)
          result.uniforms.map(&.name).sort!.should eq(doc.parameters.map(&.name).sort!)
        end

        control = doc.parameters.first
        router.present(frame)
        target = frame.accessibility.find! { |item| item.test_id == "materials-param:#{control.name}" }
        router.activate(target.entity).should be_true
        inspector = editor.frame(1440_f32, 900_f32)
        inspector.accessibility.compact_map(&.test_id).should contain("materials-input:#{control.node}:#{control.port}")
      end
    ensure
      editor.close
    end
  end

  it "shares wood materials across props and updates every user, instances included, as one is edited" do
    project = E::Project.open(File.expand_path("../garnet.project.json", __DIR__))
    reg_factory = ->(_proj : E::Project) do
      reg = D::Registry.new
      D::Standard3D.register(reg)
      D::World3D.register(reg)
      Garnet::Physics3D::Scene.register(reg)
      D::UIActions.register(reg)
      D::RuntimeActions.register(reg)
      Garnet::Behaviors.register(reg)
      reg.register_all(TW)
      reg
    end
    session = E::ProjectSession.new(project, reg_factory, "tideweave.baloa_cove")
    face = Garnet::Text::HarfBuzzFont.new(Garnet::Content::FileSource.new(HarfBuzz::Testing::SANS))
    family = Garnet::Text::FontFamily.new([face.as(Garnet::Text::Font)])
    editor = E::Workspace.new(session.active.document.to_json, family, session.active.path, nil, project_session: session)
    begin
      editor.frame(1440_f32, 900_f32)
      library = editor.material_library
      wood = "tideweave.materials.weathered_wood"
      bleached = "tideweave.materials.sun_bleached_wood"
      library.ids.sort!.should eq([bleached, wood])
      (library[wood]? || fail "No wood").double_sided?.should be_false
      (library[bleached]? || fail "No instance").double_sided?.should be_false # inherited from its base

      users = editor.document.nodes.select do |node|
        editor.document.component_types(node.id).includes?("garnet.material3d")
      end
      users.size.should eq(7)
      users.each do |node|
        editor.document.property?(node.id, "garnet.material3d", "material").should eq(JSON::Any.new(wood))
      end

      session.data(wood).document.apply([D::DataOperation.parse(%({"op": "set", "key": "double_sided", "value": true}))])
      editor.frame(1440_f32, 900_f32)
      (library[wood]? || fail "No wood").double_sided?.should be_true
      (library[bleached]? || fail "No instance").double_sided?.should be_true
      session.data(wood).document.undo
      editor.frame(1440_f32, 900_f32)
      (library[bleached]? || fail "No instance").double_sided?.should be_false
    ensure
      editor.close
    end
  end

  it "keeps dock layout constrained and switches between Baloa Cove and Solis-Vela safely" do
    project = E::Project.open(File.expand_path("../garnet.project.json", __DIR__))
    reg_factory = ->(_proj : E::Project) do
      reg = D::Registry.new
      D::Standard3D.register(reg)
      D::World3D.register(reg)
      Garnet::Physics3D::Scene.register(reg)
      D::UIActions.register(reg)
      D::RuntimeActions.register(reg)
      Garnet::Behaviors.register(reg)
      reg.register_all(TW)
      reg
    end
    session = E::ProjectSession.new(project, reg_factory, "tideweave.baloa_cove")
    face = Garnet::Text::HarfBuzzFont.new(Garnet::Content::FileSource.new(HarfBuzz::Testing::SANS))
    family = Garnet::Text::FontFamily.new([face.as(Garnet::Text::Font)])
    placeables = E.discover_model_placeables(project)
    editor = E::Workspace.new(session.active.document.to_json, family, session.active.path, nil,
      project_session: session, placeables: placeables, selected: "trigger_campfire_dusk")
    begin
      frame = editor.frame(1440_f32, 900_f32)
      docks_rect = editor.docks.entity[Garnet::UI::Box].rect
      docks_rect.height.should be <= 870_f32
      scene_rect = editor.viewport.scene_panel[Garnet::UI::Box].rect
      scene_rect.height.should be < 650_f32
      scene_rect.height.should be > 400_f32

      frame.find(test_id: "palette-search").size.should eq(1)
      frame.find(test_id: "palette:model:arch_amphitheater_tier").size.should eq(1)

      editor.open_scene("tideweave.solis_vela")
      editor.frame(1440_f32, 900_f32)
      editor.document.nodes.first.id.should eq("solis_vela")

      editor.open_scene("tideweave.baloa_cove")
      editor.frame(1440_f32, 900_f32)
      editor.document.nodes.first.id.should eq("baloa_cove")
      editor.document.preview.root.dead?.should be_false
    ensure
      editor.close
    end
  end

  it "tracks its textures and models with thumbnails and import settings" do
    project = E::Project.open(File.expand_path("../garnet.project.json", __DIR__))
    registry = D::Registry.new
    D::Standard3D.register(registry)
    database = project.database(registry)
    database.scan
    texture = database.entries("texture").find! { |entry| entry.path == "assets/anim_cat_sit.png" }
    model = database.entries("model").find!(&.path.ends_with?("prop_hibiscus.glb"))
    {texture, model}.each do |entry|
      bytes = database.thumbnail(entry.reference) || fail "No thumbnail for #{entry.path}"
      image = Garnet::Graphics::Thumbnail.decode(bytes) || fail "Bad thumbnail for #{entry.path}"
      image.bytes.each_slice(4).any? { |pixel| pixel[3] > 0 }.should be_true
    end
    database.settings(texture.reference).should eq(JSON.parse(%({"compression":"bc7","platforms":{"metal":{"compression":"astc_4x4"}}})))
    database.importer?("texture").should be(Garnet::Graphics::TEXTURE_IMPORTER)
    # Imported for desktop: a BC7 artifact, which keeps its stored levels.
    settings = database.effective_settings(texture.reference)
    compressed = Garnet::Graphics::TEXTURE_IMPORTER.load(database.import(texture.reference), settings)
    compressed.format.should eq(Garnet::Graphics::TextureFormat::BC7)
    loaded = Garnet::Graphics::TEXTURE_IMPORTER.load(database.source(texture.reference), JSON.parse(%({"mipmaps":true})))
    loaded.resource.mip_levels.should be > 1
  end

  it "edits the Perspectives table through an editor document and loads the edits at runtime" do
    project = E::Project.open(File.expand_path("../garnet.project.json", __DIR__))
    reg_factory = ->(_proj : E::Project) do
      reg = D::Registry.new
      D::Standard3D.register(reg)
      D::World3D.register(reg)
      Garnet::Physics3D::Scene.register(reg)
      D::UIActions.register(reg)
      D::RuntimeActions.register(reg)
      Garnet::Behaviors.register(reg)
      reg.register_all(TW)
      reg
    end
    session = E::ProjectSession.new(project, reg_factory)
    session.data_assets.should contain("tideweave.perspectives")
    file = session.data("tideweave.perspectives")
    session.document("tideweave.perspectives").should be(file)
    document = file.document
    %w[shared_water echo_listening hearth_warmth].each { |id| document.row_ids.count(id).should eq(1) }
    document.values("shared_water")["name"].as_s.should eq("Shared Water")
    document.apply(D::DataOperation.set("hearth_warmth", "composure_restore", JSON::Any.new(30)))
    bad = expect_raises(D::Error) { document.apply(D::DataOperation.set("hearth_warmth", "poise_bonus", JSON::Any.new(500))) }
    bad.path.should eq("rows.hearth_warmth.poise_bonus")
    file.dirty?.should be_true

    # The game loads the table the editor would save.
    edited = D::Registry.new.load_table(file.document.to_json, TW::Encounter::PerspectiveSkill)
    edited["hearth_warmth"].composure_restore.should eq(30)
    edited.ids.should eq(TW::Encounter::PERSPECTIVES.ids)
    TW::Encounter::PERSPECTIVES["hearth_warmth"].composure_restore.should eq(24)
    document.undo.should be_true
    file.dirty?.should be_false
  end
end
