require "rails_helper"

# Signed-out, someone else's book and empty-form cases are in access_spec.
RSpec.describe "Books", type: :request do
  let(:user) { create_user }
  let(:book) { create_book(user: user, epub: epub_upload(title: "My book")) }

  describe "GET /" do
    it "lists your books, each opening the reader with its buttons, filtered by tab, and nobody else's" do
      book
      create_book(user: user, read: true, epub: epub_upload(title: "Finished book"))
      create_book(epub: epub_upload(title: "Someone else's book"))
      sign_in(user)

      get root_path

      expect(response.body).to include("Finished book", %(href="#{read_book_path(book)}">My book</a>))
      expect(response.body).to include(toggle_read_book_path(book), edit_book_path(book), %(action="#{book_path(book)}"))
      expect(response.body).not_to include("Someone else&#39;s book")

      get root_path(filter: "read")

      expect(response.body).to include("Finished book")
      expect(response.body).not_to include("My book")
    end

    it "shows signed-out visitors the welcome page" do
      get root_path

      expect(response.body).to include("Sign in to start your library.")
    end
  end

  describe "GET /books/:id/file" do
    before { sign_in(user) }

    it "redirects to a link that downloads the EPUB and stops working after 5 minutes" do
      get file_book_path(book)
      link = response.location
      follow_redirect!

      expect(response.body).to eq(book.epub.download)

      travel(6.minutes) { get link }

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "GET /books/:id/read" do
    it "shows the reader, pointed at the book's file and starting from your saved settings" do
      user.update!(reader_font: "mono", reader_font_size: 150, reader_flow: "scroll", reader_theme: "dark")
      sign_in(user)

      get read_book_path(book)

      expect(response.body).to include(%(data-reader-url-value="#{file_book_path(book)}"), %(style="color-scheme: dark"))
      expect(response.body).to include(%(data-reader-font-value="mono"), %(data-reader-size-value="150"), %(data-reader-flow-value="scroll"))
    end
  end

  describe "GET /books/new" do
    it "shows the upload form" do
      sign_in(user)

      get new_book_path

      expect(response.body).to include("Add a book")
    end
  end

  describe "POST /books" do
    before { sign_in(user) }

    it "adds the EPUB to your library, even if the form sends a user_id" do
      expect { post books_path, params: { book: { epub: epub_upload(title: "Moby Dick"), user_id: create_user.id } } }.to change(user.books, :count).by(1)

      expect(user.books.last.title).to eq("Moby Dick")
      expect(response).to redirect_to(books_path)
      expect(flash[:notice]).to eq("Book was added to your library.")
    end

    it "shows the form again with the error for a file it can't take" do
      expect { post books_path, params: { book: { epub: pdf_upload } } }.not_to change(Book, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("File must be an EPUB file")
    end
  end

  describe "PATCH /books/:id" do
    before { sign_in(user) }

    it "updates the title and author" do
      patch book_path(book), params: { book: { title: "Updated title", author: "New Author" } }

      expect(book.reload).to have_attributes(title: "Updated title", author: "New Author")
      expect(response).to redirect_to(books_path)
      expect(flash[:notice]).to eq("Book was updated.")
    end

    it "shows the form again with the error for a bad value" do
      patch book_path(book), params: { book: { title: "", author: "New Author" } }

      expect(book.reload.title).to eq("My book")
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Title can&#39;t be blank")
    end
  end

  describe "DELETE /books/:id" do
    it "removes the book from your library" do
      book
      sign_in(user)

      expect { delete book_path(book) }.to change(Book, :count).by(-1)

      expect(response).to redirect_to(books_path)
      expect(flash[:notice]).to eq("Book was removed from your library.")
    end
  end

  describe "PATCH /books/:id/toggle_read" do
    before { sign_in(user) }

    it "sets the state the button sent, so a stale tab can't undo it, and returns to the tab it was on" do
      patch toggle_read_book_path(book), params: { read: true }, headers: { "HTTP_REFERER" => root_url(filter: "unread") }

      expect(book.reload.read).to be(true)
      expect(response).to redirect_to(root_url(filter: "unread"))
      expect(flash[:notice]).to eq("Marked as read.")

      patch toggle_read_book_path(book), params: { read: true }

      expect(book.reload.read).to be(true)
    end
  end
end
