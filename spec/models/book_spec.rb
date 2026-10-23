require "rails_helper"

RSpec.describe Book, type: :model do
  it "takes its title and author from the EPUB" do
    book = build_book(epub: epub_upload(title: " Moby  Dick ", author: "Herman Melville"))

    expect(book).to be_valid
    expect(book).to have_attributes(title: "Moby Dick", author: "Herman Melville", read: false)
  end

  it "falls back to the file name when the EPUB has no title, and to Unknown author in its byline" do
    book = build_book(epub: epub_upload(title: nil, author: nil, filename: "moby-dick.epub"))

    expect(book).to be_valid
    expect(book.title).to eq("moby-dick")
    expect(book.byline).to eq("Unknown author")
  end

  it "takes its cover from the EPUB however it's marked, and has none when there isn't one" do
    expect(create_book(epub: epub_upload(cover: :epub3)).cover.content_type).to eq("image/png")
    expect(create_book(epub: epub_upload(cover: :epub2)).cover).to be_attached
    expect(create_book.cover).not_to be_attached
  end

  it "is invalid without a readable EPUB under 50 MB" do
    too_big = build_book.tap { it.epub.blob.byte_size = Book::MAX_EPUB_SIZE + 1 }

    expect(errors_on(build_book(epub: nil), :epub)).to include("can't be blank")
    expect(errors_on(build_book(epub: pdf_upload), :epub)).to include("must be an EPUB file")
    expect(errors_on(build_book(epub: epub_upload(container: false)), :epub)).to include("isn't a readable EPUB file")
    expect(errors_on(too_big, :epub)).to include("must be smaller than 50 MB")
  end

  # Edited, since a new book's metadata is truncated to fit.
  it "allows a title and author of 255 characters but not 256" do
    book = create_book

    book.assign_attributes(title: "a" * 255, author: "a" * 255)
    expect(book).to be_valid
    book.assign_attributes(title: "a" * 256, author: "a" * 256)
    expect(book).not_to be_valid
    expect(book.errors.attribute_names).to include(:title, :author)
  end

  it "allows a location of up to 1000 characters and a whole progress from 0 to 100" do
    expect(build_book(location: "a" * 1000, progress: 0)).to be_valid
    expect(build_book(progress: 100)).to be_valid
    expect(errors_on(build_book(location: "a" * 1001), :location)).to include("is too long (maximum is 1000 characters)")
    expect(errors_on(build_book(progress: 101), :progress)).to include("must be in 0..100")
    expect(errors_on(build_book(progress: -1), :progress)).to include("must be in 0..100")
    expect(errors_on(build_book(progress: 50.5), :progress)).to include("must be an integer")
  end

  it "marks itself read when progress reaches 100, and leaves an unread mark alone while it stays there" do
    book = create_book(progress: 90)

    book.update!(progress: 100)
    expect(book.read).to be(true)

    book.update!(read: false)
    book.update!(progress: 100, location: "epubcfi(/6/4!/4/2)")
    expect(book.read).to be(false)
  end

  it "rejects a file already in the same user's library, but not someone else's" do
    user = create_user
    same_file = epub_upload
    create_book(user: user, epub: same_file)

    expect(errors_on(build_book(user: user, epub: same_file), :epub)).to include("is already in your library")
    expect(build_book(user: create_user, epub: same_file)).to be_valid
  end

  it "can't save what the validations reject, even when they're skipped" do
    book = create_book

    expect { build_book(user: create_user).save!(validate: false) }.to raise_error(ActiveRecord::NotNullViolation)
    expect { book.dup.tap { it.title = "Copy" }.save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
    expect { book.update_columns(read: nil) }.to raise_error(ActiveRecord::NotNullViolation)
    expect { book.update_columns(progress: nil) }.to raise_error(ActiveRecord::NotNullViolation)
    { title: "a" * 256, author: "a" * 256, epub_checksum: "a" * 256, location: "a" * 1001, progress: 101 }.each do |column, value|
      expect { book.update_columns(column => value) }.to raise_error(ActiveRecord::CheckViolation)
    end
  end

  it "lists the newest books first with recent, and filters by read or unread" do
    user = create_user
    finished = create_book(user: user, read: true, created_at: 2.days.ago)
    unread = create_book(user: user, created_at: 1.day.ago)

    expect(Book.recent).to eq([ unread, finished ])
    expect(Book.filtered("unread")).to eq([ unread ])
    expect(Book.filtered("read")).to eq([ finished ])
    expect(Book.filtered("anything")).to contain_exactly(unread, finished)
  end
end
