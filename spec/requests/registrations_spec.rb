require "rails_helper"

RSpec.describe "Registrations", type: :request do
  describe "POST /sign_up" do
    it "creates your account, signs you in and welcomes you" do
      params = { user: { name: "Aimen", email: "new@example.com", password: "secret123", password_confirmation: "secret123" } }

      expect { post sign_up_path, params: params }.to change(User, :count).by(1).and change(Session, :count).by(1)

      expect(response).to redirect_to(root_path)
      expect(flash[:notice]).to eq("Welcome, Aimen! Your account has been created.")
      expect(cookies[:session_id]).to be_present
    end

    it "saves nothing and shows the form again with the errors" do
      params = { user: { name: "Aimen", email: "new@example.com", password: "secret123", password_confirmation: "different" } }

      expect { post sign_up_path, params: params }.not_to change(User, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Repeat password doesn&#39;t match Password")
    end
  end

  describe "GET /sign_up" do
    context "when signed in" do
      before { sign_in(create_user) }

      it "sends you to your library" do
        get sign_up_path

        expect(response).to redirect_to(root_path)
        expect(flash[:notice]).to eq("You're already signed in.")
      end
    end
  end
end
