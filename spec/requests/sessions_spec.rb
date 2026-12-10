require "rails_helper"

# Signed-out and empty-form cases are in access_spec.
RSpec.describe "Sessions", type: :request do
  let(:user) { create_user }

  describe "POST /session" do
    it "signs you in and takes you to the page you asked for" do
      get new_book_path

      expect { post session_path, params: { email: user.email, password: SpecHelpers::PASSWORD } }.to change(user.sessions, :count).by(1)

      expect(response).to redirect_to(new_book_url)
      expect(cookies[:session_id]).to be_present
    end

    it "keeps you signed out with a wrong password" do
      expect { post session_path, params: { email: user.email, password: "wrong" } }.not_to change(Session, :count)

      expect(response).to redirect_to(new_session_path)
      expect(flash[:alert]).to eq("Try another email or password.")
    end
  end

  context "when signed in" do
    before { sign_in(user) }

    describe "DELETE /session" do
      it "signs you out" do
        expect { delete session_path }.to change(user.sessions, :count).by(-1)

        expect(response).to redirect_to(new_session_path)
        expect(response).to have_http_status(:see_other)
        expect(cookies[:session_id]).to be_blank
      end
    end

    describe "GET /session/password" do
      it "shows the change password form" do
        get password_session_path

        expect(response.body).to include("Current password", "New password")
      end
    end

    describe "PATCH /session/password" do
      it "changes the password and signs out every other browser, but not this one" do
        other_browser = user.sessions.create!

        patch password_session_path, params: { user: { password_challenge: SpecHelpers::PASSWORD, password: "new-secret", password_confirmation: "new-secret" } }

        expect(user.reload.authenticate("new-secret")).to be_truthy
        expect(Session.exists?(other_browser.id)).to be(false)
        expect(response).to redirect_to(user_path)
        expect(flash[:notice]).to eq("Your password was changed.")

        get user_path

        expect(response).to have_http_status(:ok)
      end

      it "keeps the old password and shows the form again with a wrong current password" do
        patch password_session_path, params: { user: { password_challenge: "wrong", password: "new-secret", password_confirmation: "new-secret" } }

        expect(user.reload.authenticate(SpecHelpers::PASSWORD)).to be_truthy
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("Current password is invalid")
      end
    end
  end
end
