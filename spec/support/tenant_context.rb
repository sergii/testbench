module TestbenchSpecContext
  def self.organization
    Thread.current[:testbench_spec_organization]
  end

  def self.organization=(organization)
    Thread.current[:testbench_spec_organization] = organization
  end
end

module TenantSpecHelpers
  def create_tenant(role: :owner)
    @membership = create(:membership, role: role)
    TestbenchSpecContext.organization = @membership.organization
    @membership
  end

  def sign_in_request(membership = create_tenant)
    post session_path, params: { email: membership.user.email, password: "testbench-spec-password" }
    expect(response).to redirect_to(root_path)
  end

  def sign_in_browser(membership = create_tenant)
    visit new_session_path
    fill_in "Email", with: membership.user.email
    fill_in "Password", with: "testbench-spec-password"
    click_button "Sign in"
    expect(page).to have_content("Signed in.")
  end
end

RSpec.configure do |config|
  config.include TenantSpecHelpers
  config.after { TestbenchSpecContext.organization = nil }
end
