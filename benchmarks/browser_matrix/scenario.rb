module BrowserMatrixScenario
  def exercise_crm(page, index)
    organization = Organization.create!(name: "Benchmark tenant", slug: "benchmark-tenant")
    user = User.create!(name: "Benchmark owner", email: "owner@example.test", password: "testbench-spec-password")
    Membership.create!(organization: organization, user: user, role: :owner)

    assert_equal 0, organization.companies.count
    page.visit(Rails.application.routes.url_helpers.new_session_path)
    assert page.has_button?("Sign in")
    assert page.has_css?("html[data-testbench-js='ready']", visible: :all)
    page.fill_in("Email", with: user.email)
    page.fill_in("Password", with: "testbench-spec-password")
    page.click_button("Sign in")
    assert page.has_text?("Signed in.")
    page.click_link("New company")
    name = "Benchmark customer #{index}"
    page.fill_in("Name", with: name)
    page.click_button("Create Company")
    assert page.has_text?("Company created.")
    assert page.has_text?(name)
    assert_equal name, organization.companies.sole.name
    page.click_button("Sign out")
    assert page.has_button?("Sign in")
  end
end
