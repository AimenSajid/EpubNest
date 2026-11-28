require "rails_helper"

# Behaviour shared by every page, tested once here rather than per action:
# Authentication (signed out), owner scoping (set_book / set_bookmark) and ErrorHandling.
RSpec.describe "Access and errors", type: :request do
  let(:user) { create_user }

  context "when signed out" do
    it "sends you to sign in from a page that needs it, and changes nothing" do
      expect { post books_path, params: { book: { epub: epub_upload } } }.not_to change(Book, :count)

      expect(response).to redirect_to(new_session_path)
    end

    it "allows the importmap scripts by nonce from the first visit" do
      get root_path

      nonce = response.parsed_body.at("script[type=importmap]")["nonce"]
      expect(nonce).to be_present
      expect(response.headers["Content-Security-Policy"]).to include("script-src 'self' 'nonce-#{nonce}'")
    end

    it "answers unauthorized to JSON" do
      patch user_path, params: { user: { reader_font: "mono" } }, as: :json

      expect(response).to have_http_status(:unauthorized)
    end
  end

  context "with someone else's record" do
    before { sign_in(create_user) }

    it "acts as if it doesn't exist and leaves it alone" do
      book = create_book(user: user)

      expect { delete book_path(book) }.not_to change(Book, :count)

      expect(response).to redirect_to(root_path)
      expect(flash[:alert]).to eq("We couldn't find what you were looking for.")
    end

    it "answers not found to JSON" do
      bookmark = create_bookmark(book: create_book(user: user))

      expect { delete book_bookmark_path(bookmark.book, bookmark), as: :json }.not_to change(Bookmark, :count)

      expect(response).to have_http_status(:not_found)
      expect(response.parsed_body).to eq("error" => "We couldn't find what you were looking for.")
    end
  end

  context "with an unknown URL" do
    it "redirects home, or answers not found to JSON" do
      get "/no-such-page"

      expect(response).to redirect_to(root_path)
      expect(flash[:alert]).to eq("That page doesn't exist.")

      get "/no-such-page.json"

      expect(response).to have_http_status(:not_found)
    end
  end

  context "with an empty form" do
    before { sign_in(user) }

    it "sends you back to the form and saves nothing" do
      expect { post books_path, params: { book: { epub: "" } }, headers: { "HTTP_REFERER" => new_book_url } }.not_to change(Book, :count)

      expect(response).to redirect_to(new_book_url)
      expect(flash[:alert]).to eq("You can't submit an empty form.")
    end
  end

  context "with the same book submitted twice at once" do
    before { sign_in(user) }

    it "saves only one and sends you back with a message" do
      same_file = epub_upload
      create_book(user: user, epub: same_file)
      # Both submits pass the duplicate check before either saves; the unique index stops the second.
      allow(Book).to receive(:where).and_return(Book.none)

      expect { post books_path, params: { book: { epub: same_file } }, headers: { "HTTP_REFERER" => new_book_url } }.not_to change(Book, :count)

      expect(response).to redirect_to(new_book_url)
      expect(flash[:alert]).to eq("That book is already in your library.")
    end
  end
end
