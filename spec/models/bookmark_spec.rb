require "rails_helper"

RSpec.describe Bookmark, type: :model do
  it "is invalid without a location or label" do
    bookmark = build_bookmark(location: nil, label: nil)

    expect(bookmark).not_to be_valid
    expect(bookmark.errors.attribute_names).to include(:location, :label)
  end

  it "allows a location and note of 1000 characters, a label of 255 and a whole progress from 0 to 100, but no more" do
    expect(build_bookmark(location: "a" * 1000, note: "a" * 1000, label: "a" * 255, progress: 100)).to be_valid
    expect(build_bookmark(progress: 0)).to be_valid

    bookmark = build_bookmark(location: "a" * 1001, note: "a" * 1001, label: "a" * 256, progress: 101)

    expect(bookmark).not_to be_valid
    expect(bookmark.errors.attribute_names).to include(:location, :note, :label, :progress)
    expect(errors_on(build_bookmark(progress: 50.5), :progress)).to include("must be an integer")
  end

  it "rejects a page already bookmarked in the same book, but not in another" do
    taken = create_bookmark

    duplicate = build_bookmark(book: taken.book, location: taken.location)

    expect(duplicate).not_to be_valid
    expect(duplicate.errors.full_messages).to include("This page is already bookmarked")
    expect(build_bookmark(location: taken.location)).to be_valid
  end

  it "lists bookmarks in reading order, not the order they were made" do
    book = create_book
    later = create_bookmark(book: book, progress: 80)
    earlier = create_bookmark(book: book, progress: 20)

    expect(book.bookmarks.in_reading_order).to eq([ earlier, later ])
  end

  it "can't save what the validations reject, even when they're skipped" do
    bookmark = create_bookmark

    expect { build_bookmark(label: nil).save!(validate: false) }.to raise_error(ActiveRecord::NotNullViolation)
    expect { bookmark.dup.save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
    { location: "a" * 1001, label: "a" * 256, note: "a" * 1001, progress: 101 }.each do |column, value|
      expect { bookmark.update_columns(column => value) }.to raise_error(ActiveRecord::CheckViolation)
    end
  end
end
