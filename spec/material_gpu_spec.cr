# Run separately on a Mac with a graphical session and the shader tool.
{% if flag?(:material_gpu) && flag?(:darwin) %}
  require "spec"
  require "garnet-renderer-metal"
  require "garnet-renderer-gl"
  require "garnet-platform-glfw"
  require "garnet-scene-data/standard_3d"
  require "garnet-scene-data/editor/material_view"

  private module CoastalMaterials
    alias G = Garnet::Graphics
    alias D = Garnet::SceneData

    def self.package(name)
      path = File.expand_path("../materials/#{name}.matgraph.json", __DIR__)
      id = JSON.parse(File.read("#{path}.garnet.json"))["id"].as_s
      graph = D::MaterialGraphDocument.new(File.read(path))
      high = D::MaterialGraphCompiler.compile(graph, id: id)
      low = high.alternate || fail "Missing second tier for #{name}: #{high.diagnostics.to_json}"
      desktop = D::Registry.new
      mobile = D::Registry.new
      Garnet::Editor::MaterialBuild.compile(high, desktop, ENV["GARNET_HOME"])
      Garnet::Editor::MaterialBuild.compile(low, mobile, ENV["GARNET_HOME"])
      fail high.diagnostics.to_json unless high.ok?
      fail low.diagnostics.to_json unless low.ok?
      control = high.vertex_entry ? "amplitude" : graph.parameters.first.name
      {D::MaterialProgram.dump(high, desktop, alternate: mobile), control}
    end

    def self.sample(renderer, material, time = 0_f32)
      matrix = Garnet::Math::Mat4
      transform = matrix.identity.translate(-1_f32, 1_f32, -2_f32).scale(2_f32, 2_f32, 1_f32)
      draw = G::Draw3D.new(G::Mesh3D::PLANE, transform, material: material)
      frame = G::Frame3D.new([draw], matrix.orthographic(2_f32, 2_f32, 0.1_f32, 10_f32),
        G::RenderTarget.new(64, 64), Garnet::Color.new(0_f32, 0_f32, 1_f32),
        environment: G::Environment3D.new(Garnet::Color::WHITE, time: time))
      image = renderer.readback(renderer.render(frame))
      # Exclude the moving silhouette and compare the surface inside it.
      pixels = image.bytes
      (10..53).flat_map do |y|
        (10..53).map do |x|
          offset = y * image.row_stride + x * 4
          StaticArray(Int32, 3).new { |i| pixels[offset + i].to_i }
        end
      end
    end

    def self.check(name, gl, metal)
      player = D::Registry.new
      packed, control = package(name)
      schema = D::MaterialProgram.load(packed, player)
      desktop, mobile, high, low, restored = %w[desktop mobile high low high].map do |quality|
        player.material_quality = quality
        material = D::MaterialAssets.build(player, schema, D::Registry::Values.new)
        rgb = sample(gl, material)
        actual = sample(metal, material)
        fail "#{name} #{quality} rendered flat" if rgb.uniq.size < 2 || actual.uniq.size < 2
        rgb.each_with_index do |pixel, index|
          3.times do |channel|
            delta = (pixel[channel] - actual[index][channel]).abs
            fail "#{name} #{quality} pixel #{index}: GL #{pixel}, Metal #{actual[index]}" if delta > 2
          end
        end
        if quality.in?("desktop", "mobile")
          values = D::Registry::Values.new
          values[control] = JSON::Any.new(0.0)
          edited = D::MaterialAssets.build(player, schema, values)
          {gl, metal}.each_with_index do |renderer, i|
            original = i == 0 ? rgb : actual
            if original == sample(renderer, edited)
              fail "#{name} #{quality} ignored #{control} on #{renderer.class}"
            end
            if material.vertex && original == sample(renderer, material, 0.5_f32)
              fail "#{name} #{quality} stopped moving on #{renderer.class}"
            end
          end
        end
        {rgb, actual}
      end
      fail "#{name} lost a tier" if high == low
      fail "#{name} chose the wrong desktop tier" unless desktop == high
      fail "#{name} chose the wrong mobile tier" unless mobile == low
      fail "#{name} failed to restore High" unless restored == high
    end
  end

  describe "Packaged Tideweave coastal materials" do
    it "switches tiers and matches the OpenGL and Metal renderings" do
      Garnet::Platform::GLFWHost.open(64, 64, "Coastal materials", visible: false) do |_host|
        gl = Garnet::OpenGL::Renderer.new
        begin
          metal = Garnet::Metal::Renderer.new
          begin
            %w[coastal_cliff wet_sand solis_plaster palm_frond ocean_swell].each do |name|
              CoastalMaterials.check(name, gl, metal)
            end
          ensure
            metal.close
          end
        ensure
          gl.close
        end
      end
    end
  end
{% end %}
