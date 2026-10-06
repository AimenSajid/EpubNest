require "rails_helper"

RSpec.describe "Links", type: :request do
  let(:user) { create_user }

  describe "GET /links" do
    context "when signed in" do
      before do
        create_link(user: user, title: "Unread link", read: false)
        create_link(user: user, title: "Finished link", read: true)
        create_link(title: "Someone else's link")
        sign_in(user)
      end

      context "without a filter" do
        it "lists all of your links, each opening its own page, and nobody else's" do
          get links_path

          expect(response.body).to include("Unread link", "Finished link")
          expect(response.body).to include(%(href="#{link_path(user.links.find_by(title: "Unread link"))}">Unread link</a>))
          expect(response.body).not_to include("Someone else&#39;s link")
        end
      end

      context "with the unread filter" do
        it "lists only your unread links" do
          get links_path(filter: "unread")

          expect(response.body).to include("Unread link")
          expect(response.body).not_to include("Finished link")
        end
      end

      context "with the read filter" do
        it "lists only your read links" do
          get links_path(filter: "read")

          expect(response.body).to include("Finished link")
          expect(response.body).not_to include("Unread link")
        end
      end
    end

    context "when signed out" do
      it "shows the welcome page asking you to sign in, without anyone's links" do
        create_link(title: "Someone's link")

        get links_path

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("Sign in to start your reading list.")
        expect(response.body).not_to include("Someone&#39;s link")
      end
    end
  end

  describe "GET /links.json" do
    context "when signed in" do
      before { sign_in(user) }

      it "returns your links, filtered like the page, and nobody else's" do
        create_link(user: user, title: "Unread link", read: false)
        create_link(user: user, title: "Finished link", read: true)
        create_link(title: "Someone else's link", read: false)

        get links_path, params: { filter: "unread" }, as: :json

        expect(response).to have_http_status(:ok)
        expect(response.parsed_body.pluck("title")).to eq([ "Unread link" ])
      end
    end

    context "when signed out" do
      it "answers unauthorized instead of showing the welcome page" do
        get links_path, as: :json

        expect(response).to have_http_status(:unauthorized)
      end
    end
  end

  describe "GET /links/:id" do
    let(:existing_link) { create_link(user: user, title: "First link") }

    context "when signed in as the owner" do
      before { sign_in(user) }

      it "shows the link with its buttons" do
        get link_path(existing_link)

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("First link", edit_link_path(existing_link), "Mark as read")
      end
    end

    context "when signed in as someone else" do
      before { sign_in(create_user) }

      it "acts as if the link doesn't exist when you open it" do
        get link_path(existing_link)

        expect(response).to redirect_to(root_path)
        expect(flash[:alert]).to eq("We couldn't find what you were looking for.")
      end
    end

    context "when signed out" do
      it "sends you to sign in" do
        get link_path(existing_link)

        expect(response).to redirect_to(new_session_path)
      end
    end
  end

  describe "GET /links/:id.json" do
    let(:existing_link) { create_link(user: user, title: "First link") }

    context "when signed in as the owner" do
      before { sign_in(user) }

      it "returns the link" do
        get link_path(existing_link), as: :json

        expect(response).to have_http_status(:ok)
        expect(response.parsed_body).to include("id" => existing_link.id, "title" => "First link")
      end
    end

    context "when signed in as someone else" do
      before { sign_in(create_user) }

      it "answers not found, as if the link doesn't exist" do
        get link_path(existing_link), as: :json

        expect(response).to have_http_status(:not_found)
        expect(response.parsed_body).to eq("error" => "We couldn't find what you were looking for.")
      end
    end

    context "when signed out" do
      it "answers unauthorized" do
        get link_path(existing_link), as: :json

        expect(response).to have_http_status(:unauthorized)
      end
    end
  end

  describe "GET /links/new" do
    context "when signed in" do
      before { sign_in(user) }

      it "shows the form" do
        get new_link_path

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("Save a link")
      end
    end

    context "when signed out" do
      it "sends you to sign in" do
        get new_link_path

        expect(response).to redirect_to(new_session_path)
      end
    end
  end

  describe "POST /links" do
    let(:valid_params) { { link: { title: "New link", url: "https://example.com/new", note: "" } } }

    context "when signed in" do
      before { sign_in(user) }

      context "with a title and url" do
        it "saves the link for the signed-in user, even if the form sends a user_id, and redirects to it" do
          other_user = create_user

          expect { post links_path, params: { link: valid_params[:link].merge(user_id: other_user.id) } }.to change(user.links, :count).by(1)

          expect(response).to redirect_to(link_path(Link.last))
          expect(flash[:notice]).to eq("Link was saved to your list.")
        end
      end

      context "without a title" do
        let(:invalid_params) { { link: { title: "", url: "https://example.com/new" } } }

        it "saves nothing and shows the form again with an error" do
          expect { post links_path, params: invalid_params }.not_to change(Link, :count)

          expect(response).to have_http_status(:unprocessable_content)
          expect(response.body).to include("Title can&#39;t be blank")
        end
      end
    end

    context "when signed out" do
      it "saves nothing and sends you to sign in" do
        expect { post links_path, params: valid_params }.not_to change(Link, :count)

        expect(response).to redirect_to(new_session_path)
      end
    end
  end

  describe "POST /links.json" do
    let(:valid_params) { { link: { title: "New link", url: "https://example.com/new" } } }

    context "when signed in" do
      before { sign_in(user) }

      context "with a title and url" do
        it "saves the link and returns it as created" do
          expect { post links_path, params: valid_params, as: :json }.to change(user.links, :count).by(1)

          expect(response).to have_http_status(:created)
          expect(response.location).to eq(link_url(Link.last))
          expect(response.parsed_body).to include("title" => "New link", "read" => false)
        end
      end

      context "without a title" do
        it "saves nothing and returns the errors" do
          expect { post links_path, params: { link: { title: "", url: "https://example.com/new" } }, as: :json }.not_to change(Link, :count)

          expect(response).to have_http_status(:unprocessable_content)
          expect(response.parsed_body["title"]).to include("can't be blank")
        end
      end
    end

    context "when signed out" do
      it "saves nothing and answers unauthorized" do
        expect { post links_path, params: valid_params, as: :json }.not_to change(Link, :count)

        expect(response).to have_http_status(:unauthorized)
      end
    end
  end

  describe "GET /links/:id/edit" do
    let(:existing_link) { create_link(user: user) }

    context "when signed in as someone else" do
      before { sign_in(create_user) }

      it "acts as if the link doesn't exist when you try to edit it" do
        get edit_link_path(existing_link)

        expect(response).to redirect_to(root_path)
        expect(flash[:alert]).to eq("We couldn't find what you were looking for.")
      end
    end

    context "when signed out" do
      it "sends you to sign in" do
        get edit_link_path(existing_link)

        expect(response).to redirect_to(new_session_path)
      end
    end
  end

  describe "PATCH /links/:id" do
    let(:existing_link) { create_link(user: user, title: "First link") }
    let(:valid_params) { { link: { title: "Updated title" } } }

    context "when signed in as the owner" do
      before { sign_in(user) }

      context "with a title" do
        it "updates the link and redirects to it with a success message" do
          patch link_path(existing_link), params: valid_params

          expect(existing_link.reload.title).to eq("Updated title")
          expect(response).to redirect_to(link_path(existing_link))
          expect(flash[:notice]).to eq("Link was updated.")
        end
      end

      context "with a url that isn't http or https" do
        let(:invalid_params) { { link: { url: "javascript:alert(1)" } } }

        it "keeps the old link and shows the form again with an error" do
          patch link_path(existing_link), params: invalid_params

          expect(existing_link.reload.url).to start_with("https://")
          expect(response).to have_http_status(:unprocessable_content)
          expect(response.body).to include("Url must start with http:// or https://")
        end
      end
    end

    context "when signed in as someone else" do
      before { sign_in(create_user) }

      it "leaves the link unchanged when you try to update it, as if it doesn't exist" do
        patch link_path(existing_link), params: valid_params

        expect(existing_link.reload.title).to eq("First link")
        expect(response).to redirect_to(root_path)
        expect(flash[:alert]).to eq("We couldn't find what you were looking for.")
      end
    end

    context "when signed out" do
      it "leaves the link unchanged and sends you to sign in" do
        patch link_path(existing_link), params: valid_params

        expect(existing_link.reload.title).to eq("First link")
        expect(response).to redirect_to(new_session_path)
      end
    end
  end

  describe "PATCH /links/:id.json" do
    let(:existing_link) { create_link(user: user, title: "First link") }
    let(:valid_params) { { link: { title: "Updated title" } } }

    context "when signed in as the owner" do
      before { sign_in(user) }

      context "with a title" do
        it "updates the link and returns it" do
          patch link_path(existing_link), params: valid_params, as: :json

          expect(existing_link.reload.title).to eq("Updated title")
          expect(response).to have_http_status(:ok)
          expect(response.parsed_body["title"]).to eq("Updated title")
        end
      end

      context "with a url that isn't http or https" do
        it "keeps the old link and returns the errors" do
          patch link_path(existing_link), params: { link: { url: "javascript:alert(1)" } }, as: :json

          expect(existing_link.reload.url).to start_with("https://")
          expect(response).to have_http_status(:unprocessable_content)
          expect(response.parsed_body["url"]).to include("must start with http:// or https://")
        end
      end
    end

    context "when signed in as someone else" do
      before { sign_in(create_user) }

      it "leaves the link unchanged and answers not found" do
        patch link_path(existing_link), params: valid_params, as: :json

        expect(existing_link.reload.title).to eq("First link")
        expect(response).to have_http_status(:not_found)
        expect(response.parsed_body).to eq("error" => "We couldn't find what you were looking for.")
      end
    end

    context "when signed out" do
      it "leaves the link unchanged and answers unauthorized" do
        patch link_path(existing_link), params: valid_params, as: :json

        expect(existing_link.reload.title).to eq("First link")
        expect(response).to have_http_status(:unauthorized)
      end
    end
  end

  describe "DELETE /links/:id" do
    # let! so the link exists before the change block counts links.
    let!(:existing_link) { create_link(user: user) }

    context "when signed in as the owner" do
      before { sign_in(user) }

      it "deletes the link and redirects to your list with a success message" do
        expect { delete link_path(existing_link) }.to change(Link, :count).by(-1)

        expect(response).to redirect_to(links_path)
        expect(flash[:notice]).to eq("Link was removed from your list.")
      end
    end

    context "when signed in as someone else" do
      before { sign_in(create_user) }

      it "keeps the link when you try to delete it, as if it doesn't exist" do
        expect { delete link_path(existing_link) }.not_to change(Link, :count)

        expect(response).to redirect_to(root_path)
        expect(flash[:alert]).to eq("We couldn't find what you were looking for.")
      end
    end

    context "when signed out" do
      it "keeps the link and sends you to sign in" do
        expect { delete link_path(existing_link) }.not_to change(Link, :count)

        expect(response).to redirect_to(new_session_path)
      end
    end
  end

  describe "DELETE /links/:id.json" do
    let!(:existing_link) { create_link(user: user) }

    context "when signed in as the owner" do
      before { sign_in(user) }

      it "deletes the link and answers with no content" do
        expect { delete link_path(existing_link), as: :json }.to change(Link, :count).by(-1)

        expect(response).to have_http_status(:no_content)
      end
    end

    context "when signed in as someone else" do
      before { sign_in(create_user) }

      it "keeps the link and answers not found" do
        expect { delete link_path(existing_link), as: :json }.not_to change(Link, :count)

        expect(response).to have_http_status(:not_found)
        expect(response.parsed_body).to eq("error" => "We couldn't find what you were looking for.")
      end
    end

    context "when signed out" do
      it "keeps the link and answers unauthorized" do
        expect { delete link_path(existing_link), as: :json }.not_to change(Link, :count)

        expect(response).to have_http_status(:unauthorized)
      end
    end
  end

  describe "PATCH /links/:id/toggle_read" do
    context "when signed in as the owner" do
      before { sign_in(user) }

      context "with an unread link" do
        let(:existing_link) { create_link(user: user, read: false) }

        it "marks it read and sends you back to the page you clicked on" do
          patch toggle_read_link_path(existing_link), params: { read: true }, headers: { "HTTP_REFERER" => links_url(filter: "unread") }

          expect(existing_link.reload.read).to be(true)
          expect(response).to redirect_to(links_url(filter: "unread"))
          expect(flash[:notice]).to eq("Marked as read.")
        end
      end

      context "with a link already marked read in another tab" do
        let(:existing_link) { create_link(user: user, read: true) }

        it "keeps it read instead of flipping it back" do
          patch toggle_read_link_path(existing_link), params: { read: true }

          expect(existing_link.reload.read).to be(true)
          expect(flash[:notice]).to eq("Marked as read.")
        end
      end

      context "with a read link" do
        let(:existing_link) { create_link(user: user, read: true) }

        it "marks it unread and redirects to the link" do
          patch toggle_read_link_path(existing_link), params: { read: false }

          expect(existing_link.reload.read).to be(false)
          expect(response).to redirect_to(link_path(existing_link))
          expect(flash[:notice]).to eq("Marked as unread.")
        end
      end
    end

    context "when signed in as someone else" do
      let(:existing_link) { create_link(user: user) }

      before { sign_in(create_user) }

      it "leaves the link unread when you try to mark it read, as if it doesn't exist" do
        patch toggle_read_link_path(existing_link), params: { read: true }

        expect(existing_link.reload.read).to be(false)
        expect(response).to redirect_to(root_path)
        expect(flash[:alert]).to eq("We couldn't find what you were looking for.")
      end
    end

    context "when signed out" do
      let(:existing_link) { create_link(user: user) }

      it "leaves the link unread and sends you to sign in" do
        patch toggle_read_link_path(existing_link), params: { read: true }

        expect(existing_link.reload.read).to be(false)
        expect(response).to redirect_to(new_session_path)
      end
    end
  end

  describe "PATCH /links/:id/toggle_read.json" do
    let(:existing_link) { create_link(user: user, read: false) }

    context "when signed in as the owner" do
      before { sign_in(user) }

      it "marks the link read and returns it" do
        patch toggle_read_link_path(existing_link), params: { read: true }, as: :json

        expect(existing_link.reload.read).to be(true)
        expect(response).to have_http_status(:ok)
        expect(response.parsed_body["read"]).to be(true)
      end
    end

    context "when signed in as someone else" do
      before { sign_in(create_user) }

      it "leaves the link unread and answers not found" do
        patch toggle_read_link_path(existing_link), params: { read: true }, as: :json

        expect(existing_link.reload.read).to be(false)
        expect(response).to have_http_status(:not_found)
        expect(response.parsed_body).to eq("error" => "We couldn't find what you were looking for.")
      end
    end

    context "when signed out" do
      it "leaves the link unread and answers unauthorized" do
        patch toggle_read_link_path(existing_link), params: { read: true }, as: :json

        expect(existing_link.reload.read).to be(false)
        expect(response).to have_http_status(:unauthorized)
      end
    end
  end
end
