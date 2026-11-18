# The signed-in user's own account. There's no id in the URL, so nobody can reach anyone else's.
class UsersController < ApplicationController
  before_action :set_user
  # Deleting the account checks the current password, so it's rate limited like changing it.
  rate_limit to: 10, within: 3.minutes, only: :destroy, name: "delete_account", with: -> { redirect_to user_path, alert: "Try again later." }

  def show
  end

  # Reader settings, saved by the reader as you change them, so only JSON.
  def update
    save_from_json @user, params.expect(user: [ :reader_font, :reader_font_size, :reader_theme, :reader_flow ])
  end

  # Asks for the password again, so a browser left signed in can't lose everything in one click.
  def destroy
    if @user.authenticate(expect_form(:user, [ :password_challenge ])[:password_challenge])
      # All or nothing: if ending the session fails, the account and its books come back.
      # terminate_session! runs last because it also deletes the cookie, which a rollback can't undo.
      User.transaction do
        @user.destroy!
        terminate_session!
      end

      redirect_to new_session_path, notice: "Your account and books were deleted.", status: :see_other
    else
      @user.errors.add(:password_challenge, :invalid)
      render :show, status: :unprocessable_content
    end
  rescue ActiveRecord::RecordNotDestroyed
    redirect_to user_path, alert: "Your account couldn't be deleted. Please try again.", status: :see_other
  end

  private

  def set_user
    @user = Current.user
  end
end
