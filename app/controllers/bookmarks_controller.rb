# Pages saved inside a book, from the reader. Someone else's book or bookmark raises RecordNotFound.
class BookmarksController < ApplicationController
  before_action :set_book
  before_action :set_bookmark, only: %i[ update destroy ]

  def create
    save_from_json @book.bookmarks.build(params.expect(bookmark: [ :location, :label, :progress ]))
  end

  def update
    save_from_json @bookmark, params.expect(bookmark: [ :note ])
  end

  def destroy
    if @bookmark.destroy
      head :no_content
    else
      render json: { error: "Bookmark couldn't be removed. Please try again." }, status: :unprocessable_content
    end
  end

  private

  def set_book
    @book = Current.user.books.find(params.expect(:book_id))
  end

  def set_bookmark
    @bookmark = @book.bookmarks.find(params.expect(:id))
  end

  def duplicate_message = "This page is already bookmarked."
end
