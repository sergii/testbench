class OrganizationSwitchesController < ApplicationController
  skip_before_action :require_write_access

  def create
    membership = current_user.memberships.find_by!(organization_id: params[:organization_id])
    session[:membership_id] = membership.id
    redirect_to root_path, status: :see_other, notice: "Organization switched."
  end
end
