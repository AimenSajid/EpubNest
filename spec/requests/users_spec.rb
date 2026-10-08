require "rails_helper"

RSpec.describe "Users", type: :request do
  let(:user) { create_user(name: "Reader") }

  describe "GET /user" do
    context "when signed in" do
      before { sign_in(user) }

      it "shows your own account" do
        get user_path

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("Reader", user.email)
      end
    end

    context "when signed out" do
      it "sends you to sign in" do
        get user_path

        expect(response).to redirect_to(new_session_path)
      end
    end
  end

  describe "DELETE /user" do
    before do
      create_book(user: user)
      create_link(user: user)
    end

    context "when signed in" do
      before { sign_in(user) }

      it "deletes your account with its books and links and signs you out" do
        expect { delete user_path }.to change(User, :count).by(-1).and change(Book, :count).by(-1).and change(Link, :count).by(-1)

        expect(response).to redirect_to(new_session_path)
        expect(flash[:notice]).to eq("Your account, books and links were deleted.")
        expect(cookies[:session_id]).to be_blank
      end
    end

    context "when signed out" do
      it "keeps the account and sends you to sign in" do
        expect { delete user_path }.not_to change(User, :count)

        expect(response).to redirect_to(new_session_path)
      end
    end
  end
end
