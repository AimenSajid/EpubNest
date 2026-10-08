class BooksController < ApplicationController
  allow_unauthenticated_access only: :index
  before_action :set_book, only: %i[ show edit update destroy file ]

  # Signed-out visitors get the welcome page instead of being sent to sign in.
  def index
    return render(:welcome) unless authenticated?

    @books = Current.user.books.recent
  end

  def show
  end

  def new
    @book = Current.user.books.build
  end

  def edit
  end

  def create
    @book = Current.user.books.build(expect_form(:book, [ :epub ]))

    if @book.save
      redirect_to @book, notice: "Book was added to your library."
    else
      render :new, status: :unprocessable_content
    end
  end

  def update
    if @book.update(expect_form(:book, [ :title, :author ]))
      redirect_to @book, notice: "Book was updated.", status: :see_other
    else
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    if @book.destroy
      redirect_to books_path, notice: "Book was removed from your library.", status: :see_other
    else
      redirect_to @book, alert: "Book couldn't be removed. Please try again.", status: :see_other
    end
  end

  # Sent through here rather than a signed Active Storage URL, which would work for anyone who had it.
  def file
    send_data @book.epub.download, filename: @book.epub.filename.to_s, type: "application/epub+zip", disposition: :inline
  end

  private

  # Libraries are private: someone else's book raises RecordNotFound, as if it didn't exist.
  def set_book
    @book = Current.user.books.find(params.expect(:id))
  end
end
