class ApplicationController < ActionController::Base
  before_action :require_membership
  before_action :require_write_access

  helper_method :current_user, :current_membership, :current_organization

  private

  def current_user
    @current_user ||= User.find_by(id: session[:user_id])
  end

  def current_membership
    @current_membership ||= current_user&.memberships&.find_by(id: session[:membership_id])
  end

  def current_organization
    current_membership&.organization
  end

  def require_membership
    return if current_membership
    reset_session
    redirect_to new_session_path, status: :see_other
  end

  def require_write_access
    return if request.get? || request.head? || current_membership&.can_write?
    head :forbidden
  end
end
