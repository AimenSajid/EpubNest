require "rails_helper"

RSpec.describe "Error handling", type: :request do
  it "redirects home when a link doesn't exist" do
    sign_in(create_user)

    get link_path(id: 0)

    expect(response).to redirect_to(root_path)
    expect(flash[:alert]).to eq("We couldn't find what you were looking for.")
  end

  it "redirects home for an unknown URL" do
    get "/no-such-page"

    expect(response).to redirect_to(root_path)
    expect(flash[:alert]).to eq("That page doesn't exist.")
  end

  it "answers not found for an unknown JSON URL" do
    get "/no-such-page.json"

    expect(response).to have_http_status(:not_found)
    expect(response.parsed_body).to eq("error" => "That page doesn't exist.")
  end

  describe "submitting an empty form" do
    let(:user) { create_user }
    let(:from_new_link) { { "HTTP_REFERER" => new_link_url } }

    before { sign_in(user) }

    it "sends you back to the form when every field is blank" do
      post links_path, params: { link: { title: "", url: "", note: "" } }, headers: from_new_link

      expect(response).to redirect_to(new_link_url)
      expect(flash[:alert]).to eq("You can't submit an empty form.")
      expect(Link.count).to eq(0)
    end

    it "answers bad request when every field of a JSON form is blank" do
      post links_path, params: { link: { title: "", url: "", note: "" } }, as: :json

      expect(response).to have_http_status(:bad_request)
      expect(response.parsed_body).to eq("error" => "You can't submit an empty form.")
      expect(Link.count).to eq(0)
    end
  end

  it "sends you back to sign up when the sign-up form is blank" do
    blank = { name: "", email: "", password: "", password_confirmation: "" }

    post sign_up_path, params: { user: blank }, headers: { "HTTP_REFERER" => sign_up_url }

    expect(response).to redirect_to(sign_up_url)
    expect(flash[:alert]).to eq("You can't submit an empty form.")
  end
end
