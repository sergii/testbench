module NativeCrmScenario
  def exercise_native_crm(browser, index)
    routes = Rails.application.routes.url_helpers
    organization = Organization.create!(name: "Benchmark tenant", slug: "benchmark-tenant")
    user = User.create!(name: "Benchmark owner", email: "owner@example.test", password: "testbench-spec-password")
    Membership.create!(organization: organization, user: user, role: :owner)
    assert_equal 0, organization.companies.count

    browser.visit(routes.new_session_path)
    browser.text("h1", "Sign in")
    browser.present("html[data-testbench-js='ready']")
    browser.fill('input[name="email"]', user.email)
    browser.fill('input[name="password"]', "testbench-spec-password")
    browser.click('input[type="submit"][value="Sign in"]')
    browser.text('[role="status"]', "Signed in.")
    browser.click("a[href=#{routes.new_company_path.to_json}]")
    browser.text("h1", "New company")
    name = "Benchmark customer #{index}"
    browser.fill('input[name="company[name]"]', name)
    browser.click('input[type="submit"][value="Create Company"]')
    browser.text('[role="status"]', "Company created.")
    browser.text("h1", name)
    assert_equal name, organization.companies.sole.name
    browser.click("form[action=#{routes.session_path.to_json}] button")
    browser.text("h1", "Sign in")
  end
end

# Selector-based contract, without modifying application templates or bypassing login.
class NativeMatrixPage
  def initialize(page, mode)
    @page, @mode = page, mode
  end

  def visit(path) = @page.visit(path)

  def click(selector)
    native? ? @page.click(selector) : element(selector).click
  end

  def fill(selector, value)
    native? ? @page.fill(selector, value) : element(selector).set(value)
  end

  def text(selector, expected)
    if native?
      @page.wait_for_text(selector, expected)
    elsif @mode == "rails-jsdom"
      @page.assert_selector(selector, exact_text: expected)
    else
      @page.find(:css, selector, exact_text: expected)
    end
  end

  def present(selector)
    if native?
      deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + 2
      until @page.count(selector) == 1
        raise "Missing selector #{selector}" if Process.clock_gettime(Process::CLOCK_MONOTONIC) >= deadline
        sleep 0.01
      end
    elsif @mode == "rails-jsdom"
      @page.assert_selector(selector, count: 1, visible: :all)
    else
      @page.find(:css, selector, visible: :all)
    end
  end

  private

  def native? = @mode.start_with?("native-")
  def element(selector) = @mode == "rails-jsdom" ? @page.find(selector) : @page.find(:css, selector)
end
