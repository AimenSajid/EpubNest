require "rails_helper"

# Signed-out cases are in access_spec.
RSpec.describe "Users", type: :request do
  let(:user) { create_user(name: "Reader") }

  before { sign_in(user) }

  describe "GET /user" do
    it "shows your own account" do
      get user_path

      expect(response.body).to include("Reader", user.email)
    end
  end

  describe "PATCH /user.json" do
    it "saves the reader settings, ignoring any other field it sends" do
      patch user_path, params: { user: { reader_font: "mono", reader_font_size: 150, reader_flow: "scroll", reader_theme: "sepia", name: "Hacker" } }, as: :json

      expect(user.reload).to have_attributes(reader_font: "mono", reader_font_size: 150, reader_flow: "scroll", reader_theme: "sepia", name: "Reader")
      expect(response).to have_http_status(:no_content)
    end

    it "keeps the old settings and returns the errors for a bad value" do
      patch user_path, params: { user: { reader_font_size: 500 } }, as: :json

      expect(user.reload.reader_font_size).to eq(100)
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body).to eq("error" => "Reader font size must be in 80..200")
    end
  end

  describe "DELETE /user" do
    it "deletes your account with its books and their bookmarks, and signs you out" do
      create_bookmark(book: create_book(user: user))

      expect { delete user_path, params: { user: { password_challenge: SpecHelpers::PASSWORD } } }.to change(User, :count).by(-1).and change(Book, :count).by(-1).and change(Bookmark, :count).by(-1)

      expect(response).to redirect_to(new_session_path)
      expect(flash[:notice]).to eq("Your account and books were deleted.")
      expect(cookies[:session_id]).to be_blank
    end

    it "keeps your account and shows the error with a wrong password" do
      expect { delete user_path, params: { user: { password_challenge: "wrong password" } } }.not_to change(User, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Current password is invalid")
    end
  end
end
