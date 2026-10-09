require "rails_helper"

RSpec.describe Book, type: :model do
  describe "metadata" do
    it "takes its title and author from the EPUB" do
      book = build_book(epub: epub_upload(title: " Moby  Dick ", author: "Herman Melville"))

      expect(book).to be_valid
      expect(book.title).to eq("Moby Dick")
      expect(book.author).to eq("Herman Melville")
    end

    it "falls back to the file name when the EPUB has no title, and to Unknown author in its byline" do
      book = build_book(epub: epub_upload(title: nil, author: nil, filename: "moby-dick.epub"))

      expect(book).to be_valid
      expect(book.title).to eq("moby-dick")
      expect(book.byline).to eq("Unknown author")
    end
  end

  describe "validations" do
    it "is invalid without a file" do
      book = build_book(epub: nil)

      expect(book).not_to be_valid
      expect(book.errors[:epub]).to include("can't be blank")
    end

    it "is invalid with a file that isn't an EPUB" do
      book = build_book(epub: pdf_upload)

      expect(book).not_to be_valid
      expect(book.errors[:epub]).to include("must be an EPUB file")
    end

    it "is invalid with an EPUB it can't read" do
      book = build_book(epub: epub_upload(container: false))

      expect(book).not_to be_valid
      expect(book.errors[:epub]).to include("isn't a readable EPUB file")
    end

    it "is invalid with an EPUB over 50 MB" do
      book = build_book
      book.epub.blob.byte_size = Book::MAX_EPUB_SIZE + 1

      expect(book).not_to be_valid
      expect(book.errors[:epub]).to include("must be smaller than 50 MB")
    end

    it "can't be saved with nil columns, even when validations are skipped" do
      book = build_book(user: create_user)

      expect { book.save!(validate: false) }.to raise_error(ActiveRecord::NotNullViolation)
    end
  end

  describe "length limits" do
    let(:book) { create_book }

    it "is invalid with a title or author over 255 characters" do
      book.assign_attributes(title: "a" * 256, author: "a" * 256)

      expect(book).not_to be_valid
      expect(book.errors[:title]).to include("is too long (maximum is 255 characters)")
      expect(book.errors[:author]).to include("is too long (maximum is 255 characters)")
    end

    it "can't save a title over 255 characters, even when validations are skipped" do
      book.title = "a" * 256

      expect { book.save!(validate: false) }.to raise_error(ActiveRecord::CheckViolation)
    end

    it "can't save a checksum over 255 characters, even when validations are skipped" do
      book.epub_checksum = "a" * 256

      expect { book.save!(validate: false) }.to raise_error(ActiveRecord::CheckViolation)
    end

    it "can't save an author over 255 characters, even when validations are skipped" do
      book.author = "a" * 256

      expect { book.save!(validate: false) }.to raise_error(ActiveRecord::CheckViolation)
    end
  end

  describe "duplicates" do
    let(:user) { create_user }
    let(:same_file) { epub_upload }

    before { create_book(user: user, epub: same_file) }

    it "is invalid when the same user uploads the same file twice" do
      book = build_book(user: user, epub: same_file)

      expect(book).not_to be_valid
      expect(book.errors[:epub]).to include("is already in your library")
    end

    it "lets a different user upload the same file" do
      book = build_book(user: create_user, epub: same_file)

      expect(book).to be_valid
    end

    it "can't save the same file twice for one user, even when validations are skipped" do
      book = build_book(user: user, epub: same_file, title: "Copy", epub_checksum: user.books.first.epub_checksum)

      expect { book.save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
    end
  end

  describe "scopes" do
    it "lists the newest books first with recent" do
      user = create_user
      older = create_book(user: user, created_at: 2.days.ago)
      newer = create_book(user: user, created_at: 1.day.ago)

      expect(Book.recent).to eq([ newer, older ])
    end

    it "maps the read and unread filters to their scopes, and anything else to every book" do
      user = create_user
      unread = create_book(user: user)
      finished = create_book(user: user, read: true)

      expect(Book.filtered("unread")).to eq([ unread ])
      expect(Book.filtered("read")).to eq([ finished ])
      expect(Book.filtered("anything")).to contain_exactly(unread, finished)
    end
  end

  describe "read flag" do
    it "starts out unread" do
      expect(build_book.read).to be(false)
    end

    it "can't be saved as nil, even when validations are skipped" do
      book = create_book
      book.read = nil

      expect { book.save!(validate: false) }.to raise_error(ActiveRecord::NotNullViolation)
    end
  end
end
