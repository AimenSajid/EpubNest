# The signed-in user's own account. There's no id in the URL, so nobody can reach anyone else's.
class UsersController < ApplicationController
  before_action :set_user

  def show
  end

  def destroy
    # All or nothing: if ending the session fails, the account, its books and its links come back.
    # terminate_session! runs last because it also deletes the cookie, which a rollback can't undo.
    User.transaction do
      @user.destroy!
      terminate_session!
    end

    redirect_to new_session_path, notice: "Your account, books and links were deleted.", status: :see_other
  rescue ActiveRecord::RecordNotDestroyed
    redirect_to user_path, alert: "Your account couldn't be deleted. Please try again.", status: :see_other
  end

  private

  def set_user
    @user = Current.user
  end
end
