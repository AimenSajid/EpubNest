# Development-only design pages (routes exist only in development).
# Sample books are in design/samples/books.json; their covers (Standard Ebooks, public domain) sit in the
# gitignored tmp/design-lab/covers and are inlined as data URIs. A missing cover shows the placeholder.
class DesignLabController < ApplicationController
  allow_unauthenticated_access
  layout false

  COVERS = Rails.root.join("tmp/design-lab/covers")
  Book = Struct.new(:title, :author, :cover, :progress, :read, keyword_init: true)

  helper_method :sample_books

  def components
  end

  private

  # Real Standard Ebooks titles in a spread of states: unstarted, part read, read, no cover, a long title.
  def sample_books
    progress = [ 42, 100, 7, 0, 100, 0, 63, 88, 0, 15, 100, 31, 0, 54, 100, 3, 0, 76, 0, 100, 18, 0, 49, 0 ]
    JSON.parse(Rails.root.join("design/samples/books.json").read).first(24).each_with_index.map do |book, i|
      cover = COVERS.join("#{i}.jpg")
      Book.new(title: book["title"], author: book["author"], progress: progress[i], read: progress[i] == 100,
        cover: ("data:image/jpeg;base64,#{Base64.strict_encode64(cover.binread)}" if cover.exist? && [ 5, 21 ].exclude?(i)))
    end
  end
end
