class SessionsController < ApplicationController
  skip_before_action :require_membership, :require_write_access
  rate_limit to: 20, within: 3.minutes, only: :create unless Rails.env.test?

  def new
  end

  def create
    user = User.authenticate_by(email: params[:email].to_s.strip.downcase, password: params[:password].to_s)
    membership = user&.memberships&.order(:id)&.first
    if membership
      reset_session
      session[:user_id] = user.id
      session[:membership_id] = membership.id
      redirect_to root_path, status: :see_other, notice: "Signed in."
    else
      flash.now[:alert] = "Invalid email or password, or no organization access."
      render :new, status: :unprocessable_content
    end
  end

  def destroy
    reset_session
    redirect_to new_session_path, status: :see_other
  end
end
