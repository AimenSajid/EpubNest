class BooksController < ApplicationController
  # Gives Active Storage the host it needs to build the disk service's file URLs.
  include ActiveStorage::SetCurrent
  allow_unauthenticated_access only: :index
  before_action :set_book, only: %i[ edit update destroy file cover read toggle_read progress ]

  # Signed-out visitors get the welcome page instead of being sent to sign in.
  def index
    return render(:welcome) unless authenticated?

    @books = Current.user.books.with_attached_cover.recent.filtered(params[:filter])
  end

  def read
  end

  def new
    @book = Current.user.books.build
  end

  def edit
  end

  def create
    @book = Current.user.books.build(expect_form(:book, [ :epub ]))

    if @book.save
      redirect_to books_path, notice: "Book was added to your library."
    else
      render :new, status: :unprocessable_content
    end
  end

  def update
    if @book.update(expect_form(:book, [ :title, :author ]))
      redirect_to books_path, notice: "Book was updated.", status: :see_other
    else
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    if @book.destroy
      redirect_to books_path, notice: "Book was removed from your library.", status: :see_other
    else
      redirect_to books_path, alert: "Book couldn't be removed. Please try again.", status: :see_other
    end
  end

  # Sets the state the button asked for instead of flipping it, so a second click from
  # a stale tab can't undo the first. Back to whichever tab it was clicked on.
  def toggle_read
    if @book.update(read: params.expect(:read))
      redirect_back_or_to books_path, notice: @book.read? ? "Marked as read." : "Marked as unread.", status: :see_other
    else
      redirect_back_or_to books_path, alert: "Book couldn't be updated. Please try again.", status: :see_other
    end
  end

  # Where the reader stopped and how far through it is, saved by the reader as you go.
  def progress
    save_from_json @book, params.expect(book: [ :location, :progress ])
  end

  # The owner check happens here; the link it redirects to expires in 5 minutes, so it's useless if shared.
  # Active Storage streams the file from there, so a 50 MB book never sits in this app's memory.
  def file
    redirect_to @book.epub.url(expires_in: 5.minutes)
  end

  # Same as file, for the card's cover image, shrunk to thumbnail size (made on the first request, then stored).
  def cover
    return head(:not_found) unless @book.cover.attached?

    redirect_to @book.cover.variant(:thumb).processed.url(expires_in: 5.minutes)
  end

  private

  # Libraries are private: someone else's book raises RecordNotFound, as if it didn't exist.
  def set_book
    @book = Current.user.books.find(params.expect(:id))
  end
end
