require_relative "../../spec/rails_helper"
require "tmpdir"

# Explicitly invoked experimental specs, outside the default spec directory.
RSpec.describe "Real browser compatibility", type: :feature, js: true do
  before do
    expect(Capybara.current_driver).to eq(TestbenchBrowser.selected)
    caps = page.driver.browser.capabilities
    expected = TestbenchBrowser.remote_engine || "chrome"
    expect(caps.browser_name.downcase).to eq(expected)
    expect(caps.browser_version.to_s).not_to be_empty
    sign_in_browser
  end

  it "executes JavaScript and completes a same-origin asynchronous request" do
    visit root_path
    expect(page).to have_css("html[data-testbench-js='ready']", visible: :all)
    status = page.evaluate_async_script(<<~JS)
      const done = arguments[arguments.length - 1];
      fetch(location.href).then(response => done(response.status)).catch(() => done(-1));
    JS
    expect(status).to eq(200)
  end

  it "maintains an authenticated cookie across navigation and resets the session" do
    visit root_path
    expect(page.driver.browser.manage.all_cookies).not_to be_empty
    Capybara.reset_sessions!
    visit root_path
    expect(page).to have_current_path(new_session_path, ignore_query: true)
  end

  it "reports rendered geometry and captures a viewport PNG", visual: true do
    visit root_path
    page.execute_script(<<~JS)
      const probe = document.createElement("div");
      probe.id = "geometry-probe";
      probe.style.cssText = "position:fixed;left:17px;top:23px;width:123px;height:47px;background:#c31b24;box-sizing:border-box";
      document.body.appendChild(probe);
    JS
    dimensions = page.evaluate_script(<<~JS)
      (() => {
        const rect = document.getElementById("geometry-probe").getBoundingClientRect();
        return { x: rect.x, y: rect.y, width: rect.width, height: rect.height,
          viewportWidth: innerWidth, viewportHeight: innerHeight, dpr: devicePixelRatio };
      })()
    JS
    expect(dimensions.values_at("x", "y", "width", "height")).to eq([17, 23, 123, 47])
    %w[viewportWidth viewportHeight dpr].each do |key|
      expect(dimensions.fetch(key)).to be > 0
    end

    page.execute_script("document.getElementById('geometry-probe').style.width = '191px'")
    expect(page.evaluate_script("document.getElementById('geometry-probe').getBoundingClientRect().width")).to eq(191)

    Dir.mktmpdir("testbench-browser-") do |dir|
      path = File.join(dir, "viewport.png")
      page.save_screenshot(path)
      png = File.binread(path)
      expect(png.byteslice(0, 8)).to eq("\x89PNG\r\n\x1a\n".b)
      width, height = png.byteslice(16, 8).unpack("NN")
      expect(width).to be > 0
      expect(height).to be > 0
    end
  end
end
