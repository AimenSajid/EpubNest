require "rails_helper"

RSpec.describe "Books", type: :request do
  let(:user) { create_user }

  describe "GET /" do
    context "when signed in" do
      let!(:book) { create_book(user: user, epub: epub_upload(title: "My book")) }

      before do
        create_book(user: user, read: true, epub: epub_upload(title: "Finished book"))
        create_book(epub: epub_upload(title: "Someone else's book"))
        sign_in(user)
      end

      context "without a filter" do
        it "lists all your books, each opening the reader with its buttons, and nobody else's" do
          get root_path

          expect(response.body).to include("Finished book", %(href="#{read_book_path(book)}">My book</a>))
          expect(response.body).to include(toggle_read_book_path(book), edit_book_path(book), %(action="#{book_path(book)}"))
          expect(response.body).not_to include("Someone else&#39;s book")
        end
      end

      context "with the unread filter" do
        it "lists only your unread books" do
          get root_path(filter: "unread")

          expect(response.body).to include("My book")
          expect(response.body).not_to include("Finished book")
        end
      end

      context "with the read filter" do
        it "lists only your read books" do
          get root_path(filter: "read")

          expect(response.body).to include("Finished book")
          expect(response.body).not_to include("My book")
        end
      end
    end

    context "when signed out" do
      it "shows the welcome page asking you to sign in, without anyone's books" do
        create_book(epub: epub_upload(title: "Someone's book"))

        get root_path

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("Sign in to start your library.")
        expect(response.body).not_to include("Someone&#39;s book")
      end
    end
  end

  describe "GET /books/:id/file" do
    let(:book) { create_book(user: user) }

    context "when signed in as the owner" do
      before { sign_in(user) }

      it "redirects to a short-lived link that downloads the EPUB" do
        get file_book_path(book)
        follow_redirect!

        expect(request.path).to start_with("/rails/active_storage/disk/")
        expect(response.body).to eq(book.epub.download)
      end

      it "gives a link that stops working after 5 minutes" do
        get file_book_path(book)
        link = response.location

        travel 6.minutes do
          get link
        end

        expect(response).to have_http_status(:not_found)
      end
    end

    context "when signed in as someone else" do
      before { sign_in(create_user) }

      it "acts as if the book doesn't exist" do
        get file_book_path(book)

        expect(response).to redirect_to(root_path)
        expect(flash[:alert]).to eq("We couldn't find what you were looking for.")
      end
    end

    context "when signed out" do
      it "sends you to sign in" do
        get file_book_path(book)

        expect(response).to redirect_to(new_session_path)
      end
    end
  end

  describe "GET /books/:id/read" do
    let(:book) { create_book(user: user) }

    context "when signed in as the owner" do
      before { sign_in(user) }

      it "shows the reader, pointed at the book's file" do
        get read_book_path(book)

        expect(response).to have_http_status(:ok)
        expect(response.body).to include(%(data-controller="reader"), %(data-reader-url-value="#{file_book_path(book)}"))
      end
    end

    context "when signed in as someone else" do
      before { sign_in(create_user) }

      it "acts as if the book doesn't exist" do
        get read_book_path(book)

        expect(response).to redirect_to(root_path)
        expect(flash[:alert]).to eq("We couldn't find what you were looking for.")
      end
    end

    context "when signed out" do
      it "sends you to sign in" do
        get read_book_path(book)

        expect(response).to redirect_to(new_session_path)
      end
    end
  end

  describe "GET /books/new" do
    context "when signed in" do
      before { sign_in(user) }

      it "shows the upload form" do
        get new_book_path

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("Add a book")
      end
    end

    context "when signed out" do
      it "sends you to sign in" do
        get new_book_path

        expect(response).to redirect_to(new_session_path)
      end
    end
  end

  describe "POST /books" do
    context "when signed in" do
      before { sign_in(user) }

      context "with an EPUB" do
        it "adds it to your library, even if the form sends a user_id, and redirects to the library" do
          other_user = create_user
          params = { book: { epub: epub_upload(title: "Moby Dick"), user_id: other_user.id } }

          expect { post books_path, params: params }.to change(user.books, :count).by(1)

          expect(Book.last.title).to eq("Moby Dick")
          expect(response).to redirect_to(books_path)
          expect(flash[:notice]).to eq("Book was added to your library.")
        end
      end

      context "with a file already in your library" do
        it "saves nothing and shows the form again with an error" do
          upload = epub_upload
          create_book(user: user, epub: upload)

          expect { post books_path, params: { book: { epub: upload } } }.not_to change(Book, :count)

          expect(response).to have_http_status(:unprocessable_content)
          expect(response.body).to include("File is already in your library")
        end
      end

      context "with the same file submitted twice at once" do
        it "saves only one and sends you back with a message" do
          upload = epub_upload
          create_book(user: user, epub: upload)
          # Both submits pass the duplicate check before either saves; the unique index stops the second.
          allow(Book).to receive(:where).and_return(Book.none)

          expect { post books_path, params: { book: { epub: upload } }, headers: { "HTTP_REFERER" => new_book_url } }.not_to change(Book, :count)

          expect(response).to redirect_to(new_book_url)
          expect(flash[:alert]).to eq("That book is already in your library.")
        end
      end

      context "with a file that isn't an EPUB" do
        it "saves nothing and shows the form again with an error" do
          expect { post books_path, params: { book: { epub: pdf_upload } } }.not_to change(Book, :count)

          expect(response).to have_http_status(:unprocessable_content)
          expect(response.body).to include("File must be an EPUB file")
        end
      end

      context "without a file" do
        it "saves nothing and sends you back to the form" do
          expect { post books_path, params: { book: { epub: "" } }, headers: { "HTTP_REFERER" => new_book_url } }.not_to change(Book, :count)

          expect(response).to redirect_to(new_book_url)
          expect(flash[:alert]).to eq("You can't submit an empty form.")
        end
      end
    end

    context "when signed out" do
      it "saves nothing and sends you to sign in" do
        expect { post books_path, params: { book: { epub: epub_upload } } }.not_to change(Book, :count)

        expect(response).to redirect_to(new_session_path)
      end
    end
  end

  describe "GET /books/:id/edit" do
    let(:book) { create_book(user: user) }

    context "when signed in as someone else" do
      before { sign_in(create_user) }

      it "acts as if the book doesn't exist when you try to edit it" do
        get edit_book_path(book)

        expect(response).to redirect_to(root_path)
        expect(flash[:alert]).to eq("We couldn't find what you were looking for.")
      end
    end

    context "when signed out" do
      it "sends you to sign in" do
        get edit_book_path(book)

        expect(response).to redirect_to(new_session_path)
      end
    end
  end

  describe "PATCH /books/:id" do
    let(:book) { create_book(user: user, epub: epub_upload(title: "First book")) }
    let(:valid_params) { { book: { title: "Updated title", author: "New Author" } } }

    context "when signed in as the owner" do
      before { sign_in(user) }

      context "with a title" do
        it "updates the book and redirects to the library with a success message" do
          patch book_path(book), params: valid_params

          expect(book.reload).to have_attributes(title: "Updated title", author: "New Author")
          expect(response).to redirect_to(books_path)
          expect(flash[:notice]).to eq("Book was updated.")
        end
      end

      context "without a title" do
        it "keeps the old title and shows the form again with an error" do
          patch book_path(book), params: { book: { title: "", author: "New Author" } }

          expect(book.reload.title).to eq("First book")
          expect(response).to have_http_status(:unprocessable_content)
          expect(response.body).to include("Title can&#39;t be blank")
        end
      end
    end

    context "when signed in as someone else" do
      before { sign_in(create_user) }

      it "leaves the book unchanged when you try to update it, as if it doesn't exist" do
        patch book_path(book), params: valid_params

        expect(book.reload.title).to eq("First book")
        expect(response).to redirect_to(root_path)
        expect(flash[:alert]).to eq("We couldn't find what you were looking for.")
      end
    end

    context "when signed out" do
      it "leaves the book unchanged and sends you to sign in" do
        patch book_path(book), params: valid_params

        expect(book.reload.title).to eq("First book")
        expect(response).to redirect_to(new_session_path)
      end
    end
  end

  describe "DELETE /books/:id" do
    # let! so the book exists before the change block counts books.
    let!(:book) { create_book(user: user) }

    context "when signed in as the owner" do
      before { sign_in(user) }

      it "deletes the book and redirects to your library with a success message" do
        expect { delete book_path(book) }.to change(Book, :count).by(-1)

        expect(response).to redirect_to(books_path)
        expect(flash[:notice]).to eq("Book was removed from your library.")
      end
    end

    context "when signed in as someone else" do
      before { sign_in(create_user) }

      it "keeps the book when you try to delete it, as if it doesn't exist" do
        expect { delete book_path(book) }.not_to change(Book, :count)

        expect(response).to redirect_to(root_path)
        expect(flash[:alert]).to eq("We couldn't find what you were looking for.")
      end
    end

    context "when signed out" do
      it "keeps the book and sends you to sign in" do
        expect { delete book_path(book) }.not_to change(Book, :count)

        expect(response).to redirect_to(new_session_path)
      end
    end
  end

  describe "PATCH /books/:id/toggle_read" do
    context "when signed in as the owner" do
      before { sign_in(user) }

      context "with an unread book" do
        let(:book) { create_book(user: user) }

        it "marks it read and sends you back to the tab you clicked on" do
          patch toggle_read_book_path(book), params: { read: true }, headers: { "HTTP_REFERER" => root_url(filter: "unread") }

          expect(book.reload.read).to be(true)
          expect(response).to redirect_to(root_url(filter: "unread"))
          expect(flash[:notice]).to eq("Marked as read.")
        end
      end

      context "with a book already marked read in another tab" do
        let(:book) { create_book(user: user, read: true) }

        it "keeps it read instead of flipping it back" do
          patch toggle_read_book_path(book), params: { read: true }

          expect(book.reload.read).to be(true)
          expect(flash[:notice]).to eq("Marked as read.")
        end
      end

      context "with a read book" do
        let(:book) { create_book(user: user, read: true) }

        it "marks it unread and redirects to the library" do
          patch toggle_read_book_path(book), params: { read: false }

          expect(book.reload.read).to be(false)
          expect(response).to redirect_to(books_path)
          expect(flash[:notice]).to eq("Marked as unread.")
        end
      end
    end

    context "when signed in as someone else" do
      let(:book) { create_book(user: user) }

      before { sign_in(create_user) }

      it "leaves the book unread when you try to mark it read, as if it doesn't exist" do
        patch toggle_read_book_path(book), params: { read: true }

        expect(book.reload.read).to be(false)
        expect(response).to redirect_to(root_path)
        expect(flash[:alert]).to eq("We couldn't find what you were looking for.")
      end
    end

    context "when signed out" do
      let(:book) { create_book(user: user) }

      it "leaves the book unread and sends you to sign in" do
        patch toggle_read_book_path(book), params: { read: true }

        expect(book.reload.read).to be(false)
        expect(response).to redirect_to(new_session_path)
      end
    end
  end
end
