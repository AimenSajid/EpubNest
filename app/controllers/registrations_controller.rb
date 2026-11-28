class RegistrationsController < ApplicationController
  allow_unauthenticated_access
  before_action :redirect_signed_in_user
  # Each account can store books, so stop a script opening them by the hundred.
  rate_limit to: 10, within: 3.minutes, only: :create, with: -> { redirect_to sign_up_path, alert: "Try again later." }

  def new
    @user = User.new
  end

  def create
    @user = User.new(user_params)

    # Both rows or neither: if the session can't be created, the new user is rolled back too.
    User.transaction do
      @user.save!
      start_new_session_for! @user
    end

    redirect_to root_path, notice: "Welcome, #{@user.name}! Your account has been created."
  rescue ActiveRecord::RecordInvalid, ActiveRecord::RecordNotSaved => error
    # A bad form already shows the user's validation errors; anything else needs its own message.
    flash.now[:alert] = "We couldn't create your account. Please try again." unless error.record == @user
    render :new, status: :unprocessable_content
  end

  private

  def redirect_signed_in_user
    redirect_to root_path, notice: "You're already signed in." if authenticated?
  end

  def user_params
    expect_form(:user, [ :name, :email, :password, :password_confirmation ])
  end
end
