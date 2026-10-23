require "rails_helper"

# Signed-out and someone else's bookmark cases are in access_spec.
RSpec.describe "Bookmarks", type: :request do
  let(:user) { create_user }
  let(:book) { create_book(user: user) }

  before { sign_in(user) }

  describe "POST /books/:book_id/bookmarks" do
    it "bookmarks the page and returns the bookmark" do
      expect { post book_bookmarks_path(book), params: { bookmark: { location: "epubcfi(/6/4!/4/2)", label: "Chapter 1", progress: 42 } }, as: :json }
        .to change(book.bookmarks, :count).by(1)

      expect(response).to have_http_status(:created)
      expect(response.parsed_body).to include("id" => book.bookmarks.last.id, "location" => "epubcfi(/6/4!/4/2)", "label" => "Chapter 1", "progress" => 42)
    end

    it "returns the error for a page already bookmarked" do
      bookmark = create_bookmark(book: book)

      post book_bookmarks_path(book), params: { bookmark: { location: bookmark.location, label: "Again" } }, as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body).to eq("error" => "This page is already bookmarked")
    end
  end

  describe "PATCH /books/:book_id/bookmarks/:id" do
    it "saves the note and nothing else" do
      bookmark = create_bookmark(book: book)

      patch book_bookmark_path(book, bookmark), params: { bookmark: { note: "Read this again", location: "moved" } }, as: :json

      expect(bookmark.reload).to have_attributes(note: "Read this again", location: bookmark.location)
      expect(response).to have_http_status(:no_content)
    end
  end

  describe "DELETE /books/:book_id/bookmarks/:id" do
    it "removes the bookmark" do
      bookmark = create_bookmark(book: book)

      expect { delete book_bookmark_path(book, bookmark), as: :json }.to change(Bookmark, :count).by(-1)

      expect(response).to have_http_status(:no_content)
    end
  end
end
