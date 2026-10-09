require "rails_helper"

# Links is due to be removed, so this covers each outcome once. Signed-out, someone else's
# link and empty-form cases are in access_spec; the filter tabs and toggle rules in books_spec.
RSpec.describe "Links", type: :request do
  let(:user) { create_user }
  let(:link) { create_link(user: user, title: "First link") }
  let(:valid_params) { { link: { title: "New link", url: "https://example.com/new" } } }

  before { sign_in(user) }

  describe "GET /links" do
    it "lists your links, each opening its own page, and nobody else's, as HTML or JSON" do
      link
      create_link(title: "Someone else's link")

      get links_path

      expect(response.body).to include(%(href="#{link_path(link)}">First link</a>))
      expect(response.body).not_to include("Someone else&#39;s link")

      get links_path, as: :json

      expect(response.parsed_body.pluck("title")).to eq([ "First link" ])
    end
  end

  describe "GET /links/:id" do
    it "shows the link with its buttons" do
      get link_path(link)

      expect(response.body).to include("First link", edit_link_path(link), "Mark as read")
    end
  end

  describe "POST /links" do
    it "saves the link for you, even if the form sends a user_id" do
      expect { post links_path, params: { link: valid_params[:link].merge(user_id: create_user.id) } }.to change(user.links, :count).by(1)

      expect(response).to redirect_to(link_path(Link.last))
      expect(flash[:notice]).to eq("Link was saved to your list.")
    end

    it "shows the form again with the error for a bad value" do
      post links_path, params: { link: { title: "", url: "https://example.com/new" } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Title can&#39;t be blank")
    end

    it "returns the new link as created, or its errors, to JSON" do
      post links_path, params: valid_params, as: :json

      expect(response).to have_http_status(:created)
      expect(response.location).to eq(link_url(Link.last))

      post links_path, params: { link: { title: "", url: "https://example.com/other" } }, as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["title"]).to include("can't be blank")
    end
  end

  describe "PATCH /links/:id" do
    it "updates the link" do
      patch link_path(link), params: { link: { title: "Updated title" } }

      expect(link.reload.title).to eq("Updated title")
      expect(response).to redirect_to(link_path(link))
      expect(flash[:notice]).to eq("Link was updated.")
    end
  end

  describe "DELETE /links/:id" do
    it "deletes the link, answering no content to JSON" do
      link
      other = create_link(user: user)

      expect { delete link_path(link) }.to change(Link, :count).by(-1)

      expect(response).to redirect_to(links_path)
      expect(flash[:notice]).to eq("Link was removed from your list.")

      delete link_path(other), as: :json

      expect(response).to have_http_status(:no_content)
    end
  end

  describe "PATCH /links/:id/toggle_read" do
    it "marks the link read" do
      patch toggle_read_link_path(link), params: { read: true }

      expect(link.reload.read).to be(true)
      expect(flash[:notice]).to eq("Marked as read.")
    end
  end
end
