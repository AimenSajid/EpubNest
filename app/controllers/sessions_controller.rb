class SessionsController < ApplicationController
  allow_unauthenticated_access only: %i[ new create ]
  rate_limit to: 10, within: 3.minutes, only: :create, with: -> { redirect_to new_session_path, alert: "Try again later." }
  # Changing the password checks the current one, so it's rate limited too, with its own count.
  rate_limit to: 10, within: 3.minutes, only: :update_password, name: "password", with: -> { redirect_to password_session_path, alert: "Try again later." }

  def new
  end

  def create
    if user = User.authenticate_by(params.permit(:email, :password))
      start_new_session_for! user
      redirect_to after_authentication_url
    else
      redirect_to new_session_path, alert: "Try another email or password."
    end
  rescue ActiveRecord::RecordInvalid, ActiveRecord::RecordNotSaved
    redirect_to new_session_path, alert: "We couldn't sign you in. Please try again."
  end

  def destroy
    terminate_session!
    redirect_to new_session_path, status: :see_other
  rescue ActiveRecord::RecordNotDestroyed
    redirect_to root_path, alert: "We couldn't sign you out. Please try again.", status: :see_other
  end

  # The signed-in user's own password; there's no id in the URL, so nobody can change anyone else's.
  def edit_password
  end

  # All or nothing: the new password and signing out every other browser, so a stolen session ends with the old password.
  def update_password
    Current.user.assign_attributes(expect_form(:user, [ :password_challenge, :password, :password_confirmation ]))

    User.transaction do
      Current.user.save!(context: :password_change)
      Current.user.sessions.excluding(Current.session).destroy_all
    end

    redirect_to user_path, notice: "Your password was changed.", status: :see_other
  rescue ActiveRecord::RecordInvalid
    render :edit_password, status: :unprocessable_content
  end
end
